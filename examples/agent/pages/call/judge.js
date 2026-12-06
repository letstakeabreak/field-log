// Rounds Limit and Reading rules (docs/C11_ooux_tdd_backend.md section 3).
// The model only reads the number; this code decides the verdict, so the same value always gets the same answer.

/** Verdict for one value against a Limit: 'in', 'over', 'under', or null when either side is unknown. */
export function judge(value, limit) {
  const v = typeof value === 'number' ? value : Number.parseFloat(value);
  const max = Number.parseFloat(limit?.max);
  const min = Number.parseFloat(limit?.min);
  if (!Number.isFinite(v) || (!Number.isFinite(max) && !Number.isFinite(min))) return null;
  if (Number.isFinite(max) && v > max) return 'over';
  if (Number.isFinite(min) && v < min) return 'under';
  return 'in';
}

/** A draft Reading becomes confirmed or flagged once; finished readings never change. */
export function advanceReading(state, action) {
  if (state !== 'draft') return state;
  if (action === 'confirm') return 'confirmed';
  if (action === 'flag') return 'flagged';
  return state;
}
