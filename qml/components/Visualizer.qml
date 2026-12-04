import QtQuick
import ".."

// Pixel-style bars. Steps at ~7 fps with no tweening, so a playing track costs a handful
// of small repaints per second and a paused one costs nothing.
Row {
    id: root
    property bool running: false
    property color color: Theme.accent
    property int bars: 4
    property real barWidth: 3 * Theme.s
    property var levels: [0.3, 0.5, 0.4, 0.6, 0.35, 0.45]
    spacing: 2 * Theme.s
    height: 14 * Theme.s
    Repeater {
        model: root.bars
        Rectangle {
            width: root.barWidth
            height: Math.max(root.barWidth, root.height * (root.running ? (root.levels[index] || 0.3) : 0.2))
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: root.color
        }
    }
    Timer {
        interval: 140
        repeat: true
        running: root.running && root.visible
        onTriggered: {
            var l = []
            for (var i = 0; i < root.bars; ++i) l.push(0.25 + Math.random() * 0.75)
            root.levels = l
        }
    }
}
