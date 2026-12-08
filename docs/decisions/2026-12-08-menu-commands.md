# Menu commands mirror toolbar and context menus

## Context

Every action should be reachable from the menu bar, and system shortcuts must not be reassigned. Toggle Sidebar used ⌘S, the system Save shortcut, and Refresh, workspace actions and the help link had no menu home.

## Decision

- View uses the standard `SidebarCommands` (⌃⌘S), then Refresh (⌘R), Previous and Next Page, and one item per page.
- A Workspace menu offers the same colour, pin, rename, reset and stop-counting actions as the sidebar's context menu, for the selected workspace.
- Edit gets Find… (⌘F). Help holds Hammertime on GitHub.
- A merged pull request's Open on GitHub and Copy Link stay in its context menu only: the activity log has no selection for a menu command to act on.

## Consequences

`RefreshButton` and `WorkspaceMenu` are shared by the toolbar, context menus, the menu bar extra and the main menu.
