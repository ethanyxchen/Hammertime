# The heatmap keeps its own hover readout

Supersedes the heatmap tooltip point in `2026-12-08-custom-visualisations.md`.

## Context

The design audit replaced the heatmap's hover readout with a standard `.help` tooltip on each day. The heatmap is a single VoiceOver element, which hides its cells, so those tooltips never appeared, and hovering showed nothing. Standard tooltips also wait about a second before showing, which is slow for scanning a grid of days.

## Decision

The heatmap shows its own readout as soon as the pointer is over a day, with a ring around that day, as it did before the audit. The readout uses system colours (primary background, window-background text) and the shared spacing and radius scales.

## Consequences

Hovering reads out the date, the number of merged PRs and whether it was the Hammer Day. VoiceOver still reads the whole heatmap as one summary.
