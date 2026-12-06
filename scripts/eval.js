import { readFileSync } from 'node:fs';

const resultPath = process.argv[2];
if (process.argv.length !== 3) {
  console.error('사용법: node scripts/eval.js <결과.json>');
  process.exit(2);
}

let readings;
try {
  readings = JSON.parse(readFileSync(resultPath, 'utf8'));
} catch {
  console.error('결과 파일을 읽을 수 없거나 올바른 JSON이 아니야.');
  process.exit(2);
}
if (!Array.isArray(readings)) {
  console.error('결과 JSON의 최상위 값은 판독 항목 배열이어야 해.');
  process.exit(2);
}

const answers = JSON.parse(readFileSync(new URL('./eval-answers.json', import.meta.url), 'utf8'));
const byFile = new Map();
for (const reading of readings) {
  if (typeof reading?.file === 'string') {
    byFile.set(reading.file, byFile.has(reading.file) ? null : reading);
  }
}

function matches(answer) {
  const reading = byFile.get(answer.file);
  if (reading?.gauge !== answer.gauge) return false;
  if (reading.unit !== undefined && reading.unit !== answer.unit) return false;

  const raw = reading.value;
  const value = typeof raw === 'string' && /^[+-]?(?:\d+\.?\d*|\.\d+)$/.test(raw.trim())
    ? Number(raw)
    : raw;
  if (!Number.isFinite(value)) return false;

  // 소수의 부동소수점 표현 때문에 허용 오차 경계가 오답이 되지 않게 한다.
  const rounding = Number.EPSILON * Math.max(1, Math.abs(value), Math.abs(answer.value));
  return Math.abs(value - answer.value) <= answer.tolerance + rounding;
}

console.log(`정답 ${answers.filter(matches).length} / 전체 ${answers.length}`);
