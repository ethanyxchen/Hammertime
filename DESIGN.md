# Hammertime Design Rules

Hammertime is a native macOS app. These rules decide how its interface is built, and every UI change follows them. Where they are silent, Apple's Human Interface Guidelines decide.

## 1. Standard controls first

- Prefer the standard SwiftUI and AppKit controls. They bring keyboard support, accessibility, appearance changes and future macOS updates for free.
- Build a custom control only when no standard one fits, and record why in a decision doc (section 10).
- Use SwiftUI by default. Drop to AppKit (`NSViewRepresentable`, `NSViewControllerRepresentable`) only where SwiftUI falls short, and keep each bridge small and inside the UI module.

| Need | Use |
| --- | --- |
| Windows and scenes | `WindowGroup`, `Window`, `Settings`, `MenuBarExtra` |
| Sidebar and detail layout | `NavigationSplitView` |
| Toolbars | `.toolbar` with `ToolbarItem` placements; `.toolbar(id:)` for customisable toolbars |
| Lists and tables | `List`, `Table`, `DisclosureGroup` |
| Forms and settings | `Form` with `.formStyle(.grouped)` |
| Actions | `Button` |
| On/off state | `Toggle` (`.switch`, `.checkbox`, or `.button` in toolbars) |
| Choosing one of a few | `Picker` (`.segmented`, `.menu`, `.radioGroup`) |
| Menus | `Menu`, `.contextMenu`, `CommandMenu`, `CommandGroup` |
| Transient content | `.popover`, `.sheet`, `.alert`, `.confirmationDialog`, `.inspector` |
| Icons | SF Symbols through `Image(systemName:)` |
| Translucent backgrounds | `Material` / `NSVisualEffectView` |

## 2. One UI module

- Shared UI lives in one Swift package target, `HammertimeUI`. Features import it instead of declaring their own colours, fonts, spacing or reusable controls.
- `HammertimeUI` holds no domain logic, persistence, networking or analytics.
- The app target owns scenes, windows, menu commands and navigation. Each feature owns its own layout and state.
- Each reusable component has SwiftUI previews covering its states: light and dark, disabled, and focused where it applies.
- When a component is replaced, mark the old one `@available(*, deprecated, message: "Use …")` and migrate its call sites.

## 3. Colour

- Use Apple's semantic colours: `.primary`, `.secondary`, and the `NSColor` system colours (`labelColor`, `secondaryLabelColor`, `separatorColor`, `windowBackgroundColor`, `controlBackgroundColor`, `textBackgroundColor`, `selectedContentBackgroundColor`).
- The brand colour is the asset catalog's `AccentColor`, read through `.tint` or `Color.accentColor`.
- Any colour the system lacks is a named colour in `HammertimeUI`'s asset catalog, with light, dark and high-contrast variants.
- Use `systemRed`, `systemOrange` and similar colours to communicate state, not to decorate.
- No literal colour values in feature code.
- Check every screen in light mode, dark mode, with Increase Contrast, with Reduce Transparency, and with a few different system accent colours.

## 4. Type

- Use text styles (`.body`, `.headline`, `.title2`, `.caption`) rather than fixed point sizes.
- Use SF Pro for the interface and SF Mono for code.
- Use `.monospacedDigit()` for numbers that change in place, like timers and counters.
- Capitalise menu items, buttons and window titles in title case, and descriptions in sentence case, as the HIG does.

## 5. Spacing, size and shape

- Spacing and corner radii come from small named scales in `HammertimeUI`; feature code does not write bare numbers.
- Prefer `.controlSize` and the system's button and container shapes over hand-tuned sizes and radii.
- Windows declare a minimum size and restore their frame on relaunch.

## 6. Surfaces

- Let popovers, menus, sheets and alerts use their system appearance; do not add borders or shadows on top.
- Use materials where content should show through (sidebars, panels over the desktop), not as ornament.

## 7. Icons

- Use SF Symbols. Custom glyphs are exported as custom SF Symbol templates, so they match the system's weights and scales.
- Pick one rendering mode per context and stay consistent within it.
- Use the same symbol for the same action everywhere it appears.

## 8. Motion

- Prefer the system's built-in transitions and SwiftUI's spring animations over hand-written timing.
- Honour `accessibilityReduceMotion`: replace movement with a cross-fade or an instant change.
- Never animate text the user is reading or typing.

## 9. Commands, accessibility and copy

- Every action is available from the menu bar, with a keyboard shortcut where it is used often. Toolbar and context-menu items mirror menu commands.
- Follow the standard menu layout (App, File, Edit, View, Window, Help) and never reassign a system shortcut.
- Every control has an accessible name. Icon-only controls get `.accessibilityLabel` and a matching `.help` tooltip.
- Everything works from the keyboard with visible focus, and VoiceOver reads each window in a sensible order.
- Buttons say what they do ("Delete Project", not "OK"). Errors say what happened and what to do next.
- All user-visible strings go through `String(localized:)` and a string catalog.

## 10. Decisions and review

- Record design decisions as short architecture decision records in `docs/decisions/YYYY-MM-DD-title.md` (Context, Decision, Consequences). Supersede old decisions rather than editing them.
- Every UI change includes before and after screenshots of the same state, in light and dark.
- Check changes in the built app, not only in previews.

## 11. Lint

Enforce the mechanical rules with SwiftLint custom rules:

- No literal colours outside `HammertimeUI`.
- No `.font(.system(size:))` outside `HammertimeUI`.
- No icon-only `Button` without an accessibility label.

Any exception carries a reason on the same line.
