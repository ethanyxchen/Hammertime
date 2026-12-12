# The merge banner marks a merge with a badge on the repository icon

## Context

The merged stamp took about a third of the banner card's width, so pull request titles were cut off after a few words.

## Decision

- The banner card shows a merged badge, a merge glyph in the merged colour, on the bottom-trailing corner of the repository icon, instead of the merged stamp.
- The merge glyph is the custom `Merge` symbol: GitHub's git-merge Octicon (MIT) redrawn with solid dots and heavier lines so it reads at badge size.
- The badge pops in on a spring at the same moment the stamp's sweep would start, with a short burst of sparkles. It runs on the celebration's hand-written timeline for the same reason the stamp does.
- With Reduce Motion on, the badge fades in without sparkles.
- The activity list keeps the merged stamp, where rows have room for it.

## Consequences

The title and detail lines take the card's full width after the icon. The badge says "Merged" only to VoiceOver, so the card no longer spells the word out on screen.
