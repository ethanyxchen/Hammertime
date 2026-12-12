# The merge banner shows a repository's transparent icon

## Context

The merge banner shows the merged repository's own icon, found in its file tree. A repository with a mobile app often ships iOS icons and an `apple-touch-icon.png`, which are opaque squares because iOS rounds them itself. Hammertime drew them as they were, so people saw a white tile where they expected a transparent icon. Supaterm, which people compared it to, avoids this by preferring web favicons.

## Decision

Hammertime ranks a repository's icon files in this order: a macOS `.icns`, `favicon.svg`, `favicon.png` or `favicon.ico`, the largest image of an Xcode icon set, `icon.png`, `icon.webp` or `appicon.png`, and last `apple-touch-icon.png`. Within a rank the shallowest file wins, then the largest. Dependencies, build output, tests, examples, scaffolding templates and coverage reports are ignored, so their favicons never stand in for the project's own.

The banner clips every icon to a continuous rounded rectangle with the `Radius.large` corner, the way iOS masks an app icon. A transparent icon keeps its shape, because its corners are already empty, and an opaque one reads as an app icon rather than a square.

## Consequences

A raster favicon outranks an Xcode icon set, so a repository whose only favicon is a small `.ico` shows a softer icon than its 1024-point app icon would give. An SVG favicon drawn in `currentColor` renders black, which is hard to see on the dark banner.
