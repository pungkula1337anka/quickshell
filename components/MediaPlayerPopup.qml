// Compact, LVGL-inspired MPRIS player popup for DuckBar.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

PanelWindow {
    id: root

    property bool hovered: false
    property string trackTitle: "Nothing playing"
    property string trackArtist: "Start playback to see media"
    property string trackAlbum: ""
    property string artUrl: ""
    property var spectrumLevels: [0, 0, 0, 0]
    property string playbackStatus: "Stopped"
    property int trackLength: 0
    property real position: 0
    readonly property real progress: trackLength > 0
        ? Math.max(0, Math.min(1, position / trackLength)) : 0

    signal hoverChanged(bool hovered)

    visible: false
    anchors {
        top: true
        left: true
        right: true
    }
    margins.top: 40
    height: 470
    exclusiveZone: 0
    color: "transparent"
    focusable: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "duckbar:media-player"

    function formatTime(seconds) {
        const value = Math.max(0, Math.floor(Number(seconds) || 0))
        const minutes = Math.floor(value / 60)
        const remainder = value % 60
        return minutes + ":" + (remainder < 10 ? "0" : "") + remainder
    }

    Process {
        id: metadataProcess
        command: ["sh", "-lc",
            "player=$(playerctl -l 2>/dev/null | while IFS= read -r p; do [ \"$(playerctl -p \"$p\" status 2>/dev/null)\" = Playing ] && { printf '%s' \"$p\"; break; }; done); [ -n \"$player\" ] || player=$(playerctl -l 2>/dev/null | head -n1); [ -n \"$player\" ] && playerctl -p \"$player\" metadata --format '{{title}}|~|{{artist}}|~|{{album}}|~|{{mpris:length}}|~|{{mpris:artUrl}}' 2>/dev/null || true"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split("|~|")
                if (fields.length >= 3) {
                    root.trackTitle = fields[0] || "Unknown track"
                    root.trackArtist = fields[1] || "Unknown artist"
                    root.trackAlbum = fields[2] || ""
                    root.artUrl = fields.length > 4 ? fields[4] : ""
                    root.trackLength = fields.length > 3
                        ? Math.floor(Number(fields[3]) / 1000000) || 0 : 0
                } else {
                    root.trackTitle = "Nothing playing"
                    root.trackArtist = "Start playback to see media"
                    root.trackAlbum = ""
                    root.artUrl = ""
                    root.playbackStatus = "Stopped"
                    root.trackLength = 0
                    root.position = 0
                }
            }
        }
    }

    Process {
        id: statusProcess
        command: ["sh", "-lc", "player=$(playerctl -l 2>/dev/null | while IFS= read -r p; do [ \"$(playerctl -p \"$p\" status 2>/dev/null)\" = Playing ] && { printf '%s' \"$p\"; break; }; done); [ -n \"$player\" ] || player=$(playerctl -l 2>/dev/null | head -n1); [ -n \"$player\" ] && playerctl -p \"$player\" status 2>/dev/null || echo Stopped"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.playbackStatus = text.trim() || "Stopped"
        }
    }

    Process {
        id: positionProcess
        command: ["sh", "-lc", "player=$(playerctl -l 2>/dev/null | while IFS= read -r p; do [ \"$(playerctl -p \"$p\" status 2>/dev/null)\" = Playing ] && { printf '%s' \"$p\"; break; }; done); [ -n \"$player\" ] || player=$(playerctl -l 2>/dev/null | head -n1); [ -n \"$player\" ] && playerctl -p \"$player\" position 2>/dev/null || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: root.position = Math.max(0, Number(text.trim()) || 0)
        }
    }

    Process {
        id: cavaProcess
        // CAVA expects a filesystem path, not the file:// URL returned by Qt.resolvedUrl().
        command: ["cava", "-p", Quickshell.shellPath("media-cava.conf")]
        running: root.visible
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                const values = data.trim().replace(/;$/, "").split(";")
                    .map(v => Math.max(0, Math.min(100, Number(v) || 0)))
                if (values.length >= 4) root.spectrumLevels = values.slice(0, 4)
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length) console.warn("DuckBar CAVA:", text.trim())
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("DuckBar CAVA exited with code", exitCode)
        }
    }

    Process { id: previousProcess; command: ["sh", "-lc", "player=$(playerctl -l 2>/dev/null | while IFS= read -r p; do [ \"$(playerctl -p \"$p\" status 2>/dev/null)\" = Playing ] && { printf \"%s\" \"$p\"; break; }; done); [ -n \"$player\" ] || player=$(playerctl -l 2>/dev/null | head -n1); [ -n \"$player\" ] && playerctl -p \"$player\" previous"]; onExited: { statusProcess.running = true; metadataProcess.running = true } }
    Process {
        id: toggleProcess
        command: ["sh", "-lc",
            "player=$(playerctl -l 2>/dev/null | while IFS= read -r p; do [ \"$(playerctl -p \"$p\" status 2>/dev/null)\" = Playing ] && { printf '%s' \"$p\"; break; }; done); [ -n \"$player\" ] || player=$(playerctl -l 2>/dev/null | head -n1); if [ -n \"$player\" ]; then playerctl -p \"$player\" play-pause; else playlist=$(jq -r '.defaultPlaylist // \"/Pool/playlist.m3u\"' \"$HOME/.config/quickshell/media-config.json\" 2>/dev/null); [ -n \"$playlist\" ] || playlist=/Pool/playlist.m3u; mpv --playlist=\"$playlist\"; fi"]
        onExited: { statusProcess.running = true; metadataProcess.running = true }
    }
    Process { id: nextProcess; command: ["sh", "-lc", "player=$(playerctl -l 2>/dev/null | while IFS= read -r p; do [ \"$(playerctl -p \"$p\" status 2>/dev/null)\" = Playing ] && { printf \"%s\" \"$p\"; break; }; done); [ -n \"$player\" ] || player=$(playerctl -l 2>/dev/null | head -n1); [ -n \"$player\" ] && playerctl -p \"$player\" next"]; onExited: { statusProcess.running = true; metadataProcess.running = true } }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        onTriggered: {
            positionProcess.running = true
            statusProcess.running = true
        }
    }
    Timer {
        interval: 3000
        repeat: true
        running: root.visible
        onTriggered: metadataProcess.running = true
    }

    Rectangle {
        id: playerCard
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: playlistDrawer.open ? 550 : 380
        height: 430
        radius: 12
        color: "#10151e"
        border.width: 1
        border.color: "#00d9ff"
        clip: true
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        HoverHandler {
            onHoveredChanged: {
                root.hovered = hovered
                root.hoverChanged(hovered)
            }
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            ColumnLayout {
                Layout.preferredWidth: 380
                Layout.fillHeight: true
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                Layout.topMargin: 8
                Layout.bottomMargin: 8
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    text: root.trackTitle
                    color: "#edf2f7"
                    font.pixelSize: 15
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    Rectangle { width: 7; height: 7; radius: 4; color: root.playbackStatus === "Playing" ? "#39ff14" : "#596477" }
                    Text { text: root.playbackStatus.toUpperCase(); color: "#a6b5c5"; font.pixelSize: 9; font.bold: true }
                }

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 240
                    Layout.preferredHeight: 240

                    Rectangle {
                        id: circularCover
                        anchors.centerIn: parent
                        width: 88
                        height: 88
                        radius: width / 2
                        color: "#101b2b"
                        clip: true

                        Image {
                            id: coverArt
                            anchors.fill: parent
                            source: root.artUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            visible: status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "♫"
                            color: "#00f5ff"
                            font.pixelSize: 42
                            visible: coverArt.status !== Image.Ready
                        }
                    }

                    // Keep the 48-bar circular spectrum geometry and live CAVA levels intact.
                    Repeater {
                        model: 48
                        delegate: Rectangle {
                            required property int index
                            property real angle: (index / 48) * Math.PI * 2 - Math.PI / 2
                            property real level: root.spectrumLevels[index % 4] / 100
                            property real barLength: 6 + 68 * Math.pow(level, 1.35)
                            width: barLength
                            height: 6
                            radius: 3
                            color: Qt.hsva((index / 48 + level * 0.5) % 1, 1.0, 1.0, 1.0)
                            Behavior on color { ColorAnimation { duration: 130 } }
                            x: 120 + Math.cos(angle) * (44 + barLength / 2) - width / 2
                            y: 120 + Math.sin(angle) * (44 + barLength / 2) - height / 2
                            rotation: angle * 180 / Math.PI
                            transformOrigin: Item.Center
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.trackArtist + (root.trackAlbum.length ? "  ·  " + root.trackAlbum : "")
                    color: "#91a0b3"
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 4
                    radius: 2
                    color: "#25354d"
                    Rectangle { width: parent.width * root.progress; height: parent.height; radius: 2; color: "#72d6cf" }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: root.formatTime(root.position); color: "#7f8da1"; font.pixelSize: 9; font.family: "monospace" }
                    Item { Layout.fillWidth: true }
                    Text { text: root.trackLength > 0 ? root.formatTime(root.trackLength) : "--:--"; color: "#7f8da1"; font.pixelSize: 9; font.family: "monospace" }
                }

                // Utility icons line up directly above their matching transport buttons.
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 54
                    Layout.rightMargin: 54
                    spacing: 0
                    Text {
                        Layout.fillWidth: true
                        text: "♥"
                        color: "#ff3b55"
                        font.pixelSize: 20
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Text {
                        Layout.fillWidth: true
                        text: playlistToggle.containsMouse ? "󰝚" : "󰝚"
                        color: playlistToggle.containsMouse ? "#00f5ff" : "#d3dce8"
                        font.pixelSize: 19
                        horizontalAlignment: Text.AlignHCenter
                        MouseArea {
                            id: playlistToggle
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                playlistDrawer.open = !playlistDrawer.open
                                if (playlistDrawer.open) playlistProcess.running = true
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "󰆴"
                        color: "#d3dce8"
                        font.pixelSize: 18
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    Layout.leftMargin: 54
                    Layout.rightMargin: 54
                    spacing: 0
                    Repeater {
                        model: [
                            { glyph: "󰒮", action: "previous" },
                            { glyph: root.playbackStatus === "Playing" ? "󰏤" : "󰐊", action: "toggle" },
                            { glyph: "󰒭", action: "next" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            width: 38
                            height: 30
                            radius: 7
                            color: modelData.action === "toggle" ? "#123d55" : "#252e3d"
                            border.color: modelData.action === "toggle" ? "#00f5ff" : "#4d6380"
                            Text { anchors.centerIn: parent; text: modelData.glyph; color: "#d3dce8"; font.pixelSize: 16 }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.action === "previous") previousProcess.running = true
                                    else if (modelData.action === "next") nextProcess.running = true
                                    else toggleProcess.running = true
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: playlistDrawer
                property bool open: false
                property var entries: []
                Layout.preferredWidth: open ? 170 : 0
                Layout.fillHeight: true
                radius: 0
                color: "#182231"
                border.width: open ? 1 : 0
                border.color: "#00d9ff"
                clip: true
                Behavior on Layout.preferredWidth { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    opacity: playlistDrawer.open ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "PLAYLIST"; color: "#00f5ff"; font.pixelSize: 10; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "×"
                            color: "#a6b5c5"
                            font.pixelSize: 17
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: playlistDrawer.open = false }
                        }
                    }
                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: playlistDrawer.entries
                        spacing: 5
                        delegate: Text {
                            required property string modelData
                            width: ListView.view.width
                            text: modelData.split("/").pop()
                            color: "#d3dce8"
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                        ScrollBar.vertical: ScrollBar { }
                    }
                    Text {
                        text: playlistDrawer.entries.length + " tracks"
                        color: "#7f8da1"
                        font.pixelSize: 9
                    }
                }
            }
        }

        Process {
            id: playlistProcess
            command: ["sh", "-lc", "playlist=$(jq -r '.defaultPlaylist // \"/Pool/playlist.m3u\"' \"$HOME/.config/quickshell/media-config.json\" 2>/dev/null); [ -n \"$playlist\" ] || playlist=/Pool/playlist.m3u; [ -r \"$playlist\" ] && grep -v '^#' \"$playlist\" | sed '/^[[:space:]]*$/d' || true"]
            stdout: StdioCollector {
                onStreamFinished: playlistDrawer.entries = text.trim().length ? text.trim().split("\n") : []
            }
        }

        Rectangle {
            id: playlistDrawer
            property bool open: false
            property var entries: []
            x: open ? playerCard.width - width - 8 : playerCard.width + 4
            y: 42
            width: 170
            height: 330
            radius: 9
            color: "#182231"
            border.width: 1
            border.color: "#00d9ff"
            visible: x < playerCard.width
            z: 5
            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "×"
                        color: "#a6b5c5"
                        font.pixelSize: 17
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: playlistDrawer.open = false }
                    }
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: playlistDrawer.entries
                    spacing: 5
                    delegate: Text {
                        required property string modelData
                        width: ListView.view.width
                        text: modelData.split("/").pop()
                        color: "#d3dce8"
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                    ScrollBar.vertical: ScrollBar { }
                }
                Text {
                    text: playlistDrawer.entries.length + " tracks"
                    color: "#7f8da1"
                    font.pixelSize: 9
                }
            }
        }
    }
}
