import QtQuick
import Linpixel
import "components"

// The collapsed notch: now playing on the left, live status on the right.
Item {
    id: root
    readonly property real padX: Math.round(12 * Theme.s)
    readonly property bool showLyric: Config.showLyricsInPill && Media.playing && Media.lyricLine !== ""
    // Idle: nothing playing and no status to show, so the clock sits alone in the middle, larger.
    readonly property bool idle: Config.pillContent === "clock" && !Media.playing && !Stats.anyCritical
                                 && Agents.waiting === 0 && Agents.working === 0 && !Notch.timerActive
    implicitWidth: idle ? bigClock.implicitWidth + Math.round(56 * Theme.s)
                        : left.width + right.width + padX * 2 + (left.width > 0 && right.width > 0 ? Math.round(28 * Theme.s) : 0)

    Text {
        id: bigClock
        anchors.centerIn: parent
        visible: root.idle
        text: root.time
        color: Theme.text
        font.pixelSize: Math.round(15 * Theme.s)
        font.weight: Font.Bold
        font.family: Theme.mono; font.features: { "tnum": 1 }
    }

    readonly property string timeFormat: Qt.locale().timeFormat(Locale.ShortFormat).toLowerCase().indexOf("ap") >= 0 ? "h:mm" : "HH:mm"
    property string time: Qt.formatTime(new Date(), timeFormat)
    Timer {
        // Wake once a minute, on the minute.
        interval: 60000 - (Date.now() % 60000) + 50
        running: true
        repeat: true
        onTriggered: { root.time = Qt.formatTime(new Date(), root.timeFormat); interval = 60000 - (Date.now() % 60000) + 50 }
    }

    Row {
        id: left
        visible: !root.idle
        anchors { left: parent.left; leftMargin: root.padX; verticalCenter: parent.verticalCenter }
        spacing: Math.round(8 * Theme.s)
        RoundedImage {
            visible: Media.hasPlayer
            width: Math.round(20 * Theme.s); height: width
            radius: 5 * Theme.s
            source: Media.artUrl
            fallbackIcon: Media.playerIcon
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            visible: root.showLyric
            width: Math.min(implicitWidth, 240 * Theme.s)
            text: Media.lyricLine
            elide: Text.ElideRight
            color: Theme.text
            font.pixelSize: Theme.fontSmall + 1
            font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Row {
        id: right
        visible: !root.idle
        anchors { right: parent.right; rightMargin: root.padX; verticalCenter: parent.verticalCenter }
        spacing: Math.round(9 * Theme.s)

        // Critical system state: battery low, memory nearly full, CPU pinned. Red, with a slow pulse.
        Row {
            visible: Stats.anyCritical
            spacing: 6 * Theme.s
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                width: 7 * Theme.s; height: width; radius: width / 2
                color: Theme.danger
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity {
                    running: Stats.anyCritical && Theme.motion
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.25; duration: 800 }
                    NumberAnimation { to: 1; duration: 800 }
                    onRunningChanged: if (!running) parent.opacity = 1
                }
            }
            Repeater {
                model: [
                    { on: Stats.batteryCritical, text: "BAT " + Stats.battery + "%" },
                    { on: Stats.memCritical, text: "RAM " + Stats.memPercent + "%" },
                    { on: Stats.cpuCritical, text: "CPU " + Stats.cpu + "%" }
                ]
                Text {
                    visible: modelData.on
                    text: modelData.text
                    color: Theme.danger
                    font.pixelSize: Theme.fontSmall + 1
                    font.weight: Font.Bold
                    font.family: Theme.mono; font.features: { "tnum": 1 }
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
        // Agents: amber when one needs you, accent dot while working.
        Row {
            visible: Agents.waiting > 0 || Agents.working > 0
            spacing: 4 * Theme.s
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                width: 7 * Theme.s; height: width; radius: width / 2
                color: Agents.waiting > 0 ? Theme.warning : Theme.accent
                anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity {
                    running: Agents.working > 0 && Agents.waiting === 0 && Theme.motion
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 700 }
                    NumberAnimation { to: 1; duration: 700 }
                    onRunningChanged: if (!running) parent.opacity = 1
                }
            }
            Text {
                text: Agents.waiting > 0 ? Agents.waiting : Agents.working
                color: Agents.waiting > 0 ? Theme.warning : Theme.dim
                font.pixelSize: Theme.fontSmall
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        Row {
            visible: Notch.timerActive
            spacing: 4 * Theme.s
            anchors.verticalCenter: parent.verticalCenter
            IconGlyph { name: "chronometer"; size: 12 * Theme.s; color: Notch.timerRunning ? Theme.accent : Theme.faint; anchors.verticalCenter: parent.verticalCenter }
            Text { text: Notch.timerText(Notch.timerNow); color: Theme.text; font.pixelSize: Theme.fontSmall + 1; font.family: Theme.mono; font.features: { "tnum": 1 }; anchors.verticalCenter: parent.verticalCenter }
        }
        Visualizer {
            visible: Config.showVisualizer && Media.playing
            running: visible && !Notch.expanded
            anchors.verticalCenter: parent.verticalCenter
        }
        Row {
            visible: Config.pillContent === "stats"
            spacing: 8 * Theme.s
            anchors.verticalCenter: parent.verticalCenter
            Text { text: "CPU " + Stats.cpu + "%"; color: Theme.dim; font.pixelSize: Theme.fontSmall; font.family: Theme.mono; font.features: { "tnum": 1 } }
            Text { text: "RAM " + Stats.memPercent + "%"; color: Theme.dim; font.pixelSize: Theme.fontSmall; font.family: Theme.mono; font.features: { "tnum": 1 } }
            Text { visible: Stats.battery >= 0; text: (Stats.charging ? "⚡" : "") + Stats.battery + "%"; color: Stats.battery <= 15 && !Stats.charging ? Theme.danger : Theme.dim; font.pixelSize: Theme.fontSmall; font.family: Theme.mono; font.features: { "tnum": 1 } }
        }
        Text {
            visible: Config.pillContent === "clock" || Config.pillContent === "stats"
            text: root.time
            color: Theme.text
            font.pixelSize: Theme.fontSmall + 2
            font.weight: Font.DemiBold
            font.family: Theme.mono; font.features: { "tnum": 1 }
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
