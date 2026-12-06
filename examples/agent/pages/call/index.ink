<script setup>
  import { createAgoraVoiceSession, createHttpVoiceBackend } from '../../lib/agora-aiui/voice.js';
  import { getCallCopy } from './copy.js';
  import { createCallTools } from './tools.js';
  import wx from 'wx';
  import { captureInkPhoto, capturePhoto } from './photo.js';
  import configuration from '../../configuration.js';
  import { changedFields, createCaptionReader, presentCall, readingFromCaption } from './presentation.js';

  const copy = getCallCopy(configuration.provider);

  // Give the mounted camera a short warm-up before asking the native context for one still.
  function waitForCamera(signal) {
    return new Promise((resolve) => {
      const cancel = () => {
        clearTimeout(timer);
        resolve(false);
      };
      const timer = setTimeout(() => {
        signal.removeEventListener('abort', cancel);
        resolve(true);
      }, 700);
      signal.addEventListener('abort', cancel, { once: true });
    });
  }

  export default {
    data: {
      ...presentCall({}, false, {}, configuration.provider),
      copy,
      photoFirstTrial: configuration.photoFirstTrial === true,
      inkCamera: configuration.cameraCapture === 'ink-camera' && !configuration.photoFirstTrial,
      cameraOpen: false,
      closing: false,
      trialStartLabel: 'Take photo & talk',
      micMuted: false,
      micSuppressed: false,
      speakerMuted: false,
      clock: '00:00',
      orbColor: 'default',
      pressed: '',
      captionSpeaker: '',
      captionLines: [],
      readingCaptions: false,
      controlFocus: 'photo',
      voiceFocus: 'end',
      captionPage: 0,
      captionTotal: 0,
      captionFollowing: true,
      reviewAfterCall: false,
      captionStatus: '',
      photoReady: false,
      photoBusy: false,
      photoStatus: '',
      reading: null,
      lastAi: '',
      hud: 'seek',
      micFocus: 0,
      shownValue: '',
    },
    onLoad() {
      this.unloaded = false;
      this.readWindowInfo();
      this.nextStartAt = 0;
      this.nextControlAt = 0;
      this.readerClock = setInterval(() => {
        if (this.unloaded || this.pageHidden) return;
        const now = Date.now();
        if (this.photoNoticeUntil && now >= this.photoNoticeUntil) {
          this.photoNoticeUntil = 0;
          if (!this.data.photoBusy) this.setData({ photoStatus: '' });
        }
        if ((this.data.canControl || this.data.reviewAfterCall) && !this.data.cameraOpen && this.reader) this.renderCaptions(now);
        const r = this.data.reading;
        const shown = r && now < (this.showUntil || 0);
        const hud = this.data.photoBusy ? 'lock' : r?.state === 'ask' ? 'over' : !shown ? 'seek' : r.state === 'flagged' ? 'flag' : r.state === 'fixed' ? 'fix' : 'ok';
        if (hud !== this.data.hud) {
          this.setData({ hud });
          this.earcon(hud);
          this.overAgainAt = hud === 'over' ? now + 3000 : 0;
        }
        // Over limit with no answer: one more low pulse after 3 s.
        if (this.overAgainAt && now >= this.overAgainAt) {
          this.overAgainAt = 0;
          if (this.data.hud === 'over') this.earcon('over');
        }
        // The call starts itself on page open; if it fails or the server drops it, retry at 2, 4, then 8 s.
        if (this.data.active) this.retryAt = 0;
        else if (!this.userEnded && this.data.orbAction === 'start' && (this.data.phase === 'failed' || this.data.phase === 'stopped')) {
          if (!this.retryAt) { this.retryDelay = 2000; this.retryAt = now + 2000; }
          else if (now >= this.retryAt) {
            this.retryDelay = Math.min(this.retryDelay * 2, 8000);
            this.retryAt = now + this.retryDelay;
            this.earcon('error');
            this.activateOrb();
          }
        }
        // The next photo waits until the previous one is acked or rejected, then 3 s more.
        if (this.data.photoBusy || this.photoController) this.nextAutoPhotoAt = Math.max(this.nextAutoPhotoAt || 0, now + 6000);
        // Proactive reading: every 8 s take a frame by itself. Pause while the agent talks or waits for yes or no.
        if (this.data.canControl && this.data.photoReady && !this.data.photoBusy && !this.photoController &&
          this.data.phase === 'listening' && this.data.reading?.state !== 'ask' && now >= (this.nextAutoPhotoAt || 0)) {
          this.nextAutoPhotoAt = now + 6000;
          void this.takePhoto();
        }
      }, 100);
      this.backend = createHttpVoiceBackend({
        baseURL: configuration.backendURL,
        allowPrivateHttp: true,
        authorization: configuration.authorization,
      });
    },
    onKeyUp(event) {
      if (this.unloaded || this.pageHidden) return;
      if (this.data.closing) {
        if (event.code !== 'Backspace' || this.closeThroughWindow) event.preventDefault();
        return;
      }
      if (event.code === 'Backspace') {
        // At the root Ink closes on an unhandled Back. Keep the JS context alive
        // while an active call releases its microphone, WHIP and cloud session.
        if (this.data.active || this.photoController || this.data.photoBusy) {
          this.closeThroughWindow = typeof window !== 'undefined' && typeof window.close === 'function';
          if (this.closeThroughWindow) event.preventDefault();
          this.setData({ closing: true });
          this.releaseForExit().then(() => {
            if (this.closeThroughWindow && !this.unloaded) window.close();
          });
        }
        return;
      }
      if ((event.code === 'ArrowUp' || event.code === 'ArrowDown') && this.reader && !this.data.cameraOpen &&
          ((this.data.canControl && this.data.photoReady) || this.data.reviewAfterCall)) {
        event.preventDefault();
        if (this.data.photoBusy) return;
        if (this.data.readingCaptions) {
          const now = Date.now();
          this.reader.move(event.code === 'ArrowUp' ? -1 : 1, now);
          this.renderCaptions(now);
        } else {
          const controls = this.data.reviewAfterCall ? ['start', 'captions'] : ['photo', 'captions', 'end'];
          const delta = event.code === 'ArrowUp' ? -1 : 1;
          const index = controls.indexOf(this.data.controlFocus);
          this.setData({ controlFocus: controls[(index + delta + controls.length) % controls.length] });
        }
        return;
      }
      if (this.data.active && !this.data.reviewAfterCall && !(this.data.canControl && this.data.photoReady)) {
        if ((event.code === 'ArrowUp' || event.code === 'ArrowDown') && this.data.canControl) {
          event.preventDefault();
          const controls = this.voiceControls();
          const delta = event.code === 'ArrowUp' ? -1 : 1;
          const index = controls.indexOf(this.data.voiceFocus);
          this.setData({ voiceFocus: controls[(index + delta + controls.length) % controls.length] });
          return;
        }
        if (event.code === 'Enter') {
          event.preventDefault();
          this.activateVoiceControl(this.data.voiceFocus);
          return;
        }
      }
      // GlobalHook also occurs for gestures other than confirmation.
      if (!this.data.inkCamera && !this.data.photoFirstTrial && event.code === 'GlobalHook' && ['idle', 'failed'].includes(this.data.phase)) {
        void this.connect();
        return;
      }
      if (event.code !== 'Enter') return;
      if (this.data.readingCaptions || this.data.reviewAfterCall || (this.data.canControl && this.data.photoReady)) {
        event.preventDefault();
        this.activateSelection();
      } else if (!this.data.active && !this.data.busy) {
        event.preventDefault();
        void this.connect();
      }
    },
    activateSelection(requested) {
      if (this.unloaded || this.pageHidden || this.data.closing || this.data.cameraOpen || this.data.photoBusy || this.data.busy) return;
      if (Date.now() < this.nextControlAt || Date.now() < this.nextStartAt) return;
      if (this.data.readingCaptions) {
        this.leaveReading();
        return;
      }
      if (!this.data.reviewAfterCall && !(this.data.canControl && this.data.photoReady)) return;
      const control = typeof requested === 'string' ? requested : this.data.controlFocus;
      if (control === 'captions' && this.reader) {
        const now = Date.now();
        this.nextControlAt = now + 350;
        this.reader.hold(now);
        this.setData({ readingCaptions: true, controlFocus: 'captions' });
        this.renderCaptions(now);
      } else if (control === 'start' && !this.data.active) {
        void this.connect();
      } else if (control === 'end' && this.data.active) {
        this.nextControlAt = Date.now() + 350;
        this.stop();
      } else if (control === 'photo' && this.data.canControl) {
        if (this.data.controlFocus !== 'photo') this.setData({ controlFocus: 'photo' });
        this.activatePhotoControl();
      }
    },
    voiceControls() {
      if (!this.data.canControl) return ['end'];
      return this.data.micSuppressed ? ['end', 'sound'] : ['microphone', 'end', 'sound'];
    },
    activateVoiceControl(control) {
      const now = Date.now();
      if (this.unloaded || this.pageHidden || this.data.closing || !this.data.active || this.data.phase === 'stopping' ||
          now < this.nextStartAt || now < this.nextControlAt || !this.voiceControls().includes(control)) return;
      this.nextControlAt = now + 350;
      this.setData({ voiceFocus: control });
      if (control === 'end') this.stop();
      else if (control === 'microphone') this.toggleMicrophone();
      else if (this.data.canResume) void this.resumeAudio();
      else this.toggleSpeaker();
    },
    selectVoiceEnd() { this.activateVoiceControl('end'); },
    selectVoiceMic() { this.activateVoiceControl('microphone'); },
    selectVoiceSound() { this.activateVoiceControl('sound'); },
    selectEnd() { this.activateSelection('end'); },
    selectPhoto() { this.activateSelection('photo'); },
    selectCaptions() { this.activateSelection('captions'); },
    selectStart() { this.activateSelection('start'); },
    leaveReading() {
      const now = Date.now();
      this.nextControlAt = now + 350;
      if (this.data.canControl) this.reader.jumpToLatest(now);
      this.setData({ readingCaptions: false, controlFocus: 'captions' });
      this.renderCaptions(now);
    },
    activatePhotoControl() {
      if (this.unloaded || this.pageHidden || this.data.closing || !this.data.canControl || !this.data.photoReady) return;
      const now = Date.now();
      if (now < this.nextControlAt || now < this.nextStartAt || this.data.photoBusy) return;
      // A host can deliver both the confirmation key and a completed tap.
      this.nextControlAt = now + 450;
      if (this.data.canResume) void this.resumeAudio();
      else if (this.data.speakerMuted) this.toggleSpeaker();
      else void this.takePhoto();
    },
    closeViewfinder() {
      if (!this.unloaded && this.data.cameraOpen) this.setData({ cameraOpen: false });
    },
    readWindowInfo() {
      if (typeof window !== 'undefined' && window.innerWidth > 0 && window.innerHeight > 0) return;
      try {
        if (typeof wx !== 'undefined') this.windowInfo = wx.getWindowInfo?.();
      } catch {
        // Some hosts expose neither window size API.
      }
    },
    onReady() {
      // Start the call without waiting for a tap.
      this.autoStart = setTimeout(() => {
        if (!this.unloaded && !this.data.active && this.data.orbAction === 'start') this.activateOrb();
      }, 500);
    },
    // Taps only end the call, or start it again after it ended.
    tapLens() {
      if (this.data.closing || this.unloaded) return;
      this.userEnded = this.data.active;
      if (this.data.active) this.stop();
      else this.activateOrb();
    },
    // Every lens state also has a short sound, so the wearer never has to look (docs/sounds.md).
    earcon(state) {
      const file = { lock: 'lock', ok: 'in-range', over: 'over', flag: 'done', fix: 'pencil', failed: 'error', error: 'error' }[state];
      if (!file || this.unloaded) return;
      try {
        this.sounds ??= {};
        this.sounds[file] ??= new Sound(`/assets/sounds/${file}.wav`);
        this.sounds[file].play();
      } catch {
        // A missing sound file must never break the lens.
      }
    },
    onShow() {
      this.readWindowInfo();
      this.pageHidden = false;
      this.resumePhoto?.();
    },
    onHide() {
      // The native viewfinder or permission dialog can temporarily cover this page.
      this.pageHidden = true;
      if (this.data.inkCamera && (this.data.cameraOpen || this.photoController)) this.cancelPhoto();
    },
    onUnload() {
      if (this.autoStart != null) clearTimeout(this.autoStart);
      for (const sound of Object.values(this.sounds ?? {})) sound.destroy?.();
      clearInterval(this.rollTimer);
      this.unloaded = true;
      void this.releaseForExit();
    },
    releaseForExit() {
      if (this.readerClock != null) clearInterval(this.readerClock);
      this.readerClock = null;
      this.reader = null;
      this.clearLevelTimer();
      if (this.pressTimer != null) clearTimeout(this.pressTimer);
      this.pressTimer = null;
      this.detachVoice();
      return this.stopVoice();
    },
    stopVoice() {
      if (!this.voice) return Promise.resolve();
      if (this.stoppingVoice !== this.voice) {
        this.stoppingVoice = this.voice;
        this.voiceCleanup = (async () => {
          try { await this.voice.stop(); } catch { /* The host must still be able to close. */ }
        })();
      }
      return this.voiceCleanup;
    },
    detachVoice() {
      if (this.voice && this.update) this.voice.removeEventListener('statechange', this.update);
    },
    clearLevelTimer(keepPhoto = false) {
      if (!keepPhoto) this.cancelPhoto();
      this.photoSessionId = null;
      if (this.levelTimer != null) clearInterval(this.levelTimer);
      this.levelTimer = null;
      this.captionController?.abort();
      this.captionController = null;
      if (this.captionTimer != null) clearInterval(this.captionTimer);
      if (this.captionRetry != null) clearTimeout(this.captionRetry);
      this.captionTimer = this.captionRetry = null;
    },
    photoNotice(message) {
      this.photoNoticeUntil = Date.now() + 4500;
      this.setData({ photoStatus: message });
    },
    cancelPhoto() {
      this.closeViewfinder();
      this.preCallImage = null;
      this.photoController?.abort();
      this.resumePhoto?.();
      this.resumePhoto = null;
      this.photoController = null;
      if (this.photoTimer != null) clearTimeout(this.photoTimer);
      this.photoTimer = null;
      if (!this.unloaded && this.data.photoBusy) this.setData({ photoBusy: false, photoStatus: '' });
    },
    async takePhoto(beforeCall = false) {
      if (this.unloaded || this.pageHidden || this.data.closing || this.photoController) return;
      if (beforeCall ? (!this.data.photoFirstTrial || this.data.active) : (!this.data.canControl || !this.photoSessionId)) return;
      let sessionId = this.photoSessionId;
      const useInk = this.data.inkCamera && !beforeCall;
      const controller = new AbortController();
      this.photoController = controller;
      const signal = controller.signal;
      this.press('photo');
      this.photoNoticeUntil = 0;
      this.setData({ photoBusy: true, cameraOpen: useInk, photoStatus: 'Taking photo…' });
      this.photoTimer = setTimeout(() => {
        if (this.photoController !== controller) return;
        this.cancelPhoto();
        if (beforeCall && this.voice?.getState().lifecycle === 'starting') void this.stopVoice();
        this.photoNotice('Photo timed out. Try again.');
      }, 45000);
      let sending = false;
      try {
        if (useInk) {
          if (!await waitForCamera(signal) || signal.aborted) return;
          if (this.unloaded || this.pageHidden || !this.data.canControl || this.photoSessionId !== sessionId) {
            this.photoNotice('Photo cancelled.');
            return;
          }
        }
        let image = useInk ? await captureInkPhoto(wx, signal) : await capturePhoto(signal);
        if (signal.aborted) return;
        if (useInk) {
          if (this.pageHidden || !this.data.canControl || this.photoSessionId !== sessionId) {
            this.photoNotice('Photo cancelled.');
            return;
          }
          this.closeViewfinder();
        }
        if (beforeCall) {
          // capturePhoto has released its video track. Only now may the voice session acquire audio.
          this.preCallImage = image;
          image = null;
          if (this.pageHidden) {
            await new Promise((resolve) => { this.resumePhoto = resolve; });
            if (signal.aborted) return;
            this.resumePhoto = null;
          }
          await this.startVoice(controller);
          if (signal.aborted) return;
          sessionId = this.photoSessionId;
          if (!sessionId) {
            this.photoNotice('Could not start a photo-enabled call.');
            return;
          }
          image = this.preCallImage;
          this.preCallImage = null;
        }
        sending = true;
        this.setData({ photoStatus: 'Sending photo…' });
        await this.backend.sendPhoto({
          sessionId, image, signal,
          ...(useInk ? { capturePhase: 'ink-camera' } : this.data.photoFirstTrial ? { capturePhase: beforeCall ? 'before-call' : 'during-call' } : {}),
        });
        if (!signal.aborted) this.photoNotice('Photo received. Ask your question.');
      } catch (error) {
        if (signal.aborted) return;
        let message = sending ? 'Could not send photo. Try again.' : 'Could not take photo. Try again.';
        if (useInk && error?.code === 'PHOTO_DARK') message = 'Photo is too dark. Try again.';
        else if (error?.name === 'NotAllowedError' || error?.name === 'SecurityError')
          message = 'Allow camera access and try again.';
        else if (!sending && error?.name === 'AbortError')
          message = 'Photo cancelled.';
        else if (!sending && ['Photo too large. Try again.', 'Unsupported photo format.', 'Camera unavailable on this device.', 'Rokid camera unavailable.'].includes(error?.message))
          message = error.message;
        this.photoNotice(message);
      } finally {
        if (this.photoController === controller) {
          if (useInk) this.closeViewfinder();
          this.preCallImage = null;
          clearTimeout(this.photoTimer);
          this.photoTimer = null;
          this.photoController = null;
          // Ignore the gesture that dismissed the system viewfinder.
          this.nextControlAt = Date.now() + 450;
          this.setData({ photoBusy: false });
        }
      }
    },
    // Rolls the reading number up from 0 to its value in 500ms, easing out. Only the text changes, so it works on the lens runtime.
    rollValue(value) {
      clearInterval(this.rollTimer);
      const m = /^(\d+(?:\.(\d+))?)(.*)$/.exec(value ?? '');
      if (!m) return this.setData({ shownValue: '' });
      const target = Number(m[1]);
      const digits = m[2]?.length ?? 0;
      const started = Date.now();
      this.rollTimer = setInterval(() => {
        const t = Math.min(1, (Date.now() - started) / 500);
        const eased = 1 - (1 - t) ** 3;
        this.setData({ shownValue: `${(target * eased).toFixed(digits)}${m[3]}` });
        if (t >= 1) clearInterval(this.rollTimer);
      }, 40);
    },
    showCaptions(messages, source) {
      if (!this.reader || !messages.length) return;
      this.reader.ingest(messages, source);
      const said = messages.filter((m) => m.role === 'assistant').at(-1);
      const reading = said && readingFromCaption(said.text, this.data.reading);
      if (reading && JSON.stringify(reading) !== JSON.stringify(this.data.reading)) {
        const rolled = reading.value !== this.data.reading?.value;
        this.setData({ reading });
        this.showUntil = Date.now() + 6000;
        this.nextAutoPhotoAt = Math.max(this.nextAutoPhotoAt || 0, Date.now() + 8000);
        if (rolled) this.rollValue(reading.value);
      }
      if (said) {
        const last = said.text.trim().split(/(?<=[.!?])\s+/).pop() || '';
        const short = last.length > 30 ? `${last.slice(0, 29)}…` : last;
        if (short !== this.data.lastAi) this.setData({ lastAi: short });
      }
      if (this.data.captionStatus !== source && (source === 'live' || !this.relayLive))
        this.setData({ captionStatus: source });
      if (!this.pageHidden && !this.data.cameraOpen) this.renderCaptions(Date.now());
    },
    renderCaptions(now) {
      const width = typeof window !== 'undefined' && window.innerWidth || this.windowInfo?.windowWidth || 448;
      const height = typeof window !== 'undefined' && window.innerHeight || this.windowInfo?.windowHeight || 170;
      if (this.captionWidth !== width || this.captionHeight !== height) {
        this.captionWidth = width;
        this.captionHeight = height;
        // The header, controls, padding and gaps take 62px. Each caption row takes 25px.
        this.reader.setLayout({
          columns: Math.max(8, Math.floor((width - 32) / 13)),
          lines: Math.max(1, Math.floor((height - 62) / 25)),
        });
      }
      const { speaker, lines, page, total, following } = this.reader.tick(now);
      const patch = changedFields(this.data, {
        captionSpeaker: speaker,
        captionPage: page,
        captionTotal: total,
        captionFollowing: following,
      });
      const displayed = this.data.captionLines;
      if (lines.length !== displayed.length || lines.some((line, index) => line !== displayed[index]))
        patch.captionLines = lines;
      if (Object.keys(patch).length) this.setData(patch);
    },
    async checkCaptionHistory(voice, signal) {
      if (signal.aborted || this.relayLive || this.captionRequest === voice) return;
      this.captionRequest = voice;
      try {
        const messages = await voice.getTranscripts({ signal });
        if (!signal.aborted) this.showCaptions(messages, 'history');
      } catch {
        if (!signal.aborted && !this.relayLive && !this.data.captionPage &&
            this.data.captionStatus !== 'Captions unavailable') {
          this.setData({ captionStatus: 'Captions unavailable' });
        }
      } finally {
        if (this.captionRequest === voice) this.captionRequest = null;
      }
    },
    async pollCaptions(sessionId, after, signal) {
      if (signal.aborted) return;
      let delay = 0;
      try {
        const frame = await this.backend.getCaptions({ sessionId, after, signal });
        if (signal.aborted) return;
        if (frame.revision > after && frame.messages.length) {
          this.liveRevision = frame.revision;
          this.showCaptions(frame.messages, 'live');
        }
        after = frame.revision;
        this.relayLive = this.liveRevision > 0 && frame.status === 'connected';
        if (frame.status === 'disconnected' || frame.status === 'failed') delay = 1000;
      } catch {
        if (signal.aborted) return;
        this.relayLive = false;
        delay = 1000;
      }
      // Keep just one request open. A new word returns immediately; silence returns a heartbeat.
      this.captionRetry = setTimeout(() => void this.pollCaptions(sessionId, after, signal), delay);
    },
    renderCall(state, speaking = false) {
      const elapsed = this.startedAt ? Math.floor((Date.now() - this.startedAt) / 1000) : 0;
      const minutes = String(Math.floor(elapsed / 60)).padStart(2, '0');
      const seconds = String(elapsed % 60).padStart(2, '0');
      const patch = changedFields(this.data, {
        ...presentCall(state, speaking, {}, configuration.provider),
        micMuted: state.microphoneMuted,
        micSuppressed: state.microphoneSuppressed,
        speakerMuted: state.speakerMuted,
        clock: `${minutes}:${seconds}`,
      });
      if (patch.canControl === false || (state.microphoneSuppressed && this.data.voiceFocus === 'microphone'))
        patch.voiceFocus = 'end';
      if (Object.keys(patch).length) this.setData(patch);
    },
    async connect() {
      const now = Date.now();
      if (this.unloaded || this.pageHidden || this.data.closing || this.data.active || this.data.busy || this.photoController || now < this.nextStartAt || now < this.nextControlAt) return;
      // Some hosts deliver both a temple key and a tap for one press.
      this.nextStartAt = now + 350;
      if (this.data.photoFirstTrial) return this.takePhoto(true);
      return this.startVoice();
    },
    async startVoice(preCallController) {
      this.press('start');
      this.clearLevelTimer(Boolean(preCallController));
      this.detachVoice();
      this.liveRevision = 0;
      this.reader = createCaptionReader();
      this.captionWidth = this.captionHeight = 0;
      this.photoNoticeUntil = 0;
      this.relayLive = false;
      this.setData({
        captionSpeaker: '', captionLines: [], captionPage: 0, readingCaptions: false, controlFocus: 'photo', voiceFocus: 'end',
        captionTotal: 0, captionFollowing: true, reviewAfterCall: false, captionStatus: '', photoReady: false,
        photoStatus: preCallController ? 'Starting voice…' : '',
      });
      this.startedAt = 0;
      this.speakingUntil = 0;
      const backend = this.backend;
      let captionSessionId;
      const voice = createAgoraVoiceSession({
        backend: {
          ...backend,
          async createSession(options) {
            const reservation = await backend.createSession({ ...options, captionMode: 'relay' });
            if (reservation.captionMode === 'relay') captionSessionId = reservation.id;
            return reservation;
          },
        },
        timeout: 45000,
        microphoneMode: configuration.microphoneMode ?? 'full-duplex',
        ...(configuration.localTools
          ? {
              tools: createCallTools((color) => {
                if (!this.unloaded && this.voice === voice) this.setData({ orbColor: color });
              }),
            }
          : {}),
      });
      this.voice = voice;
      this.update = () => {
        if (this.unloaded || this.voice !== voice) return;
        const state = voice.getState();
        if (state.lifecycle !== 'running') {
          this.clearLevelTimer(state.lifecycle === 'starting' && preCallController != null && this.photoController === preCallController);
          this.speakingUntil = 0;
        }
        this.renderCall(state, Date.now() < this.speakingUntil);
      };
      voice.addEventListener('statechange', this.update);
      try {
        await voice.start();
        if (this.unloaded || this.voice !== voice || voice.getState().lifecycle !== 'running') return;
        this.startedAt = Date.now();
        this.levelTimer = setInterval(() => this.refreshAudio(voice), 160);
        this.captionController = new AbortController();
        const signal = this.captionController.signal;
        if (captionSessionId) {
          this.photoSessionId = captionSessionId;
          this.setData({ photoReady: true });
          void this.pollCaptions(captionSessionId, 0, signal);
        }
        this.captionTimer = setInterval(() => void this.checkCaptionHistory(voice, signal), 3000);
        this.refreshAudio(voice);
      } catch {
        if (this.voice === voice) this.update();
      }
    },
    refreshAudio(voice) {
      if (this.unloaded || this.voice !== voice) return;
      const state = voice.getState();
      const audible = state.audio === 'running' && state.media === 'connected';
      const levels = audible ? voice.getAudioLevels() : { local: -60, remote: -60 };
      if (audible && !state.speakerMuted && levels.remote > -46)
        this.speakingUntil = Date.now() + 450;
      if (!audible || state.speakerMuted) this.speakingUntil = 0;
      const speaking = Date.now() < this.speakingUntil;
      // Listening ring: the wearer's mic level pulls the ring in (65 px quiet, 44 px loud).
      // Attack fast, release slow, so it breathes instead of flickering.
      const target = audible && !state.microphoneMuted ? Math.min(1, Math.max(0, (levels.local + 50) / 30)) : 0;
      const prev = this.micLevel || 0;
      this.micLevel = prev + (target - prev) * (target > prev ? 0.85 : 0.45);
      const focus = Math.round(this.micLevel * 5);
      if (focus !== this.data.micFocus) this.setData({ micFocus: focus });
      this.renderCall(state, speaking);
    },

    press(control) {
      if (this.pressTimer != null) clearTimeout(this.pressTimer);
      this.setData({ pressed: control });
      this.pressTimer = setTimeout(() => {
        this.pressTimer = null;
        if (!this.unloaded) this.setData({ pressed: '' });
      }, 220);
    },
    // The primary button also serves clients that bind the SDK’s original action.
    activateOrb() {
      if (this.data.canControl && this.data.photoReady) {
        this.activatePhotoControl();
        return;
      }
      const action = this.data.orbAction;
      if (!action || this.unloaded || this.data.closing) return;
      if (action === 'start') void this.connect();
      else if (action === 'resume') void this.resumeAudio();
      else if (action === 'soundOn') this.toggleSpeaker();
      else this.toggleMicrophone();
      this.press('orb');
    },
    toggleMicrophone() {
      if (!this.data.canControl || this.data.micSuppressed) return;
      this.press('microphone');
      this.voice?.setMicrophoneMuted(!this.data.micMuted);
    },
    toggleSpeaker() {
      if (!this.data.canControl) return;
      this.press('speaker');
      this.voice?.setSpeakerMuted(!this.data.speakerMuted);
    },
    async resumeAudio() {
      const voice = this.voice;
      if (!this.data.canResume || !voice) return;
      this.press('resume');
      try {
        await voice.resumeAudio();
      } catch {
        if (!this.unloaded && this.voice === voice && this.data.canResume)
          this.setData({ hint: copy.resumeHint });
      }
    },
    stop() {
      if (this.data.captionPage || this.data.readingCaptions) {
        this.setData({ reviewAfterCall: this.data.captionPage > 0, readingCaptions: false, controlFocus: 'start' });
      }
      this.press('end');
      this.clearLevelTimer();
      void this.stopVoice();
    },
  };
</script>
<page>
  <view class="screen hud-{{closing ? 'idle' : active ? hud : phase === 'failed' ? 'failed' : 'idle'}}" bindtap="tapLens">
    <view class="reticle">
      <view class="ring"></view>
      <view class="tick t-top"></view><view class="tick t-bottom"></view><view class="tick t-left"></view><view class="tick t-right"></view>
      <view class="dot"></view>
      <image class="icon i-check" src="/assets/icon-check.svg" mode="aspectFit" />
      <image class="icon i-warn" src="/assets/icon-warn.svg" mode="aspectFit" />
      <image class="icon i-flag" src="/assets/icon-flag.svg" mode="aspectFit" />
      <image class="icon i-pencil" src="/assets/icon-pencil.svg" mode="aspectFit" />
    </view>
    <view class="choice c-left"><image class="choice-icon" src="/assets/icon-flag.svg" mode="aspectFit" /></view>
    <view class="choice c-right"><image class="choice-icon" src="/assets/icon-check.svg" mode="aspectFit" /></view>
    <view class="mic-ring focus-{{micFocus}}"></view>
    <image class="mic-icon" src="/assets/microphone.svg" mode="aspectFit" />
    <view class="readout">
      <text class="line1">{{reading ? reading.gauge + ' ' + (shownValue || reading.value) : ''}}</text>
      <text ink:if="{{reading && reading.limit}}" class="line2">limit {{reading.limit}}</text>
    </view>
  </view>
</page>
<style>
  /* Rounds lens v4 (Figma 12:2): icon-only reticle HUD. The Rokid lens is binary: every pixel is #40ff5e at full
     strength or off, so nothing uses opacity. Hierarchy comes from size, stroke weight (2.5 main, 1.5 secondary) and
     dashes. Elements hide by scaling to 0 and appear by scaling out of the reticle at (240,176). */
  .screen { position: relative; width: 480px; height: 352px; }
  .reticle, .ring, .tick, .dot, .icon, .choice, .readout { position: absolute; }
  .reticle { left: 210px; top: 146px; width: 60px; height: 60px; }
  .dot { left: 28px; top: 28px; width: 4px; height: 4px; border-radius: 2px; background-color: #40ff5e;
    transition: transform 250ms cubic-bezier(0.65, 0, 0.35, 1); }
  .tick { background-color: #40ff5e; transition: transform 250ms cubic-bezier(0.65, 0, 0.35, 1); }
  .t-top { left: 29px; top: 10px; width: 1.5px; height: 8px; }
  .t-bottom { left: 29px; top: 42px; width: 1.5px; height: 8px; }
  .t-left { left: 10px; top: 29px; width: 8px; height: 1.5px; }
  .t-right { left: 42px; top: 29px; width: 8px; height: 1.5px; }
  .hud-lock .t-top { transform: translateY(6px); }
  .hud-lock .t-bottom { transform: translateY(-6px); }
  .hud-lock .t-left { transform: translateX(6px); }
  .hud-lock .t-right { transform: translateX(-6px); }
  .ring {
    left: 8px; top: 8px; width: 44px; height: 44px; border-radius: 22px;
    border-width: 2.5px; border-style: solid; border-color: #40ff5e;
    transform: scale(0); transition: transform 400ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .hud-lock .ring { transform: scale(1); border-style: dashed; border-width: 1.5px; }
  .hud-ok .ring, .hud-over .ring, .hud-flag .ring, .hud-fix .ring, .hud-failed .ring { transform: scale(1); }
  .hud-ok .tick, .hud-over .tick, .hud-flag .tick, .hud-fix .tick, .hud-failed .tick { transform: scale(0); }
  .hud-ok .dot, .hud-over .dot, .hud-flag .dot, .hud-fix .dot, .hud-failed .dot { transform: scale(0); }
  .icon {
    left: 18px; top: 18px; width: 24px; height: 24px; --image-svg-tint: #40ff5e;
    transform: scale(0); transition: transform 300ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .hud-ok .i-check, .hud-over .i-warn, .hud-failed .i-warn, .hud-flag .i-flag, .hud-fix .i-pencil { transform: scale(1); }
  .readout {
    left: 48px; top: 214px; width: 384px; flex-direction: column; align-items: center;
    transform: translateY(-38px) scale(0);
    transition: transform 350ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .hud-ok .readout, .hud-over .readout, .hud-flag .readout, .hud-fix .readout { transform: translateY(0) scale(1); }
  .line1 { font-size: 40px; line-height: 46px; font-weight: 700; color: #40ff5e; text-align: center; }
  .line2 { font-size: 20px; line-height: 26px; font-weight: 400; color: #40ff5e; text-align: center; }
  .choice {
    left: 216px; top: 152px; width: 48px; height: 48px; border-radius: 24px; align-items: center; justify-content: center;
    border-width: 2.5px; border-style: solid; border-color: #40ff5e;
    transform: translate(0, 0) scale(0);
    transition: transform 300ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .c-right { border-width: 1.5px; border-style: dashed; transition-delay: 40ms; }
  .choice-icon { width: 22px; height: 22px; --image-svg-tint: #40ff5e; }
  .hud-over .c-left { transform: translate(-100px, 0) scale(1); }
  .hud-over .c-right { transform: translate(100px, 0) scale(1); }
  /* Listening (Figma "Rounds v4 7 듣는 중"): a mic in a ring 122 px below the reticle. Only the ring moves. */
  .mic-ring, .mic-icon { position: absolute; }
  .mic-ring {
    left: 207.5px; top: 265.5px; width: 65px; height: 65px; border-radius: 32.5px;
    border-width: 2.5px; border-style: solid; border-color: #40ff5e;
    transition: transform 160ms cubic-bezier(0.65, 0, 0.35, 1);
  }
  .mic-ring.focus-0 { transform: scale(1.000); }
  .mic-ring.focus-1 { transform: scale(0.935); }
  .mic-ring.focus-2 { transform: scale(0.871); }
  .mic-ring.focus-3 { transform: scale(0.806); }
  .mic-ring.focus-4 { transform: scale(0.742); }
  .mic-ring.focus-5 { transform: scale(0.677); }
  .mic-icon { left: 229px; top: 287px; width: 22px; height: 22px; --image-svg-tint: #40ff5e; }
  .hud-lock .mic-ring, .hud-ok .mic-ring, .hud-over .mic-ring, .hud-flag .mic-ring, .hud-fix .mic-ring,
  .hud-idle .mic-ring, .hud-failed .mic-ring,
  .hud-lock .mic-icon, .hud-ok .mic-icon, .hud-over .mic-icon, .hud-flag .mic-icon, .hud-fix .mic-icon,
  .hud-idle .mic-icon, .hud-failed .mic-icon { display: none; }
</style>
