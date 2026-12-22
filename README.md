# **QuickShell**

Quickshell configuration for Hyprland.

## DuckBar

The panel entry point is `shell.qml`.

### Runtime dependencies

The panel expects these commands to be available in `PATH`:

- `quickshell` / `qs`
- `hyprctl`, `hyprlauncher`
- `fd`, `fzf`, `xdg-open`
- `wpctl` (WirePlumber), `nmcli`, `nm-connection-editor`
- `brightnessctl`, `hyprsunset`
- `curl` (weather lookup through wttr.in)
- `gnome-calendar`, `zenity` (calendar and ICS file picker)
- `paplay` (optional custom notification sound), `playerctl`, `wlogout`
- Existing optional DuckBar commands: `yo`, `duckPUCK`, `zigduck-cli`, `zigduck-qt`, `jq`

Some indicators are optional, if a command is absent, its status may show as unavailable.


### Calendar files

The calendar menu opens GNOME Calendar, imports an `.ics` file by copying it to
`~/Documents/Calendar/ICS` (or `$XDG_DOCUMENTS_DIR/Calendar/ICS`) and opening
the copied file with the system's default handler, or opens that folder. Whether
the desktop calendar app imports the file automatically depends on the installed
ICS handler; this is not the same as subscribing to a remote calendar URL.


### Notifications

QuickShell owns the desktop notification D-Bus service through Quickshell.Services.Notifications. Disable Mako (and any other notification daemon) so it does not own org.freedesktop.Notifications. Applications using notify-send can then send notifications directly to DuckBar.

Notification history is stored at ~/.config/quickshell/notification-history.json. The history viewer is a regular Qt Quick top-level window, not a layer-shell panel, so Hyprland can manage, move, resize, focus, and assign it to workspaces like the weather, network, and calendar windows. Its window title is "Quack Notification History".

To customize notification audio, set soundFile in components/NotificationCenter.qml to a local audio file. Set it to an empty string to disable sound. Add application names or desktop-entry IDs to excludedApps / excludedDesktopEntries in that file to keep matching notifications out of history; they still appear as live popups.
