# Settings open in a Settings window

## Context

Settings were a floating panel drawn inside the main window: a dimmed backdrop, a hand-built sidebar of panes, a custom rounded card with its own border and shadow, and custom section containers and toggle rows.

## Decision

Settings use SwiftUI's `Settings` scene with a `TabView` of Tracking, Accounts and App panes. Each pane is a `Form` with `.formStyle(.grouped)`. The standard App › Settings… item (⌘,), the menu bar menu and the sidebar's account footer all open it; it stays unavailable during onboarding and closes if onboarding begins.

Connection sheets opened from Settings attach to the Settings window. Sheets for signing in again from a notification, the menu bar or the Repositories page attach to the main window, as before.

Each pane hugs its form up to 560 points and scrolls beyond that, with the scroll indicator hidden. An always-visible scroller narrows the form, which changes its height by a fraction of a point; while the window resizes to a pane that fits, that flips the scroller on and off, and the pane lays out forever and its text fields refuse focus.

## Consequences

- Settings get the system's window, toolbar, tab and form appearance, keyboard navigation and window restoration for free.
- The main window no longer disables itself while Settings are open.
- `SettingsSection`, `SettingsToggle`, `SettingsRowStyle` and `PaneRow` are gone.
- A pane taller than 560 points scrolls by wheel or gesture only; it shows no scroller to drag.
