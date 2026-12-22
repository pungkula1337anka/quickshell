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
- `mpv` (notification sound playback), `playerctl`, `wlogout`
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

Notification popups use a Wayland layer-shell overlay (OSD style), not normal Hyprland windows. The popup timer pauses while the pointer is over the notification and resumes when the pointer leaves.

The example settings file is `notification-config.json` in this repository. If this checkout is already `~/.config/quickshell`, it is in the correct place after pulling. Otherwise copy it into that directory:

```sh
cp /path/to/quickshell/notification-config.json ~/.config/quickshell/notification-config.json
```

Edit `~/.config/quickshell/notification-config.json` to customize notifications. Changes are read at startup; restart Quickshell after editing. Available settings:

| Key | Purpose |
| --- | --- |
| `soundFile` | Audio file played for each notification; empty string disables sound |
| `excludedApps` | App names excluded from history |
| `excludedDesktopEntries` | Desktop-entry IDs excluded from history |
| `excludeTransient` | Exclude transient notifications from history |
| `timeout` | Popup display time in milliseconds |
| `historyLimit` | Maximum number of saved notifications |
| `popupWidth`, `popupHeight` | Popup dimensions in pixels |
| `popupTop`, `popupRight` | Popup offset from the top-right screen corner |
| `popupRadius`, `popupPadding`, `popupSpacing` | Popup corner radius, inner padding and layout spacing |
| `popupAppFontSize`, `popupTitleFontSize`, `popupBodyFontSize`, `popupMetaFontSize` | Popup text sizes |
| `background`, `foreground`, `bodyColor`, `appColor`, `mutedColor` | Popup colors |
| `borderColor`, `urgentBorderColor` | Normal and urgent popup border colors |
| `historyWidth`, `historyHeight`, `historyMinWidth`, `historyMinHeight` | History window dimensions |
| `historyPadding`, `historySpacing`, `historyCardSpacing`, `historyCardPadding`, `historyCardRadius` | History layout and card spacing |
| `historyBackground`, `historyForeground`, `historyMutedColor`, `historyCardBackground` | History colors |
| `historyCardBorder`, `historyUrgentBorder`, `historySeparatorColor` | History borders and separator |
| `historyAppFontSize`, `historyTitleFontSize`, `historyBodyFontSize`, `historyMetaFontSize` | History text sizes |

Applications excluded from history are still shown as live popups.
