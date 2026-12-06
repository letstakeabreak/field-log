import test from 'node:test';
import assert from 'node:assert/strict';
import { judge, advanceReading } from '../examples/agent/pages/call/judge.js';

// C11 section 3, Limit: the code decides in range or over; the model only reads the number.
test('Limit: 4.6 against max 4.0 is over, against max 5.0 is in range, and 4.0 itself is in range', () => {
  assert.equal(judge(4.6, { max: 4.0 }), 'over');
  assert.equal(judge(4.6, { max: 5.0 }), 'in');
  assert.equal(judge(4.0, { max: 4.0 }), 'in');
  assert.equal(judge('92', { max: 80 }), 'over');
  assert.equal(judge(1.5, { min: 2.0, max: 4.0 }), 'under');
});

test('Limit: an unreadable value or a missing limit gives no verdict', () => {
  assert.equal(judge(Number.NaN, { max: 4 }), null);
  assert.equal(judge('abc', { max: 4 }), null);
  assert.equal(judge(3, {}), null);
});

// C11 section 3, Reading: a draft only becomes confirmed or flagged; a confirmed reading never changes.
test('Reading: draft moves to confirmed or flagged, and finished readings stay put', () => {
  assert.equal(advanceReading('draft', 'confirm'), 'confirmed');
  assert.equal(advanceReading('draft', 'flag'), 'flagged');
  assert.equal(advanceReading('confirmed', 'flag'), 'confirmed');
  assert.equal(advanceReading('flagged', 'confirm'), 'flagged');
  assert.equal(advanceReading('draft', 'unknown'), 'draft');
});

// One report row per spoken reading; narrated tool text never becomes a row.
import { reportFromTurn } from '../examples/server/live-captions.js';
test('Report rows come from spoken readings only', () => {
  assert.deepEqual(reportFromTurn('Label P-1. P-1 reads 3.5 bar. Fine.'), {
    gauge: 'P-1',
    value: '3.5',
    unit: 'bar',
    status: 'normal',
    note: '-',
  });
  assert.equal(
    reportFromTurn('Label P-2. P-2 reads 4.6 bar. Over the limit of 4 bar. Flag it?'),
    null,
  );
  const p2 = { gauge: 'P-2', value: '4.6', unit: 'bar' };
  assert.equal(reportFromTurn('Flagged. Photo attached.', p2).status, 'flagged');
  assert.equal(
    reportFromTurn('P-1 reads 3.0 bar.Fine.Calling logReading with status "normal"'),
    null,
  );
});

test('a reading without a matching label line is never logged', () => {
  assert.equal(reportFromTurn('P-1 reads 2.3 bar. Fine.'), null);
  assert.equal(reportFromTurn('Label P-2. P-1 reads 2.3 bar. Fine.'), null);
  assert.equal(reportFromTurn('Label none.'), null);
});
