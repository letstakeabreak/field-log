import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmdirSync, unlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

const command = fileURLToPath(new URL('./eval.js', import.meta.url));
const answerKey = new URL('./eval-answers.json', import.meta.url);
const perfect = () =>
  JSON.parse(readFileSync(answerKey, 'utf8')).map(({ file, gauge, value, unit }) => ({
    file,
    gauge,
    value,
    unit,
  }));

function run(t, content) {
  const dir = mkdtempSync(join(tmpdir(), 'field-eval-'));
  const result = join(dir, 'result.json');
  writeFileSync(result, content);
  t.after(() => {
    unlinkSync(result);
    rmdirSync(dir);
  });
  return spawnSync(process.execPath, [command, result], { encoding: 'utf8', timeout: 5000 });
}

test('정답 전체를 한 줄에 센다', (t) => {
  const readings = perfect();
  assert.equal(readings.length, 10);
  const result = run(t, JSON.stringify(readings));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, '정답 10 / 전체 10\n');
});

test('허용 오차 경계의 숫자 문자열은 맞고 틀린 계기와 값은 점수가 내려간다', (t) => {
  const readings = perfect();
  readings.find(({ file }) => file === 'props/shots/p2.png').value = '4.7';
  readings.find(({ file }) => file === 'props/shots/p1.png').gauge = 'P-2';
  readings.find(({ file }) => file === 'props/shots/t1.png').value = 95;
  const result = run(t, JSON.stringify(readings));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, '정답 8 / 전체 10\n');
});

test('중복 판독, 누락, 다른 단위, 숫자가 아닌 값은 오답이다', (t) => {
  const readings = perfect();
  readings.pop();
  readings[0].unit = 'psi';
  readings[1].value = '';
  readings.push({ ...readings[2] }, { file: 'unknown.png', gauge: 'P-1', value: 3.1 });
  const result = run(t, JSON.stringify(readings));
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, '정답 6 / 전체 10\n');
});

test('잘못된 JSON에는 종료 코드 2를 반환한다', (t) => {
  const result = run(t, '{');
  assert.equal(result.status, 2, result.stderr);
  assert.equal(result.stdout, '');
  assert.match(result.stderr, /JSON/);
});
