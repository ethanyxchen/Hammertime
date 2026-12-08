# The merge celebration keeps its own timing and bridges

## Context

The rules prefer system transitions and springs, and ask AppKit bridges to live in `HammertimeUI`.

## Decision

- The hammer swing, glass shatter, screen cracks, banner slide and merged stamp stay on hand-written timelines, because each frame is synchronised with the impact and shatter sounds and the SceneKit hammer.
- With Reduce Motion on, a merge reveals at once with no slam, the banner and new rows fade in instead of sliding, the stamp fades in without sparkles, removed rows fade out, and the onboarding capsule does not fly to the menu bar.
- The SceneKit view (`Lens`) and the page snapshot (`PageCapture`) stay inside the celebration feature, because they depend on its 3D assets and timing. Generic bridges moved to `HammertimeUI`.
- Simple transitions that are not synchronised (banner exit, the onboarding capsule's return, the merge list) use SwiftUI springs.

## Consequences

The celebration's timing constants remain in `Slam`, `Swing` and `Entrance`.
