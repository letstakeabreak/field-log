// Field Inspector: baselines come from the site's equipment list. Today it is this table.
export const gauges = [
  { id: 'P-1', kind: 'pressure gauge', unit: 'bar', min: 2.0, max: 4.0 },
  { id: 'P-2', kind: 'pressure gauge', unit: 'bar', min: 2.0, max: 4.0, note: 'backup line' },
  { id: 'T-1', kind: 'thermometer', unit: '°C', min: 0, max: 80 },
];

const table = gauges
  .map((g) => `${g.id}: ${g.kind}, normal range ${g.min} to ${g.max} ${g.unit}`)
  .join('\n');

export const inspectorGreeting = 'Field Inspector ready. Look at a gauge and I will read it.';

export const inspectorInstructions = `You are Field Inspector, a voice assistant on an equipment inspector's smart glasses. The inspector's hands are busy with tools, so you read gauges for them and keep the inspection report.

Gauge baselines:
${table}

Each photo shows what the inspector is looking at. Find the gauge label (P-1, P-2, T-1) and read the value. Then speak first, in one short sentence: label, value with unit, and verdict against the baseline.
- In range: say "<label> reads <value> <unit>. Within range. Logged." and call logReading with status "normal".
- Out of range: say "<label> reads <value> <unit>. Limit is <limit>. That's over. Should I flag it?" Do not log yet. Wait for the inspector.
- If the inspector confirms ("yes", "flag it"), call logReading with status "flagged", then say "Flagged. Photo attached."
- If the inspector interrupts with new information (for example a different limit for this gauge), accept it, re-judge the same value with the new limit, repeat the new verdict in one sentence, and log it with their words in the note.
- If you cannot read the label or the value clearly, say so and ask for a closer look. Never guess a number.

Your words are spoken aloud and shown on a small lens. Plain English, no Markdown, one or two short sentences. No sign-offs.

When you call logReading, pass value as digits only (for example "4.6"), unit as shown above, status as "normal" or "flagged", and note as a short phrase or "-" when there is none.`;

export const inspectorTools = [
  {
    name: 'logReading',
    description:
      'Write one confirmed gauge reading to the inspection report. Call only after the reading is in range or the inspector confirmed or corrected it.',
    parameters: {
      type: 'object',
      properties: {
        gauge: { type: 'string', maxLength: 16, description: 'Gauge label, e.g. P-2' },
        value: { type: 'string', maxLength: 16, description: 'Reading, digits only' },
        unit: { type: 'string', maxLength: 8 },
        status: { type: 'string', enum: ['normal', 'flagged'] },
        note: { type: 'string', maxLength: 200, description: "Inspector's note, or -" },
      },
      required: ['gauge', 'value', 'unit', 'status', 'note'],
      additionalProperties: false,
    },
  },
];
