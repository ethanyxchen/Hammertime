# Custom views kept for progress and history

## Context

The design rules prefer standard controls and ask for a record wherever a custom one stays.

## Decision

These stay custom because no standard control shows the same information:

- `SegmentMeter`: progress toward a target split into one segment per PR, coloured by workspace share, with an over-target colour and a pace marker. `ProgressView` and `Gauge` show one fraction only.
- The 13-week heatmap on the activity page. There is no system calendar heatmap. Each day uses the standard `.help` tooltip instead of the previous hand-drawn one.
- `LineChanges`: GitHub's added and removed line counts with a five-block size bar.
- `Lamp`: a small status light beside today's status and the account footer.
- `MergedStamp` and the merge banner card, which belong to the merge celebration.

## Consequences

Each lives in `HammertimeUI` (or the celebration feature for the last item), uses semantic or named colours, and hides from VoiceOver behind a labelled parent element.
