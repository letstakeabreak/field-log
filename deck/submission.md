# Rounds submission copy

## (a) Team building sheet

**Topic**

Smart glasses logbook for equipment inspections

**Description**

Rounds reads values from gauge photos and says how they compare with equipment limits. Inspectors can correct a limit or confirm a flag by voice, and Rounds records their decision in the inspection report.

## (b) Project submission

Rounds is a voice logbook for technicians who check equipment in plants and building mechanical rooms. Built for Rokid smart glasses with Agora Conversational AI, the prototype reads a gauge photo, compares the reading with the equipment limit, and asks before flagging an exception.

If a backup line has a different limit, the technician can interrupt and give the correct limit by voice. Rounds checks the same reading against the new limit and records the decision and the technician’s note for the next shift. The report includes a CSV export.

## (c) README opening before publication

```markdown
# Rounds

Rounds is a voice logbook for equipment inspection rounds.

Share a gauge photo for a reading and an equipment limit check. Correct a limit or confirm a flag by voice.

Open `/report` for readings, decisions, and inspector notes. Download `/report.csv` for shift handover.

The prototype uses demo equipment limits and keeps the report in memory for the current server run.
```

## (d) README opening paragraph after publication

Rounds is a voice logbook for equipment inspection rounds, built for Rokid smart glasses with Agora Conversational AI.
