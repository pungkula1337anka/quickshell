// Configurable vertical file-shortcut panel for DuckBar.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

Item {
    id: root

    property string selectedPath: ""

    function openPath(path) {
        const home = Quickshell.env("HOME")
        if (!path || !home)
            return

        if (path === "~")
            selectedPath = home
        else if (path.startsWith("~/"))
            selectedPath = home + path.slice(1)
        else if (path === "$HOME")
            selectedPath = home
        else if (path.startsWith("$HOME/"))
            selectedPath = home + path.slice(5)
        else
            selectedPath = path

        openShortcut.running = true
    }

    FileView {
        id: shortcutConfig
        path: Quickshell.env("HOME") + "/.config/quickshell/shortcut-config.json"
        watchChanges: true

        JsonAdapter {
            property var shortcuts: [
                { "text": "Home", "icon": "󰋜", "path": Quickshell.env("HOME") },
                { "text": "Documents", "icon": "󰈙", "path": Quickshell.env("HOME") + "/Documents" },
                { "text": "Downloads", "icon": "󰇚", "path": Quickshell.env("HOME") + "/Downloads" },
                { "text": "Pictures", "icon": "󰉏", "path": Quickshell.env("HOME") + "/Pictures" }
            ]
        }

        onLoadFailed: writeAdapter()
    }

    Process {
        id: openShortcut
        command: ["xdg-open", root.selectedPath]
    }

    PanelWindow {
        id: panel
        anchors {
            left: true
            top: true
            bottom: true
        }
        margins {
            left: 8
            top: 42
            bottom: 8
        }
        implicitWidth: 62
        color: "transparent"
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "duckbar-shortcuts"

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: "#1e1e2e"
            border.color: "#38394e"
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 7

                Repeater {
                    model: shortcutConfig.adapter.shortcuts || []

                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        radius: 7
                        color: shortcutMouse.containsMouse ? "#3a89b4fa" : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: 110 }
                        }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 4
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.icon || "󰉋"
                                color: shortcutMouse.containsMouse ? "#ffffff" : "#89b4fa"
                                font.pixelSize: 20
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width
                                text: modelData.text || ""
                                color: "#cdd6f4"
                                font.pixelSize: 9
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: shortcutMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openPath(modelData.path)
                        }

                        ToolTip.visible: shortcutMouse.containsMouse
                        ToolTip.text: (modelData.text || "Open") + "\n" + (modelData.path || "")
                        ToolTip.delay: 450
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }
}
