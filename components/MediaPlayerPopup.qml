// Compact, LVGL-inspired MPRIS player popup for DuckBar.
import QtQuick
import QtQuick.Layouts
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
    height: 224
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
        width: 420
        height: 204
        radius: 12
        color: "#10151e"
        border.width: 1
        border.color: "#344b59"

        HoverHandler {
            onHoveredChanged: {
                root.hovered = hovered
                root.hoverChanged(hovered)
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 15
            Item {
                Layout.preferredWidth: 132
                Layout.preferredHeight: 132

                // Frame the cover with spectrum bars on all four sides.
                Image {
                    id: coverArt
                    anchors.centerIn: parent
                    width: 88
                    height: 88
                    source: root.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    visible: status === Image.Ready
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 88
                    height: 88
                    color: "#202b37"
                    visible: coverArt.status !== Image.Ready
                    Text { anchors.centerIn: parent; text: "♫"; color: "#86d9d0"; font.pixelSize: 42 }
                }

                // Top edge: vertical bars grow down toward the artwork.
                Row {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 104
                    height: 18
                    spacing: 20
                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            required property int index
                            width: 11
                            height: Math.max(4, 18 * root.spectrumLevels[index] / 100)
                            anchors.bottom: parent.bottom
                            radius: 3
                            color: ["#72d6cf", "#91c9ef", "#c5a6f5", "#f5c2e7"][index]
                        }
                    }
                }

                // Bottom edge: vertical bars grow up toward the artwork.
                Row {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 104
                    height: 18
                    spacing: 20
                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            required property int index
                            width: 11
                            height: Math.max(4, 18 * root.spectrumLevels[index] / 100)
                            anchors.top: parent.top
                            radius: 3
                            color: ["#72d6cf", "#91c9ef", "#c5a6f5", "#f5c2e7"][index]
                        }
                    }
                }

                // Left edge: horizontal bars grow right toward the artwork.
                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 104
                    spacing: 20
                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            required property int index
                            width: Math.max(4, 18 * root.spectrumLevels[index] / 100)
                            height: 11
                            anchors.left: parent.left
                            radius: 3
                            color: ["#72d6cf", "#91c9ef", "#c5a6f5", "#f5c2e7"][index]
                        }
                    }
                }

                // Right edge: horizontal bars grow left toward the artwork.
                Column {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 104
                    spacing: 20
                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            required property int index
                            width: Math.max(4, 18 * root.spectrumLevels[index] / 100)
                            height: 11
                            anchors.right: parent.right
                            radius: 3
                            color: ["#72d6cf", "#91c9ef", "#c5a6f5", "#f5c2e7"][index]
                        }
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 7
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "AUDIO / LIVE"; color: "#72d6cf"; font.pixelSize: 9; font.bold: true; font.letterSpacing: 1.4 }
                    Item { Layout.fillWidth: true }
                    Rectangle { width: 7; height: 7; radius: 4; color: root.playbackStatus === "Playing" ? "#75d49a" : "#596477" }
                    Text { text: root.playbackStatus.toUpperCase(); color: "#a6b5c5"; font.pixelSize: 9; font.bold: true }
                }
                Text { Layout.fillWidth: true; text: root.trackTitle; color: "#edf2f7"; font.pixelSize: 16; font.bold: true; elide: Text.ElideRight }
                Text { Layout.fillWidth: true; text: root.trackArtist + (root.trackAlbum.length ? "  ·  " + root.trackAlbum : ""); color: "#91a0b3"; font.pixelSize: 10; elide: Text.ElideRight }
                Item { Layout.fillHeight: true }
                Rectangle {
                    Layout.fillWidth: true
                    height: 4
                    radius: 2
                    color: "#30394a"
                    Rectangle { width: parent.width * root.progress; height: parent.height; radius: 2; color: "#72d6cf" }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: root.formatTime(root.position); color: "#7f8da1"; font.pixelSize: 9; font.family: "monospace" }
                    Item { Layout.fillWidth: true }
                    Text { text: root.trackLength > 0 ? root.formatTime(root.trackLength) : "--:--"; color: "#7f8da1"; font.pixelSize: 9; font.family: "monospace" }
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 22
                    Repeater {
                        model: [
                            { glyph: "󰒮", action: "previous" },
                            { glyph: root.playbackStatus === "Playing" ? "󰏤" : "󰐊", action: "toggle" },
                            { glyph: "󰒭", action: "next" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: modelData.action === "toggle" ? 36 : 28
                            height: 28
                            radius: 7
                            color: modelData.action === "toggle" ? "#284b52" : "#252e3d"
                            border.color: modelData.action === "toggle" ? "#72d6cf" : "#3c485b"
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
        }
    }
}
