// In-memory inspection report. No database by design: one demo, one process.
import { readFileSync } from 'node:fs';

const rows = [];
// Demo jumps have no camera, so each row carries the matching prop frame as its photo.
const propPhoto = (name) => {
  try {
    const raw = readFileSync(new URL(`../../props/shots/${name}.png`, import.meta.url));
    return `data:image/png;base64,${raw.toString('base64')}`;
  } catch {
    return null;
  }
};
let lastPhoto = null;

export function rememberPhoto(dataURL) {
  lastPhoto = dataURL;
}

export function logReading(args, photo = lastPhoto) {
  // The same gauge with the same verdict within 8 s is one reading, not two rows.
  const prev = rows.at(-1);
  if (
    prev &&
    prev.gauge === args.gauge &&
    prev.status === args.status &&
    Date.now() - Date.parse(prev.time) < 8000
  )
    return { logged: false, row: rows.length };
  const row = { time: new Date().toISOString(), ...args, photo };
  rows.push(row);
  return { logged: true, row: rows.length };
}

export function reportRows() {
  return rows;
}

const CSV_COLUMNS = ['time', 'gauge', 'value', 'unit', 'status', 'note', 'photo attached'];
const cell = (v) => `"${String(v ?? '').replaceAll('"', '""')}"`;

export function reportCsv() {
  const lines = rows.map((r) =>
    [r.time, r.gauge, r.value, r.unit, r.status, r.note, r.photo ? 'yes' : 'no']
      .map(cell)
      .join(','),
  );
  return '\uFEFF' + [CSV_COLUMNS.map(cell).join(','), ...lines].join('\r\n') + '\r\n';
}

export function clearReport() {
  rows.length = 0;
}

// Backup jumps: one flag per demo scene, usable when the live voice path fails on stage.
// GET /demo/<flag> or press the key on the report page.
export const demoFlags = {
  p1: {
    key: '1',
    photo: 'p1',
    row: { gauge: 'P-1', value: '3.1', unit: 'bar', status: 'normal', note: '-' },
  },
  p2: {
    key: '2',
    photo: 'p2-2_5',
    row: {
      gauge: 'P-2',
      value: '4.6',
      unit: 'bar',
      status: 'normal',
      note: 'backup line, limit 5 bar',
    },
  },
  t1: {
    key: '3',
    photo: 't1-48',
    row: { gauge: 'T-1', value: '92', unit: '°C', status: 'flagged', note: '-' },
  },
  reset: { key: '0' },
};

export function demoJump(flag) {
  if (!Object.hasOwn(demoFlags, flag)) return null;
  if (flag === 'reset') clearReport();
  else logReading(demoFlags[flag].row, propPhoto(demoFlags[flag].photo) ?? lastPhoto);
  return { flag, rows: rows.length };
}

export const reportPage = `<!doctype html>
<html lang="en">
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Rounds inspection report</title>
  <style>
    :root {
      color-scheme: light;
      --text: #1f2123;
      --muted: #6e6e73;
      --line: #e5e5e7;
      --surface: #f5f5f7;
      --accent: #0b65df;
    }
    * {
      box-sizing: border-box;
    }
    body {
      margin: 0;
      background: #fff;
      color: var(--text);
      font:
        400 16px/1.5 "SF Pro Text",
        -apple-system,
        BlinkMacSystemFont,
        "Pretendard Variable",
        Pretendard,
        sans-serif;
    }
    main {
      max-width: 1144px;
      margin: auto;
      padding: 48px 32px;
    }
    .report-header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 16px;
      margin-bottom: 24px;
    }
    h1 {
      margin: 0;
      letter-spacing: -0.03em;
      font-size: 40px;
      line-height: 1.2;
      text-wrap: balance;
    }
    p {
      margin: 8px 0 0;
      color: var(--muted);
    }
    .export {
      flex: none;
      min-height: 44px;
      display: inline-flex;
      align-items: center;
      padding: 0 16px;
      border-radius: 999px;
      background: var(--surface);
      color: var(--accent);
      font-weight: 600;
      text-decoration: none;
    }
    .export:hover {
      text-decoration: underline;
    }
    :focus-visible {
      outline: 2px solid var(--accent);
      outline-offset: 2px;
    }
    .summary {
      display: grid;
      grid-template-columns: repeat(4, minmax(0, 1fr));
      gap: 16px;
      margin: 0 0 24px;
      padding: 16px 24px;
      background: var(--surface);
      border-radius: 18px;
    }
    .summary div {
      display: flex;
      flex-direction: column-reverse;
      align-items: flex-start;
      gap: 4px;
    }
    .summary dt {
      color: var(--muted);
      font-size: 14px;
    }
    .summary dd {
      margin: 0;
      font-size: 32px;
      font-weight: 700;
      line-height: 1.1;
      font-variant-numeric: tabular-nums;
    }
    .table-wrap {
      overflow-x: auto;
    }
    table {
      width: 100%;
      min-width: 768px;
      border-collapse: collapse;
      font-variant-numeric: tabular-nums;
    }
    th,
    td {
      padding: 12px 8px;
      text-align: left;
      border-bottom: 1px solid var(--line);
      vertical-align: middle;
    }
    th {
      color: var(--muted);
      font-size: 14px;
      font-weight: 600;
    }
    th:first-child,
    td:first-child {
      padding-left: 0;
    }
    th:last-child,
    td:last-child {
      padding-right: 0;
    }
    td:nth-child(-n + 5) {
      white-space: nowrap;
    }
    td:last-child {
      width: 30%;
      overflow-wrap: anywhere;
    }
    .result {
      font-weight: 600;
    }
    .flagged {
      color: #9e221a;
    }
    .photo {
      display: block;
      width: 96px;
      height: 64px;
      object-fit: contain;
      background: var(--surface);
      border-radius: 8px;
    }
    .placeholder {
      color: var(--muted);
    }
    #message {
      margin: 16px 0;
    }
    [hidden] {
      display: none !important;
    }
    @media (max-width: 767px) {
      main {
        padding: 24px 16px;
      }
      h1 {
        font-size: 28px;
      }
      .report-header {
        align-items: flex-start;
        flex-direction: column;
      }
      .summary {
        grid-template-columns: repeat(2, minmax(0, 1fr));
        padding: 16px;
      }
      .summary dd {
        font-size: 26px;
      }
    }
    @page {
      size: A4;
      margin: 12mm;
    }
    @media print {
      body {
        color: #000;
        font-size: 10pt;
      }
      main {
        max-width: none;
        padding: 0;
      }
      h1 {
        font-size: 20pt;
      }
      .report-header {
        margin-bottom: 12pt;
      }
      .export {
        display: none;
      }
      .summary {
        padding: 8pt 0;
        margin-bottom: 12pt;
        gap: 6pt;
        grid-template-columns: repeat(4, minmax(0, 1fr));
        border-bottom: 1px solid #bbb;
        border-radius: 0;
        background: none;
        break-inside: avoid;
      }
      .summary dd {
        font-size: 18pt;
      }
      .table-wrap {
        overflow: visible;
      }
      table {
        min-width: 0;
      }
      thead {
        display: table-header-group;
      }
      tr {
        break-inside: avoid;
      }
      th,
      td {
        padding: 6pt 4pt;
      }
      th,
      .flagged,
      .placeholder,
      .summary dt {
        color: #000;
      }
      .photo {
        width: 48pt;
        height: 34pt;
      }
    }
  </style>
  <main>
    <header class="report-header">
      <div>
        <h1>Rounds inspection report</h1>
        <p>Boiler room B, round 1</p>
      </div>
      <a class="export" href="/report.csv">Download CSV</a>
    </header>
    <dl class="summary" aria-label="Round totals">
      <div>
        <dt>Readings</dt>
        <dd id="readingCount">…</dd>
      </div>
      <div>
        <dt>Normal</dt>
        <dd id="normalCount">…</dd>
      </div>
      <div>
        <dt>Flagged</dt>
        <dd id="flaggedCount">…</dd>
      </div>
      <div title="Limit changes recorded in inspector notes">
        <dt>Limit corrections</dt>
        <dd id="correctionCount">…</dd>
      </div>
    </dl>
    <div
      class="table-wrap"
      role="region"
      aria-label="Inspection readings"
      tabindex="0"
    >
      <table aria-label="Inspection readings">
        <thead>
          <tr>
            <th scope="col">Time</th>
            <th scope="col">Gauge</th>
            <th scope="col">Value</th>
            <th scope="col">Limit</th>
            <th scope="col">Verdict</th>
            <th scope="col">Photo</th>
            <th scope="col">Inspector notes</th>
          </tr>
        </thead>
        <tbody id="rows"></tbody>
      </table>
    </div>
    <p id="message" role="status">Loading readings…</p>
  </main>
  <script>
    const $ = (id) => document.getElementById(id);
    const esc = (value) =>
      String(value ?? "").replace(
        /[&<>"]/g,
        (c) =>
          ({
            "&": "&amp;",
            "<": "&lt;",
            ">": "&gt;",
            '"': "&quot;",
          })[c],
      );
    const baselines = {
      "P-1": { min: "2.0", max: "4.0", unit: "bar" },
      "P-2": { min: "2.0", max: "4.0", unit: "bar" },
      "T-1": { min: "0", max: "80", unit: "°C" },
    };
    const verdicts = {
      normal: { mark: "✓", label: "Normal" },
      flagged: { mark: "!", label: "Flagged" },
    };
    const timeFormat = new Intl.DateTimeFormat([], {
      hour: "2-digit",
      minute: "2-digit",
      second: "2-digit",
    });
    const noValue = '<span class="placeholder">None</span>';
    let previous;

    function limitFor(row) {
      const base = Object.hasOwn(baselines, row.gauge)
        ? baselines[row.gauge]
        : null;
      const stated =
        /\\blimit(?:\\s+is)?\\s+([+-]?(?:\\d+(?:\\.\\d+)?|\\.\\d+))(?=\\s|[,.;!?]|$)/i.exec(
          row.note,
        )?.[1];
      const corrected = Boolean(
        base && stated != null && Number(stated) !== Number(base.max),
      );
      const text = base
        ? base.min + " to " + (corrected ? stated : base.max) + " " + base.unit
        : stated == null
          ? ""
          : "Up to " + stated + " " + (row.unit ?? "");
      return { corrected, text };
    }

    function rowHtml(row, limit) {
      const verdict = Object.hasOwn(verdicts, row.status)
        ? verdicts[row.status]
        : { mark: "!", label: "Unspecified" };
      const date = new Date(row.time);
      const time = Number.isFinite(date.getTime())
        ? '<time datetime="' +
          esc(date.toISOString()) +
          '">' +
          esc(timeFormat.format(date)) +
          "</time>"
        : noValue;
      const photo = row.photo
        ? '<img class="photo" src="' +
          esc(row.photo) +
          '" alt="Inspection photo for ' +
          esc(row.gauge) +
          '">'
        : noValue;
      const note = row.note && row.note !== "-" ? esc(row.note) : noValue;
      return (
        "<tr><td>" +
        time +
        "</td><td>" +
        esc(row.gauge) +
        "</td><td>" +
        esc(row.value) +
        " " +
        esc(row.unit) +
        "</td><td>" +
        (esc(limit.text) || noValue) +
        '</td><td class="result ' +
        (row.status === "flagged" ? "flagged" : "") +
        '">' +
        verdict.mark +
        " " +
        verdict.label +
        "</td><td>" +
        photo +
        "</td><td>" +
        note +
        "</td></tr>"
      );
    }

    function render(rows) {
      let normal = 0,
        flagged = 0,
        corrections = 0;
      $("rows").innerHTML = rows
        .map((row) => {
          const limit = limitFor(row);
          if (row.status === "normal") normal++;
          if (row.status === "flagged") flagged++;
          if (limit.corrected) corrections++;
          return rowHtml(row, limit);
        })
        .join("");
      $("readingCount").textContent = rows.length;
      $("normalCount").textContent = normal;
      $("flaggedCount").textContent = flagged;
      $("correctionCount").textContent = corrections;
    }

    async function tick() {
      const message = $("message");
      try {
        const response = await fetch("/report.json", { cache: "no-store" });
        if (!response.ok) throw new Error("Report unavailable");
        const rows = await response.json();
        const snapshot = JSON.stringify(rows);
        if (snapshot !== previous) {
          render(rows);
          previous = snapshot;
        }
        message.hidden = rows.length > 0;
        if (!message.hidden)
          message.textContent =
            "No readings yet. Confirm a reading to add it to this report.";
      } catch {
        message.textContent =
          "Could not refresh the report. Trying again shortly.";
        message.hidden = false;
      }
    }
    const K = ${JSON.stringify(Object.fromEntries(Object.entries(demoFlags).map(([f, v]) => [v.key, f])))};
    addEventListener("keydown", (event) => {
      if (K[event.key]) fetch("/demo/" + K[event.key]).then(tick);
    });
    tick();
    setInterval(tick, 2000);
  </script>
</html>`;
