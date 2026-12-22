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
            "playerctl metadata --format '{{title}}|~|{{artist}}|~|{{album}}|~|{{mpris:length}}' 2>/dev/null || true"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split("|~|")
                if (fields.length >= 3) {
                    root.trackTitle = fields[0] || "Unknown track"
                    root.trackArtist = fields[1] || "Unknown artist"
                    root.trackAlbum = fields[2] || ""
                    root.trackLength = fields.length > 3
                        ? Math.floor(Number(fields[3]) / 1000000) || 0 : 0
                } else {
                    root.trackTitle = "Nothing playing"
                    root.trackArtist = "Start playback to see media"
                    root.trackAlbum = ""
                    root.playbackStatus = "Stopped"
                    root.trackLength = 0
                    root.position = 0
                }
            }
        }
    }

    Process {
        id: statusProcess
        command: ["playerctl", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.playbackStatus = text.trim() || "Stopped"
        }
    }

    Process {
        id: positionProcess
        command: ["sh", "-lc", "playerctl position 2>/dev/null || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: root.position = Math.max(0, Number(text.trim()) || 0)
        }
    }

    Process { id: previousProcess; command: ["playerctl", "previous"] }
    Process {
        id: toggleProcess
        command: ["sh", "-lc",
            "if playerctl status >/dev/null 2>&1; then playerctl play-pause; else playlist=$(jq -r '.defaultPlaylist // \"/Pool/playlist.m3u\"' \"$HOME/.config/quickshell/media-config.json\" 2>/dev/null); [ -n \"$playlist\" ] || playlist=/Pool/playlist.m3u; mpv --playlist=\"$playlist\"; fi"]
    }
    Process { id: nextProcess; command: ["playerctl", "next"] }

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
        width: 376
        height: 204
        radius: 12
        color: "#171b27"
        border.width: 1
        border.color: "#3d5265"

        HoverHandler {
            onHoveredChanged: {
                root.hovered = hovered
                root.hoverChanged(hovered)
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 13
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    width: 34
                    height: 34
                    radius: 7
                    color: "#263746"
                    border.color: "#4b7284"
                    Text {
                        anchors.centerIn: parent
                        text: "♫"
                        color: "#72d6cf"
                        font.pixelSize: 20
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "NOW PLAYING"
                        color: "#72d6cf"
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 1.5
                    }
                    Text {
                        text: root.playbackStatus.toUpperCase()
                        color: "#e5a65b"
                        font.pixelSize: 9
                        font.bold: true
                    }
                }

                Rectangle {
                    width: 7
                    height: 7
                    radius: 4
                    color: root.playbackStatus === "Playing" ? "#75d49a" : "#596477"
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: "#30394a" }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true
                    text: root.trackTitle
                    color: "#edf2f7"
                    font.pixelSize: 16
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: root.trackArtist + (root.trackAlbum.length ? "  ·  " + root.trackAlbum : "")
                    color: "#91a0b3"
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Rectangle {
                    Layout.fillWidth: true
                    height: 5
                    radius: 3
                    color: "#30394a"
                    Rectangle {
                        width: parent.width * root.progress
                        height: parent.height
                        radius: 3
                        color: "#72d6cf"
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: root.formatTime(root.position)
                        color: "#7f8da1"
                        font.pixelSize: 9
                        font.family: "monospace"
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.trackLength > 0 ? root.formatTime(root.trackLength) : "--:--"
                        color: "#7f8da1"
                        font.pixelSize: 9
                        font.family: "monospace"
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 23

                Repeater {
                    model: [
                        { glyph: "󰒮", action: "previous" },
                        { glyph: root.playbackStatus === "Playing" ? "󰏤" : "󰐊", action: "toggle" },
                        { glyph: "󰒭", action: "next" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: modelData.action === "toggle" ? 37 : 30
                        height: modelData.action === "toggle" ? 31 : 28
                        radius: 7
                        color: modelData.action === "toggle" ? "#284b52" : "#252e3d"
                        border.color: modelData.action === "toggle" ? "#72d6cf" : "#3c485b"
                        Text {
                            anchors.centerIn: parent
                            text: modelData.glyph
                            color: modelData.action === "toggle" ? "#a5eee4" : "#d3dce8"
                            font.pixelSize: 17
                        }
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
