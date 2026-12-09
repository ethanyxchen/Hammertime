# The count view chooses its window

## Context

Without targets, Hammertime counted only today. People wanted a longer view, such as the last 30 days or the calendar month. The targets view already shows the day, week and month, so the choice only matters when targets are off.

## Decision

With targets off, Settings shows a Count picker: Today, Custom and This month. Custom reveals a "Last [N] days" row, from 1 to 90 days, the length of the stored history. One day is the same as Today. The choice drives the first tally in the window, the menu bar number and the menu's counts. The heatmap, Most productive and the daily list stay as they are.

The option is called Custom, not "Last N days", because a placeholder letter is not user copy and the row below already reads as a phrase. It has no ellipsis, because nothing opens.

The number field with a stepper is a shared `NumberStepper` in `HammertimeUI`, used for the daily targets too. It commits on Return or when focus leaves, and always shows the value it stored.

## Consequences

The window syncs with the other settings. Any stored value it cannot read falls back to Today, and day counts outside 1–90 are clamped.
