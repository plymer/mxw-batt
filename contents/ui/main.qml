import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.components as PlasmaComponents3

PlasmoidItem {
    id: root

    property string command: "/home/ryan/.local/bin/mxw report battery"
    property string sourceCommand: "/bin/sh -lc \"" + root.command + "\""
    property string valueText: "--"
    property bool showRefreshDebug: false
    property int normalIntervalMs: 10 * 60 * 1000
    property int probeIntervalMs: 15 * 1000
    property string deviceState: "startup"

    preferredRepresentation: compactRepresentation

    compactRepresentation: Item {
        implicitWidth: compactLabel.implicitWidth
        implicitHeight: compactLabel.implicitHeight

        PlasmaComponents3.Label {
            id: compactLabel
            anchors.fill: parent
            text: root.valueText
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: function(mouse) {
                if (mouse.button === Qt.LeftButton) {
                    root.refreshValue()
                }
            }
        }
    }

    fullRepresentation: Item {
        implicitWidth: fullLabel.implicitWidth
        implicitHeight: fullLabel.implicitHeight

        PlasmaComponents3.Label {
            id: fullLabel
            anchors.fill: parent
            text: root.valueText
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: function(mouse) {
                if (mouse.button === Qt.LeftButton) {
                    root.refreshValue()
                }
            }
        }
    }

    function refreshValue() {
        if (root.showRefreshDebug) {
            root.valueText = root.withRefreshDebug("refreshing")
        }

        executable.disconnectSource(root.sourceCommand)
        executable.connectSource(root.sourceCommand)
    }

    function classifyState(stdout, stderr, exitCode) {
        const line = stdout.replace(/\s+/g, " ").trim()
        const err = stderr.toLowerCase()

        if (/\d+\s*%/.test(line)) {
            return "awake"
        }

        if (err.includes("permission denied")) {
            return "permission"
        }

        if (err.includes("failed to open a device") || err.includes("no device") || err.includes("not found")) {
            return "offline"
        }

        if (exitCode !== undefined && Number(exitCode) !== 0) {
            return "error"
        }

        return "unknown"
    }

    function updateRefreshCadence(newState) {
        if (root.deviceState === newState) {
            return
        }

        root.deviceState = newState
        const nextInterval = newState === "awake" ? root.normalIntervalMs : root.probeIntervalMs
        refreshTimer.interval = nextInterval
        refreshTimer.restart()
    }

    function withRefreshDebug(text) {
        if (!root.showRefreshDebug) {
            return text
        }

        const now = new Date()
        const hh = String(now.getHours()).padStart(2, "0")
        const mm = String(now.getMinutes()).padStart(2, "0")
        const ss = String(now.getSeconds()).padStart(2, "0")
        return text + " · " + hh + ":" + mm + ":" + ss
    }

    Component.onCompleted: Qt.callLater(root.refreshValue)

    Plasma5Support.DataSource {
        id: executable
        engine: "executable"

        onNewData: function(sourceName, sourceData) {
            if (!sourceData) {
                return
            }

            const stdout = (sourceData["stdout"] || "").trim()
            const stderr = (sourceData["stderr"] || "").trim()
            const exitCode = sourceData["exit code"] ?? sourceData["exitCode"]
            const oneLine = stdout.replace(/\s+/g, " ")
            const errLine = stderr.replace(/\s+/g, " ")
            const state = root.classifyState(stdout, stderr, exitCode)

            root.updateRefreshCadence(state)

            console.log("mxw widget onNewData", sourceName, "exit", exitCode, "stdout", stdout, "stderr", stderr)

            if (oneLine.length > 0) {
                root.valueText = root.withRefreshDebug(oneLine)
            } else if (state === "offline") {
                root.valueText = root.withRefreshDebug("sleep/off")
            } else if (state === "permission") {
                root.valueText = root.withRefreshDebug("perm denied")
            } else if (stderr.length > 0) {
                root.valueText = root.withRefreshDebug(errLine.slice(0, 24))
            } else if (exitCode !== undefined && Number(exitCode) !== 0) {
                root.valueText = root.withRefreshDebug("exit " + exitCode)
            } else {
                root.valueText = root.withRefreshDebug("(empty)")
            }
        }
    }

    Timer {
        id: refreshTimer
        interval: root.normalIntervalMs
        repeat: true
        running: true
        onTriggered: root.refreshValue()
    }

}