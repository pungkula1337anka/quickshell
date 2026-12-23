// Inline playlist panel used by the expandable Qwackify media popup.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Item {
    id: root

    property bool expanded: false
    property real panelHeight: expanded ? 250 : 0
    property var entries: []
    signal closeRequested()

    Layout.preferredWidth: 380
    Layout.preferredHeight: panelHeight
    opacity: expanded ? 1 : 0
    visible: expanded || panelHeight > 0.1
    clip: true

    Behavior on panelHeight {
        NumberAnimation { duration: 380; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: 220 }
    }

    onExpandedChanged: {
        if (expanded)
            refresh()
    }

    function refresh() {
        playlistProcess.running = true
    }

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: "#182231"
        border.width: 1
        border.color: "#00d9ff"
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "PLAYLIST"
                    color: "#00f5ff"
                    font.pixelSize: 11
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "×"
                    color: "#a6b5c5"
                    font.pixelSize: 20
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested()
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: "#304156" }

            ListView {
                id: playlistView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: root.entries
                spacing: 7
                delegate: Text {
                    required property string modelData
                    width: playlistView.width
                    text: modelData.split("/").pop()
                    color: "#d3dce8"
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
                ScrollBar.vertical: ScrollBar { }
            }

            Text {
                text: root.entries.length + " tracks"
                color: "#7f8da1"
                font.pixelSize: 10
            }
        }
    }

    Process {
        id: playlistProcess
        command: ["sh", "-lc", "playlist=$(jq -r '.defaultPlaylist // \"/Pool/playlist.m3u\"' \"$HOME/.config/quickshell/media-config.json\" 2>/dev/null); [ -n \"$playlist\" ] || playlist=/Pool/playlist.m3u; [ -r \"$playlist\" ] && grep -v '^#' \"$playlist\" | sed '/^[[:space:]]*$/d' || true"]
        stdout: StdioCollector {
            onStreamFinished: root.entries = text.trim().length ? text.trim().split("\n") : []
        }
    }
}
