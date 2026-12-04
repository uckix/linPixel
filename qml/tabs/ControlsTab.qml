import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Linpixel
import "../components"
import ".."

// Quick settings: everything you would otherwise open the system tray for.
Item {
    id: root
    property string detail: ""          // "" | wifi | bt | audio
    readonly property bool visibleNow: Notch.expanded && Notch.tab === "controls"
    Binding { target: Controls; property: "active"; value: root.visibleNow }
    onVisibleNowChanged: if (!visibleNow) detail = ""

    function wifiIcon(sig) {
        return sig >= 75 ? "network-wireless-signal-excellent" : sig >= 50 ? "network-wireless-signal-good" : sig >= 25 ? "network-wireless-signal-ok" : "network-wireless-signal-weak"
    }

    RowLayout {
        anchors.fill: parent
        spacing: Theme.gap * 1.25

        // ------------------------------------------------ left: toggles or a detail list
        Item {
            Layout.preferredWidth: 272 * Theme.s
            Layout.maximumWidth: 272 * Theme.s
            Layout.fillHeight: true

            ColumnLayout {
                anchors.fill: parent
                visible: root.detail === ""
                spacing: 0
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 8 * Theme.s
                    columnSpacing: 8 * Theme.s

                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        icon: !Controls.wifiEnabled ? "network-wireless-disconnected" : Controls.wifiSsid ? root.wifiIcon(Controls.wifiSignal) : "network-wireless"
                        title: "Wi-Fi"
                        subtitle: !Controls.wifiAvailable ? (Controls.wiredName ? "Wired" : "No adapter") : !Controls.wifiEnabled ? "Off" : Controls.wifiSsid || "Not connected"
                        on: Controls.wifiEnabled && Controls.wifiAvailable
                        available: Controls.wifiAvailable
                        hasDetail: true
                        onToggled: Controls.setWifiEnabled(!Controls.wifiEnabled)
                        onDetail: { root.detail = "wifi"; Controls.scanWifi() }
                    }
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        icon: Controls.btPowered ? "network-bluetooth-symbolic" : "network-bluetooth-inactive-symbolic"
                        title: "Bluetooth"
                        readonly property var connected: Controls.btDevices.filter(d => d.connected)
                        subtitle: !Controls.btAvailable ? "No adapter" : !Controls.btPowered ? "Off" : connected.length ? connected.map(d => d.name).join(", ") : "On"
                        on: Controls.btPowered
                        available: Controls.btAvailable
                        hasDetail: true
                        onToggled: Controls.setBtPowered(!Controls.btPowered)
                        onDetail: root.detail = "bt"
                    }
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        icon: "notifications-disabled"
                        title: "Do not disturb"
                        subtitle: Controls.doNotDisturb ? "Popups are silenced" : "Off"
                        on: Controls.doNotDisturb
                        onToggled: Controls.setDoNotDisturb(!Controls.doNotDisturb)
                    }
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        icon: "redshift-status-on"
                        title: "Night light"
                        subtitle: !Controls.nightLightAvailable ? "Unavailable" : Controls.nightLightOn ? "On" : "Off"
                        on: Controls.nightLightOn
                        available: Controls.nightLightAvailable
                        onToggled: Controls.toggleNightLight()
                    }
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        icon: Controls.keepAwake ? "system-suspend-inhibited" : "system-suspend-uninhibited"
                        title: "Keep awake"
                        subtitle: Controls.keepAwake ? "No sleep or screen lock" : "Off"
                        on: Controls.keepAwake
                        onToggled: Controls.setKeepAwake(!Controls.keepAwake)
                    }
                    Tile {
                        Layout.fillWidth: true; Layout.preferredWidth: 1
                        icon: Volume.micMuted ? "microphone-sensitivity-muted" : "microphone-sensitivity-high"
                        title: "Microphone"
                        subtitle: !Volume.micAvailable ? "None" : Volume.micMuted ? "Muted" : "On"
                        on: Volume.micAvailable && !Volume.micMuted
                        available: Volume.micAvailable
                        onToggled: Volume.toggleMic()
                    }
                }

                Item { Layout.fillHeight: true }

                // Session
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 9 * Theme.s
                    Repeater {
                        model: [["lock", "Lock", "system-lock-screen"], ["sleep", "Sleep", "system-suspend"], ["logout", "Log out", "system-log-out"],
                                ["restart", "Restart", "system-reboot"], ["shutdown", "Shut down", "system-shutdown"]]
                        IconButton {
                            icon: modelData[2]; tip: modelData[1]
                            size: 36 * Theme.s; iconSize: 16 * Theme.s
                            color: modelData[0] === "shutdown" ? Theme.danger : Theme.text
                            // Frosted disc, like the cards, so the buttons read as glass too.
                            Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.card; border.color: Theme.stroke; z: -1; Frost {} }
                            onClicked: { Notch.close(); Controls.sessionAction(modelData[0]) }
                        }
                    }
                }
            }

            // ---- detail lists
            ColumnLayout {
                anchors.fill: parent
                visible: root.detail !== ""
                spacing: 6 * Theme.s
                RowLayout {
                    Layout.fillWidth: true
                    IconButton { icon: "go-previous"; tip: "Back"; onClicked: root.detail = "" }
                    Text { text: root.detail === "wifi" ? "Wi-Fi" : root.detail === "bt" ? "Bluetooth" : "Sound output"; color: Theme.text; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold }
                    Item { Layout.fillWidth: true }
                    IconButton { visible: root.detail === "wifi"; icon: "view-refresh"; tip: "Scan"; enabled: !Controls.scanning; onClicked: Controls.scanWifi() }
                    IconButton {
                        icon: "configure"; tip: "Open in System Settings"
                        onClicked: { Controls.openSettings(root.detail === "wifi" ? "kcm_networkmanagement" : root.detail === "bt" ? "kcm_bluetooth" : "kcm_pulseaudio"); Notch.close() }
                    }
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4 * Theme.s
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    model: root.detail === "wifi" ? Controls.networks : root.detail === "bt" ? Controls.btDevices : root.detail === "audio" ? Volume.outputs : []
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isOn: root.detail === "wifi" ? modelData.active : root.detail === "bt" ? modelData.connected : modelData["default"]
                        width: ListView.view.width - 6 * Theme.s
                        height: 40 * Theme.s
                        radius: 10 * Theme.s
                        color: isOn ? Theme.alpha(Theme.accent, 0.18) : rowMouse.containsMouse ? Theme.cardHover : Theme.card
                        IconGlyph {
                            id: rowIcon
                            anchors { left: parent.left; leftMargin: 10 * Theme.s; verticalCenter: parent.verticalCenter }
                            size: 16 * Theme.s
                            color: parent.isOn ? Theme.accent : Theme.text
                            name: root.detail === "wifi" ? root.wifiIcon(modelData.signal) : root.detail === "bt" ? "network-bluetooth-symbolic" : (modelData.label.toLowerCase().indexOf("head") >= 0 ? "audio-headphones" : "audio-speakers")
                        }
                        Text {
                            anchors { left: rowIcon.right; leftMargin: 10 * Theme.s; right: stateText.left; rightMargin: 8 * Theme.s; verticalCenter: parent.verticalCenter }
                            text: root.detail === "wifi" ? modelData.ssid : root.detail === "bt" ? modelData.name : modelData.label
                            elide: Text.ElideRight
                            color: Theme.text
                            font.pixelSize: Theme.fontBody
                            font.weight: parent.isOn ? Font.DemiBold : Font.Normal
                        }
                        Text {
                            id: stateText
                            anchors { right: parent.right; rightMargin: 12 * Theme.s; verticalCenter: parent.verticalCenter }
                            text: parent.isOn ? (root.detail === "audio" ? "In use" : rowMouse.containsMouse ? "Disconnect" : "Connected")
                                : (root.detail === "wifi" && modelData.secure ? "🔒 " : "") + (rowMouse.containsMouse ? (root.detail === "audio" ? "Use" : "Connect") : "")
                            color: parent.isOn ? Theme.accent : Theme.dim
                            font.pixelSize: Theme.fontSmall
                        }
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.detail === "wifi") { if (parent.isOn) Controls.disconnectWifi(); else Controls.connectWifi(modelData.ssid) }
                                else if (root.detail === "bt") Controls.toggleBtDevice(modelData.mac, modelData.connected)
                                else Volume.setOutput(modelData.name)
                            }
                        }
                    }
                }
                Text {
                    visible: (root.detail === "wifi" && Controls.networks.length === 0) || (root.detail === "bt" && Controls.btDevices.length === 0)
                    text: root.detail === "wifi" ? (Controls.scanning ? "Scanning…" : "No networks found") : "No paired devices. Pair new ones in System Settings."
                    color: Theme.dim; font.pixelSize: Theme.fontBody
                }
            }
        }

        // ------------------------------------------------ right: sliders, power, session
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10 * Theme.s

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10 * Theme.s

                BigSlider {
                    visible: Controls.brightnessAvailable
                    Layout.preferredWidth: 52 * Theme.s
                    Layout.fillHeight: true
                    icon: Controls.brightness < 40 ? "brightness-low" : "brightness-high"
                    value: Controls.brightness / 100
                    onMoved: (v) => Controls.setBrightness(Math.max(1, Math.round(v * 100)))
                }
                BigSlider {
                    Layout.preferredWidth: 52 * Theme.s
                    Layout.fillHeight: true
                    icon: Volume.icon
                    value: Volume.level / 100
                    dimmed: Volume.muted
                    label: Volume.muted ? "Muted" : Math.round(shown * 100) + "%"
                    onMoved: (v) => Volume.setLevel(Math.round(v * 100))
                    onTapped: Volume.toggleMute()
                }

                // Battery, power mode, sound output
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 22 * Theme.s
                    color: Theme.card
                    Frost {}
                    ColumnLayout {
                        anchors { fill: parent; margins: 12 * Theme.s }
                        spacing: 4 * Theme.s
                        RowLayout {
                            Layout.fillWidth: true
                            visible: Stats.battery >= 0
                            IconGlyph { name: Stats.charging ? "battery-full-charging" : "battery-good"; size: 16 * Theme.s; color: Stats.battery <= 15 && !Stats.charging ? Theme.danger : Theme.text }
                            Text { text: Stats.battery + "%"; color: Theme.text; font.pixelSize: Theme.fontTitle; font.weight: Font.Bold; font.family: Theme.mono; font.features: { "tnum": 1 } }
                            Item { Layout.fillWidth: true }
                            Text { text: Stats.charging ? "Charging" : Controls.batteryTime; color: Theme.dim; font.pixelSize: Theme.fontSmall }
                        }
                        Item { Layout.preferredHeight: 2 * Theme.s }
                        Repeater {
                            model: [["power-saver", "Power saver", "battery-profile-powersave"], ["balanced", "Balanced", "speedometer"], ["performance", "Performance", "battery-profile-performance"]]
                                .filter(p => Controls.powerProfile !== "" && (Controls.powerProfiles.length === 0 || Controls.powerProfiles.indexOf(p[0]) >= 0))
                            Rectangle {
                                readonly property bool sel: Controls.powerProfile === modelData[0]
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30 * Theme.s
                                radius: height / 2
                                color: sel ? (Theme.light ? Theme.accent : "#ffffff") : segMouse.containsMouse ? Theme.cardHover : "transparent"
                                Behavior on color { ColorAnimation { duration: Theme.dur(140) } }
                                Row {
                                    anchors { left: parent.left; leftMargin: 10 * Theme.s; verticalCenter: parent.verticalCenter }
                                    spacing: 8 * Theme.s
                                    IconGlyph { name: modelData[2]; size: 14 * Theme.s; color: parent.parent.sel ? (Theme.light ? Theme.onAccent : "#1c1c1e") : Theme.dim; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: modelData[1]; color: parent.parent.sel ? (Theme.light ? Theme.onAccent : "#1c1c1e") : Theme.text; font.pixelSize: Theme.fontSmall + 1; font.weight: parent.parent.sel ? Font.DemiBold : Font.Normal; anchors.verticalCenter: parent.verticalCenter }
                                }
                                MouseArea { id: segMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Controls.setPowerProfile(modelData[0]) }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30 * Theme.s
                            radius: height / 2
                            color: outMouse.containsMouse ? Theme.cardHover : Theme.alpha(Theme.text, 0.06)
                            IconGlyph { id: outIcon; name: Volume.device.toLowerCase().indexOf("head") >= 0 ? "audio-headphones" : "audio-speakers"; size: 13 * Theme.s; color: Theme.dim; anchors { left: parent.left; leftMargin: 10 * Theme.s; verticalCenter: parent.verticalCenter } }
                            Text { anchors { left: outIcon.right; leftMargin: 8 * Theme.s; right: outChev.left; rightMargin: 4 * Theme.s; verticalCenter: parent.verticalCenter }
                                   text: Volume.device || "Sound output"; elide: Text.ElideRight; color: Theme.text; font.pixelSize: Theme.fontSmall }
                            IconGlyph { id: outChev; name: "go-next"; size: 11 * Theme.s; color: Theme.dim; anchors { right: parent.right; rightMargin: 10 * Theme.s; verticalCenter: parent.verticalCenter } }
                            MouseArea { id: outMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.detail = "audio" }
                        }
                    }
                }
            }
        }
    }
}
