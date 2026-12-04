import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Linpixel
import "../components"
import ".."

Card {
    ColumnLayout {
        anchors.fill: parent
        spacing: 6 * Theme.s
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            // Progress ring
            Shape {
                id: ring
                readonly property real size: Math.min(parent.width, parent.height)
                readonly property real frac: Notch.timerActive && Notch.timerTotal > 0 ? Notch.timerNow / Notch.timerTotal : 0
                width: size; height: size
                anchors.centerIn: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Theme.alpha(Theme.text, 0.1); strokeWidth: 5 * Theme.s; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: ring.size / 2; centerY: ring.size / 2; radiusX: ring.size / 2 - 4 * Theme.s; radiusY: radiusX; startAngle: -90; sweepAngle: 360 }
                }
                ShapePath {
                    strokeColor: Theme.accent; strokeWidth: 5 * Theme.s; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: ring.size / 2; centerY: ring.size / 2; radiusX: ring.size / 2 - 4 * Theme.s; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * ring.frac }
                }
            }
            Text {
                anchors.centerIn: parent
                text: Notch.timerActive ? Notch.timerText(Notch.timerNow) : Config.timerMinutes + ":00"
                color: Theme.text
                font.pixelSize: Theme.fontTitle + 3
                font.weight: Font.DemiBold
                font.family: Theme.mono; font.features: { "tnum": 1 }
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 4 * Theme.s
            visible: !Notch.timerActive
            Repeater {
                model: [5, 15, 25, 50]
                Chip { text: modelData + "m"; checked: Config.timerMinutes === modelData; onClicked: Notch.startTimer(modelData) }
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: Notch.timerActive
            spacing: 6 * Theme.s
            IconButton { icon: Notch.timerRunning ? "media-playback-pause" : "media-playback-start"; filled: true; tip: Notch.timerRunning ? "Pause" : "Resume"; onClicked: Notch.timerRunning ? Notch.pauseTimer() : Notch.resumeTimer() }
            Chip { text: "+1m"; onClicked: Notch.addMinute() }
            IconButton { icon: "media-playback-stop"; tip: "Stop"; onClicked: Notch.stopTimer() }
        }
    }
}
