// DuckBar notification daemon, large popup and Hyprland-managed history window.
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications

Item {
    id: root
    property var history: []
    property var latest: null
    property int ageTick: 0
    property bool popupHovered: false
    property string soundFile: configFile.adapter.soundFile
    property var excludedApps: configFile.adapter.excludedApps
    property var excludedDesktopEntries: configFile.adapter.excludedDesktopEntries
    property int popupTimeout: configFile.adapter.timeout
    property int historyLimit: configFile.adapter.historyLimit

    function timeAgo(timestamp) {
        const seconds = Math.max(0, Math.floor((Date.now() - Number(timestamp)) / 1000))
        if (seconds < 60) return "just now"
        if (seconds < 3600) {
            const minutes = Math.floor(seconds / 60)
            return minutes + " min" + (minutes === 1 ? "" : "s") + " ago"
        }
        if (seconds < 86400) {
            const hours = Math.floor(seconds / 3600)
            return hours + " hour" + (hours === 1 ? "" : "s") + " ago"
        }
        const days = Math.floor(seconds / 86400)
        if (days < 7) return days + " day" + (days === 1 ? "" : "s") + " ago"
        return Qt.formatDateTime(new Date(Number(timestamp)), "yyyy-MM-dd HH:mm")
    }

    function isExcluded(n) {
        return (configFile.adapter.excludeTransient && n.transient)
            || excludedApps.indexOf(n.appName) !== -1
            || excludedDesktopEntries.indexOf(n.desktopEntry) !== -1
    }
    function addToHistory(n) {
        if (isExcluded(n)) return
        const entry = {
            id: n.id, appName: n.appName || "Notification",
            desktopEntry: n.desktopEntry || "", appIcon: n.appIcon || "",
            summary: n.summary || "", body: n.body || "",
            urgency: Number(n.urgency), timestamp: Date.now()
        }
        let next = root.history.slice()
        next.unshift(entry)
        if (next.length > root.historyLimit) next = next.slice(0, root.historyLimit)
        root.history = next
        historyFile.adapter.history = next
        historyFile.writeAdapter()
    }
    function removeHistoryItem(timestamp) {
        const next = root.history.filter(item => item.timestamp !== timestamp)
        root.history = next
        historyFile.adapter.history = next
        historyFile.writeAdapter()
    }
    function clearHistory() {
        root.history = []
        historyFile.adapter.history = []
        historyFile.writeAdapter()
    }
    function openHistory() {
        // Explicitly show and raise the native toplevel. Setting visible alone
        // can leave an already-created Qt window behind another surface.
        historyWindow.show()
        historyWindow.raise()
        historyWindow.requestActivate()
    }

    NotificationServer {
        id: notificationServer
        keepOnReload: true
        actionsSupported: false
        bodyMarkupSupported: false
        imageSupported: true
        persistenceSupported: true
        onNotification: notif => {
            notif.tracked = true
            root.latest = notif
            root.addToHistory(notif)
            popupWindow.visible = true
            popupTimer.interval = Math.max(1000, root.popupTimeout)
            if (!root.popupHovered) popupTimer.restart()
            if (root.soundFile.length > 0) {
                // Stop an in-progress playback before starting the sound again.
                soundProcess.running = false
                Qt.callLater(() => soundProcess.running = true)
            }
        }
    }
    Process {
        id: soundProcess
        command: ["mpv", "--no-video", "--really-quiet", "--force-window=no", root.soundFile]
    }

    FileView {
        id: configFile
        path: Quickshell.env("HOME") + "/.config/quickshell/notification-config.json"
        watchChanges: false
        JsonAdapter {
            property string soundFile: "/home/pungkula/dotfiles/modules/themes/sounds/relax.mp3"
            property var excludedApps: []
            property var excludedDesktopEntries: []
            property bool excludeTransient: true
            property int timeout: 9000
            property int historyLimit: 500
            property int popupWidth: 560
            property int popupHeight: 230
            property int popupTop: 48
            property int popupRight: 24
            property int popupRadius: 18
            property int popupPadding: 24
            property int popupSpacing: 12
            property string background: "#1e1e2e"
            property string foreground: "#cdd6f4"
            property string bodyColor: "#bac2de"
            property string appColor: "#89dceb"
            property string mutedColor: "#6c7086"
            property string borderColor: "#554b89b4"
            property string urgentBorderColor: "#f38ba8"
        }
        onLoadFailed: writeAdapter()
    }

    FileView {
        id: historyFile
        path: Quickshell.env("HOME") + "/.config/quickshell/notification-history.json"
        watchChanges: false
        JsonAdapter {
            id: historyAdapter
            property var history: []
        }
        onLoaded: root.history = historyAdapter.history || []
        onLoadFailed: writeAdapter()
        onAdapterUpdated: writeAdapter()
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.ageTick++
    }

    Timer {
        id: popupTimer
        interval: root.latest && root.latest.expireTimeout > 0
            ? Math.max(4000, root.latest.expireTimeout * 1000) : 9000
        repeat: false
        onTriggered: {
            if (!root.popupHovered) popupWindow.visible = false
        }
    }

    // Layer-shell overlay: an OSD-style surface, not a Hyprland toplevel.
    PanelWindow {
        id: popupWindow
        visible: false
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quack-notification"
        anchors {
            top: true
            right: true
        }
        margins {
            top: configFile.adapter.popupTop
            right: configFile.adapter.popupRight
        }
        implicitWidth: configFile.adapter.popupWidth
        implicitHeight: configFile.adapter.popupHeight
        exclusiveZone: 0
        focusable: false
        color: "transparent"
        Rectangle {
            anchors.fill: parent
            radius: configFile.adapter.popupRadius
            color: configFile.adapter.background
            border.color: root.latest && Number(root.latest.urgency) >= 2
                ? configFile.adapter.urgentBorderColor : configFile.adapter.borderColor
            border.width: 2
            HoverHandler {
                onHoveredChanged: {
                    root.popupHovered = hovered
                    if (hovered) popupTimer.stop()
                    else if (popupWindow.visible) popupTimer.restart()
                }
            }
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: configFile.adapter.popupPadding
            spacing: configFile.adapter.popupSpacing
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: root.latest ? (root.latest.appName || "Notification") : "Notification"
                    color: configFile.adapter.appColor; font.pixelSize: 14; font.bold: true
                    Layout.fillWidth: true; elide: Text.ElideRight
                }
                Button { text: "×"; onClicked: { popupTimer.stop(); popupWindow.visible = false } }
            }
            Text {
                Layout.fillWidth: true
                text: root.latest ? (root.latest.summary || "") : ""
                color: configFile.adapter.foreground; font.pixelSize: 24; font.bold: true
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true; Layout.fillHeight: true
                text: root.latest ? (root.latest.body || "") : ""
                color: configFile.adapter.bodyColor; font.pixelSize: 17
                wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
            }
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: root.latest ? Qt.formatDateTime(new Date(), "HH:mm") : ""
                    color: configFile.adapter.mutedColor; font.pixelSize: 11; Layout.fillWidth: true
                }
                Button { text: "History"; onClicked: { popupTimer.stop(); popupWindow.visible = false; root.openHistory() } }
                Button {
                    text: "Dismiss"
                    onClicked: { popupTimer.stop(); if (root.latest) root.latest.dismiss(); popupWindow.visible = false }
                }
            }
        }
    }

    // Native Qt toplevel, like the existing weather/calendar windows:
    // Hyprland can focus, move, resize and match it with window rules.
    Window {
        id: historyWindow
        visible: false
        title: "Quack Notification History"
        flags: Qt.Window | Qt.FramelessWindowHint
        x: Math.max(0, (Screen.width - width) / 2)
        y: Math.max(0, (Screen.height - height) / 2)
        width: 720
        height: 820
        minimumWidth: 520
        minimumHeight: 420
        color: "transparent"
        onVisibleChanged: {
            if (visible) {
                raise()
                requestActivate()
            }
        }
        Shortcut { sequence: "Escape"; onActivated: historyWindow.visible = false }
        Rectangle {
            anchors.fill: parent
            radius: 16; color: "#1e1e2e"
            border.color: "#4935d875"; border.width: 1
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 2
                    Text { text: "Notification history"; color: "#cdd6f4"; font.pixelSize: 23; font.bold: true }
                    Text { text: root.history.length + " saved notifications"; color: "#6c7086"; font.pixelSize: 12 }
                }
                Button { text: "Clear all"; enabled: root.history.length > 0; onClicked: root.clearHistory() }
                Button { text: "Close"; onClicked: historyWindow.visible = false }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: "#45475a" }
            ListView {
                id: historyList
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; spacing: 9; model: root.history
                delegate: Rectangle {
                    required property var modelData
                    width: historyList.width
                    height: cardColumn.implicitHeight + 24
                    radius: 11; color: "#242436"
                    border.color: modelData.urgency >= 2 ? "#6b354b" : "#38394e"
                    ColumnLayout {
                        id: cardColumn
                        anchors.fill: parent; anchors.margins: 12; spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: modelData.appName; color: "#89dceb"
                                font.pixelSize: 12; font.bold: true
                                Layout.fillWidth: true; elide: Text.ElideRight
                            }
                            Text {
                                text: root.ageTick >= 0
                                    ? root.timeAgo(modelData.timestamp) + " · " + Qt.formatDateTime(new Date(modelData.timestamp), "yyyy-MM-dd HH:mm")
                                    : ""
                                color: "#6c7086"; font.pixelSize: 10
                            }
                            Button { text: "Remove"; onClicked: root.removeHistoryItem(modelData.timestamp) }
                        }
                        Text {
                            Layout.fillWidth: true; text: modelData.summary
                            color: "#cdd6f4"; font.pixelSize: 17; font.bold: true
                            wrapMode: Text.Wrap
                        }
                        Text {
                            Layout.fillWidth: true; text: modelData.body
                            color: "#bac2de"; font.pixelSize: 13
                            wrapMode: Text.Wrap; textFormat: Text.PlainText
                        }
                    }
                }
                ScrollBar.vertical: ScrollBar {}
                Text {
                    anchors.centerIn: parent
                    visible: root.history.length === 0
                    text: "No notifications saved yet"
                    color: "#6c7086"; font.pixelSize: 15
                }
            }
        }
    }
}
