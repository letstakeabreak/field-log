// In-memory inspection report. No database by design: one demo, one process.
const rows = [];
let lastPhoto = null;

export function rememberPhoto(dataURL) {
  lastPhoto = dataURL;
}

export function logReading(args) {
  const row = { time: new Date().toISOString(), ...args, photo: lastPhoto };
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
  p1: { key: '1', row: { gauge: 'P-1', value: '3.1', unit: 'bar', status: 'normal', note: '-' } },
  p2: {
    key: '2',
    row: {
      gauge: 'P-2',
      value: '4.6',
      unit: 'bar',
      status: 'normal',
      note: 'backup line, limit 5 bar',
    },
  },
  t1: { key: '3', row: { gauge: 'T-1', value: '92', unit: '°C', status: 'flagged', note: '-' } },
  reset: { key: '0' },
};

export function demoJump(flag) {
  if (!Object.hasOwn(demoFlags, flag)) return null;
  if (flag === 'reset') clearReport();
  else logReading(demoFlags[flag].row);
  return { flag, rows: rows.length };
}

export const reportPage = `<!doctype html><html lang="en"><meta charset="utf-8"><title>Inspection Report</title>
<style>body{font:16px -apple-system,system-ui,sans-serif;margin:32px;background:#0b0f0c;color:#e8f5ea}
h1{font-size:28px;margin:0 0 4px}p{color:#8fa596;margin:0 0 24px}
table{border-collapse:collapse;width:100%}th,td{text-align:left;padding:12px;border-bottom:1px solid #22302a;vertical-align:middle}
th{color:#8fa596;font-weight:500;font-size:13px;text-transform:uppercase}
.normal{color:#40ff5e}.flagged{color:#ff5a4f;font-weight:700}img{height:64px;border-radius:6px}
tr.new{animation:f 1.2s}@keyframes f{from{background:#1f3a26}to{background:none}}</style>
<h1>Inspection Report</h1><p>Boiler room B, round 1. Rows appear when the inspector confirms by voice. <a href="/report.csv" style="color:inherit">Download for Google Sheets</a></p>
<table><thead><tr><th>Time</th><th>Gauge</th><th>Value</th><th>Status</th><th>Note</th><th>Photo</th></tr></thead><tbody id="b"></tbody></table>
<script>let n=0;const esc=s=>String(s??'').replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'})[c]);
async function tick(){try{const r=await (await fetch('/report.json',{cache:'no-store'})).json();
document.getElementById('b').innerHTML=r.map((x,i)=>'<tr class="'+(i>=n?'new':'')+'"><td>'+new Date(x.time).toLocaleTimeString()+'</td><td>'+esc(x.gauge)+'</td><td>'+esc(x.value)+' '+esc(x.unit)+'</td><td class="'+esc(x.status)+'">'+esc(x.status)+'</td><td>'+(x.note==='-'?'':esc(x.note))+'</td><td>'+(x.photo?'<img src="'+esc(x.photo)+'">':'')+'</td></tr>').join('');n=r.length}catch{}}
const K=${JSON.stringify(Object.fromEntries(Object.entries(demoFlags).map(([f, v]) => [v.key, f])))};addEventListener('keydown',e=>{if(K[e.key])fetch('/demo/'+K[e.key]).then(tick)});tick();setInterval(tick,2000)</script></html>`;
