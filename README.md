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
- `mpv` (notification sound playback and default playlist), `playerctl`, `socat` (MPV IPC video-track detection), `cava`, `wlogout`
- Existing optional DuckBar commands: `yo`, `duckPUCK`, `zigduck-cli`, `zigduck-qt`, `jq`

Some indicators are optional, if a command is absent, its status may show as unavailable.


### Media player

The media popup uses CAVA to render a live four-band audio spectrum around the
current MPRIS player's cover art. Install CAVA and ensure its PulseAudio/PipeWire
Pulse input is available. The included `media-cava.conf` configures the four
ASCII bands consumed by the popup.

The default playlist is configured in
`~/.config/quickshell/media-config.json`:

```json
{
  "defaultPlaylist": "/Pool/playlist.m3u"
}
```

The popup discovers MPRIS players through `playerctl` and prefers a player
that is currently playing. Both VLC and MPV are supported when their MPRIS
interfaces are available:

- **MPV:** install/enable the `mpv-mpris` script/plugin, then restart MPV.
  MPV does not expose MPRIS by itself. MPV launched from Qwackify also opens
  `/tmp/qwackify-mpv.sock` for IPC; the popup reads MPV's selected video track
  from that socket and expands the video section only while a video track is
  active. Install `socat` for this detection to work. The plugin is commonly packaged as
  `mpv-mpris`; otherwise install it using its upstream instructions.
- **VLC:** enable the D-Bus control interface in VLC's preferences (Show
  settings: All → Interface → Control interfaces → D-Bus), then restart VLC.
  Make sure the VLC D-Bus interface plugin is installed.

Check detection with `playerctl -l`. VLC or MPV should appear in that list
while running. If the list is empty, the popup cannot read track details or
playback state yet.

When no MPRIS player is available, either play control starts MPV with this
playlist. If this repository is not already `~/.config/quickshell`, copy
`media-config.json` there. Restart Quickshell after changing the CAVA config.

### Left-side file shortcuts

DuckBar includes an optional vertical shortcut panel on the left side of the screen.
It reads `~/.config/quickshell/shortcut-config.json` and reloads the file when
it changes. The panel is transparent, stays faint until hovered, and grows only
as tall as its entries.

If this checkout is not already `~/.config/quickshell`, copy the example file:

```sh
cp /path/to/quickshell/shortcut-config.json ~/.config/quickshell/shortcut-config.json
```

Each shortcut has a display label (`text`), Nerd Font icon (`icon`), and
filesystem `path`. An optional `command` selects how that path is opened:

- Omit `command` (or use `xdg-open`) to open with the system default handler.
- Use `"$FILE_MANAGER"` to launch the executable named by the `FILE_MANAGER`
  environment variable; if unset, it falls back to `xdg-open`.
- Use `"$EDITOR"` to launch the executable named by the `EDITOR` environment
  variable; if unset, it falls back to `vi`.

The optional top-level `idleOpacity` value sets the panel's opacity while idle,
as a percentage from 0 to 100. Hovering always raises it to full opacity.

Entries may have a `children` array to create expandable folders. Clicking a
parent expands or collapses its children; clicking a leaf opens its path. For
example:

```json
{
  "idleOpacity": 12,
  "shortcuts": [
    {
      "text": "DOTFILES",
      "icon": "󰉋",
      "command": "$FILE_MANAGER",
      "path": "~/dotfiles"
    },
    {
      "text": "FLAKE",
      "icon": "󱄅",
      "command": "$EDITOR",
      "path": "~/dotfiles/flake.nix"
    },
    {
      "text": "Projects",
      "icon": "󰉋",
      "path": "~/Projects",
      "children": [
        {
          "text": "Project 1",
          "icon": "󰉋",
          "command": "$FILE_MANAGER",
          "path": "~/Projects/project1"
        },
        {
          "text": "Project 2",
          "icon": "󰉋",
          "command": "$FILE_MANAGER",
          "path": "~/Projects/project2"
        }
      ]
    }
  ]
}
```

Paths may be absolute or start with `~/` or `$HOME/`. Add, remove, or
reorder entries in the array to customize the panel. Restart Quickshell after
changing QML files; JSON changes are watched automatically.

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
