import { transcriptSnapshot } from '../../src/transcripts.js';
import { bounded } from '../../src/errors.js';
import { ServiceError } from './errors.js';
import { logReading } from './report.js';

// One mechanism for the report: rows come from the agent's spoken sentences, never from a tool call.
// Each finished assistant turn is logged once; narrated tool text is never logged.
const said = /\b([PT])\s*-?\s*(\d)\s+reads\s+(\d+(?:\.\d+)?)\s*(bar|psi|°C|degrees)?/i;
// The model must name the label it can read first ("Label P-1."). A "reads" sentence whose gauge
// was not named in that label line is a guess and never reaches the report (2026-12-06: "P-1 reads 2.3"
// was spoken on photos with no gauge in frame).
export const labelSeen = (text) =>
  /^\s*label:?\s*(P-1|P-2|T-1)\b/i.exec(String(text ?? ''))?.[1].toUpperCase() ?? null;
const unitOf = (u = '') => (/bar/i.test(u) ? 'bar' : /psi/i.test(u) ? 'psi' : '°C');
export function reportFromTurn(text, previous) {
  if (/calling \w+|\{\s*"/i.test(text)) return null;
  const m = said.exec(text);
  if (m && labelSeen(text) !== `${m[1].toUpperCase()}-${m[2]}`) return null;
  if (m && /\bfine\b|within range/i.test(text))
    return {
      gauge: `${m[1].toUpperCase()}-${m[2]}`,
      value: m[3],
      unit: unitOf(m[4]),
      status: 'normal',
      note: '-',
    };
  if (/^flagged\b/i.test(text.trim()) && previous)
    return { ...previous, status: 'flagged', note: '-' };
  if (/within range/i.test(text) && previous)
    return { ...previous, status: 'normal', note: text.trim() };
  return null;
}

// Each RTM update contains a complete, bounded snapshot. A slow reader can
// skip revisions and still receive the current text for both speakers.
export function createLiveCaptions(browser, connection, reportStatus, onPhotoLuminance) {
  let revision = 0;
  let status = 'connecting';
  let messages = [];
  let closed = false;
  let closePromise;
  let subscription;
  const waiters = new Set();
  const logged = new Set();
  let lastSaid = null;

  function snapshot() {
    return { revision, status, messages };
  }
  function publish() {
    revision++;
    for (const finish of waiters) finish();
  }
  function onState(state) {
    if (closed) return;
    let next = state?.status ?? state;
    if (next === 'closed') next = status === 'failed' ? 'failed' : 'disconnected';
    if (!['connecting', 'connected', 'disconnected', 'failed'].includes(next) || next === status)
      return;
    status = next;
    reportStatus(next);
    publish();
  }
  function onUpdate(entries) {
    if (closed) return;
    messages = transcriptSnapshot(entries);
    for (const entry of messages) {
      const text = entry.text;
      if (entry.role !== 'assistant' || entry.status !== 'final' || logged.has(entry.id)) continue;
      logged.add(entry.id);
      const m = said.exec(text);
      if (m && labelSeen(text) === `${m[1].toUpperCase()}-${m[2]}`)
        lastSaid = {
          gauge: `${m[1].toUpperCase()}-${m[2]}`,
          value: m[3],
          unit: unitOf(m[4]),
        };
      const row = reportFromTurn(text, lastSaid);
      if (row) logReading(row);
    }
    publish();
  }
  try {
    subscription = browser.subscribe(connection, { onUpdate, onState, onPhotoLuminance });
    Promise.resolve(subscription.ready).catch(() => onState('failed'));
  } catch {
    onState('failed');
  }

  return {
    waitForGreeting() {
      return bounded(() => subscription?.ready, 1500);
    },
    async sendPhoto(image, mimeType, trial) {
      if (closed || status !== 'connected' || !subscription?.sendPhoto)
        throw new ServiceError(503, 'PHOTO_UNAVAILABLE');
      const result = await subscription
        .sendPhoto(image, mimeType, trial)
        .catch(() => 'unavailable');
      if (result === 'dark') throw new ServiceError(422, 'PHOTO_DARK');
      if (result === 'invalid') throw new ServiceError(400, 'INVALID_PHOTO');
      if (result === 'busy') throw new ServiceError(409, 'PHOTO_BUSY');
      if (result === 'timeout') throw new ServiceError(504, 'PHOTO_RECEIPT_TIMEOUT');
      if (result !== 'received') throw new ServiceError(502, 'PHOTO_NOT_CONFIRMED');
    },
    read(after, signal, timeout) {
      if (closed) throw new ServiceError(410, 'SESSION_ENDED');
      if (after !== revision || signal?.aborted) return snapshot();
      if (waiters.size >= 4) throw new ServiceError(429, 'CAPTION_LISTENER_LIMIT');
      return new Promise((resolve) => {
        function finish() {
          clearTimeout(timer);
          signal?.removeEventListener('abort', finish);
          waiters.delete(finish);
          resolve(snapshot());
        }
        const timer = setTimeout(finish, timeout);
        waiters.add(finish);
        signal?.addEventListener('abort', finish, { once: true });
      });
    },
    close() {
      if (!closed) {
        closed = true;
        messages = [];
        for (const finish of waiters) finish();
        closePromise = Promise.resolve().then(() => subscription?.close());
      }
      return closePromise;
    },
  };
}
