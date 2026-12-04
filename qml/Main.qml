import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import Linpixel
import "components"

// The notch window: a transparent layer-shell surface at the top of the screen. Only the
// island's rounded shape takes input (Shell.setInput); everything else is click-through.
Window {
    id: win
    // Room around the island for its shadow (only the island takes input).
    width: Theme.panelWidth + 160
    height: Theme.panelHeight + 90
    visible: false
    color: "transparent"
    title: "linPixel"

    // ---------------------------------------------------------------- state
    property bool keyboardOpened: false
    property bool hoveredSinceOpen: false
    property bool fileDrag: false
    readonly property bool expanded: Notch.expanded
    readonly property bool hidden: Config.fullscreenMode === "hide" && Shell.fullscreenActive && !expanded && !fileDrag
    // Over a fullscreen app (a game, a video, F11 in the browser) the collapsed notch turns into
    // frosted glass: still there, but much quieter. The open panel keeps the normal theme.
    readonly property bool glassMode: Config.fullscreenMode === "glass" && Shell.fullscreenActive && !expanded
    readonly property color surfaceColor: glassMode ? Qt.rgba(0.08, 0.08, 0.1, 0.32) : expanded ? Theme.surface : Theme.pillSurface
    readonly property bool blurOn: (Theme.blur || glassMode) && !hidden
    onBlurOnChanged: updateBlur()
    readonly property bool editing: !!activeFocusItem && activeFocusItem.cursorPosition !== undefined
    readonly property bool keepOpen: Config.pinned || Notch.holds > 0 || fileDrag || (win.active && editing)
    readonly property var peek: Notch.peek
    readonly property bool island: Config.shape === "island"

    function open(tab, keyboard) {
        if (tab && Notch.tabs.indexOf(tab) >= 0) Notch.tab = tab
        else if (!Config.reopenLastTab) Notch.tab = Notch.tabs[0]
        if (Notch.tabs.indexOf(Notch.tab) < 0) Notch.tab = Notch.tabs[0]
        Notch.peek = null
        Notch.expanded = true
        hoveredSinceOpen = hover.hovered
        keyboardOpened = keyboard
        if (keyboard) {
            Shell.grabKeyboard(true)
            releaseGrab.restart()
        }
    }
    property double closedAt: 0
    function close() {
        if (!Notch.expanded) return
        closedAt = Date.now()
        Notch.expanded = false
        keyboardOpened = false
        Shell.grabKeyboard(false)
        Config.lastTab = Notch.tab
        if (win.activeFocusItem) win.activeFocusItem.focus = false
    }
    function toggle(tab) {
        if (Notch.expanded && (!tab || tab === Notch.tab)) close()
        else open(tab, true)
    }

    // Exclusive keyboard only for a moment: enough to take focus, then back to on-demand so a
    // click on another window takes it away again.
    Timer { id: releaseGrab; interval: 250; onTriggered: Shell.grabKeyboard(false) }

    Connections {
        target: Notch
        function onOpenRequested(tab, keyboard) { win.open(tab, keyboard) }
        function onCloseRequested() { win.close() }
        function onSettingsRequested(page) { win.close(); settingsLoader.page = page; settingsLoader.active = true; if (settingsLoader.item) settingsLoader.item.showPage(page) }
        function onLyricsRequested() { win.close(); lyricsLoader.active = true }
    }
    Connections {
        target: Shell
        function onToggleRequested(tab) { win.toggle(tab) }
        function onSettingsRequested() { Notch.settings("") }
        function onLyricsRequested() { lyricsLoader.active = !lyricsLoader.active }
    }
    onActiveChanged: if (!active && keyboardOpened && !hover.hovered && !keepOpen) close()
    onKeepOpenChanged: if (!keepOpen && expanded && !hover.hovered) closeTimer.restart()

    Binding { target: Stats; property: "fast"; value: win.expanded }
    Binding { target: Shell; property: "keyboardEnabled"; value: win.expanded }
    Binding { target: Media; property: "tracking"; value: win.expanded || (Config.showLyricsInPill && Media.playing && !win.hidden) || lyricsLoader.active }

    // ---------------------------------------------------------------- peeks
    Connections {
        target: Notifications
        function onArrived(n) {
            if (!Config.peekNotifications || Controls.doNotDisturb || Notifications.inhibited) return
            var lvl = n.level
            Notch.showPeek({ icon: n.icon || "preferences-desktop-notification-bell", title: n.title, subtitle: n.body || n.app,
                             color: lvl === "error" ? Theme.danger : lvl === "warning" ? Theme.warning : lvl === "success" ? Theme.success : "",
                             tab: "notifications", seconds: n.ttl > 0 ? n.ttl : 0, notifId: n.id, defaultAction: n.defaultAction || "" })
        }
    }
    Connections {
        target: Notifications
        // Plasma's on-screen displays, shown in the notch instead (their own window is hidden by
        // the KWin script while "quietSystem" is on).
        function onOsdRequested(member, args) {
            if (!Config.quietSystem) return
            var a0 = args.length > 0 ? args[0] : 0
            var profiles = { "power-saver": "Power saver", "balanced": "Balanced", "performance": "Performance" }
            var p = null
            switch (member) {
            case "volumeChanged": p = { kind: "volume", seconds: 2 }; break
            case "brightnessChanged":
            case "screenBrightnessChanged": p = { kind: "level", icon: a0 < 40 ? "brightness-low" : "brightness-high", value: a0 / 100, adjust: "brightness", seconds: 2 }; break
            case "keyboardBrightnessChanged": p = { kind: "level", icon: "input-keyboard-brightness", value: a0 / 100, seconds: 2 }; break
            case "microphoneVolumeChanged": p = { kind: "level", icon: a0 > 0 ? "microphone-sensitivity-high" : "microphone-sensitivity-muted", value: a0 / 100, label: a0 > 0 ? a0 + "%" : "Muted", seconds: 2 }; break
            case "mediaPlayerVolumeChanged": p = { kind: "level", icon: args[2] || "media-playback-start", appIcon: !!args[2], value: a0 / 100, label: a0 + "%", seconds: 2 }; break
            case "kbdLayoutChanged": p = { icon: "input-keyboard", title: a0, subtitle: "Keyboard layout", seconds: 2 }; break
            case "powerProfileChanged": p = { icon: a0 === "performance" ? "battery-profile-performance" : a0 === "power-saver" ? "battery-profile-powersave" : "speedometer", title: profiles[a0] || a0, subtitle: "Power mode", seconds: 2 }; break
            case "showText": p = { icon: a0 || "dialog-information", title: args[1] || "", seconds: 2 }; break
            case "virtualDesktopChanged": p = { icon: "virtual-desktops", title: a0, subtitle: "Desktop", seconds: 2 }; break
            case "wifiEnabledChanged": p = { icon: a0 ? "network-wireless" : "network-wireless-disconnected", title: a0 ? "Wi-Fi on" : "Wi-Fi off", seconds: 2 }; break
            case "bluetoothEnabledChanged": p = { icon: a0 ? "network-bluetooth-symbolic" : "network-bluetooth-inactive-symbolic", title: a0 ? "Bluetooth on" : "Bluetooth off", seconds: 2 }; break
            case "wwanEnabledChanged": p = { icon: "network-mobile", title: a0 ? "Mobile data on" : "Mobile data off", seconds: 2 }; break
            case "touchpadEnabledChanged": p = { icon: "input-touchpad", title: a0 ? "Touchpad on" : "Touchpad off", seconds: 2 }; break
            case "virtualKeyboardEnabledChanged": p = { icon: "input-keyboard", title: a0 ? "Virtual keyboard on" : "Virtual keyboard off", seconds: 2 }; break
            case "powerManagementInhibitedChanged": p = { icon: a0 ? "system-suspend-inhibited" : "system-suspend-uninhibited", title: a0 ? "Sleep and screen lock blocked" : "Sleep allowed again", seconds: 2 }; break
            }
            if (p) Notch.showPeek(p)
        }
    }
    Connections {
        target: Volume
        function onChangedExternally() { if (Config.peekVolume) Notch.showPeek({ kind: "volume", seconds: 2 }) }
    }
    Connections {
        target: Media
        function onTrackStarted(title, artist) { if (Config.peekTrack) Notch.showPeek({ kind: "track", title: title, subtitle: artist, tab: "media", seconds: 3 }) }
    }
    Connections {
        target: Stats
        function onCriticalStarted(kind) {
            if (kind === "battery")
                Notch.showPeek({ icon: "battery-caution", title: "Battery low · " + Stats.battery + "%", subtitle: "Plug in soon", color: Theme.danger, tab: "controls", seconds: 6 })
            else if (kind === "memory")
                Notch.showPeek({ icon: "dialog-warning", title: "Memory almost full · " + Stats.memPercent + "%", subtitle: Stats.memText + " in use", color: Theme.danger, seconds: 5 })
        }
    }
    Connections {
        target: AdMute
        function onAdStarted() { if (Config.peekTrack) Notch.showPeek({ icon: "audio-volume-muted", title: "Ad muted", subtitle: "Spotify comes back after the ad", tab: "media", seconds: 3 }) }
    }
    Connections {
        target: Agents
        function onAttention(title, kind, message) {
            if (Config.agentSounds) Shell.playSound(kind === "waiting" ? "message-attention" : "completion-success")
            if (Config.peekAgents)
                Notch.showPeek({ icon: kind === "waiting" ? "dialog-warning" : "dialog-ok", title: title, subtitle: message,
                                 color: kind === "waiting" ? Theme.warning : Theme.success, tab: "agents", seconds: kind === "waiting" ? 8 : 4 })
        }
    }
    Connections {
        target: Notch
        function onTimerFinished() {
            Shell.playSound("alarm-clock-elapsed")
            Notch.showPeek({ icon: "chronometer", title: "Time's up", subtitle: Notch.timerTotal >= 60 ? Math.round(Notch.timerTotal / 60) + " minute timer" : "Timer", color: Theme.accent, seconds: 8 })
        }
    }
    Connections {
        target: Shelf
        function onSent(device, count) { Notch.showPeek({ icon: "kdeconnect", title: "Sent to " + device, subtitle: count + (count === 1 ? " file" : " files") }) }
    }

    // ---------------------------------------------------------------- hover
    Timer { id: openTimer; interval: Config.hoverDelay; onTriggered: if (hover.hovered && !win.hidden && Config.openOn === "hover") win.open("", false) }
    Timer { id: closeTimer; interval: Config.leaveDelay; onTriggered: if (!hover.hovered && !win.keepOpen && !(win.keyboardOpened && !win.hoveredSinceOpen)) win.close() }

    // ---------------------------------------------------------------- the island
    readonly property real ear: island ? 0 : Math.round(10 * Theme.s)
    readonly property real pillW: Math.max(Math.round(150 * Theme.s), pill.implicitWidth)
    readonly property real peekW: peek ? Math.round((peek.kind === "volume" || peek.kind === "level" ? 320 : 380) * Theme.s) : 0
    readonly property real peekH: peek ? Math.round((peek.kind === "volume" || peek.kind === "level" ? 46 : 56) * Theme.s) : 0

    // Soft shadow that lifts the glass off the background (outside the island only).
    ShaderEffect {
        anchors.fill: parent
        visible: win.island && win.blurOn && !win.hidden && !win.glassMode
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector4d box: Qt.vector4d(islandItem.x, islandItem.y, islandItem.width, islandItem.height)
        property real radius: islandItem.radius
        // The demo's shadow (16px down, 60px soft, 28%) for the open panel; the pill and peeks
        // are small, so theirs is tighter and lighter or it reads as a smudge.
        property real offsetY: Math.min(16 * Theme.s, islandItem.height * 0.12)
        property real spread: Math.min(60 * Theme.s, islandItem.height * 0.45)
        property real strength: Math.min(0.28, 0.08 + islandItem.height / Theme.panelHeight * 0.2)
        opacity: islandItem.opacity
        fragmentShader: "qrc:/qml/shaders/glassshadow.frag.qsb"
    }

    Item {
        id: islandItem
        readonly property real targetW: win.expanded ? Theme.panelWidth : win.peek ? win.peekW : win.pillW
        readonly property real targetH: win.expanded ? Theme.panelHeight : win.peek ? win.peekH : Theme.pillHeight
        width: targetW
        height: targetH
        x: Math.round((win.width - width) / 2)
        y: win.island ? Math.round(6 * Theme.s) : 0
        opacity: win.hidden ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.dur(160) } }

        // Smooth eases, no overshoot: glass bends what's behind it, so a bounce reads as wobble.
        Behavior on width { enabled: Theme.motion; NumberAnimation { id: wAnim; duration: win.expanded ? 380 : 260; easing.type: win.expanded ? Easing.OutQuint : Easing.OutQuart } }
        Behavior on height { enabled: Theme.motion; NumberAnimation { id: hAnim; duration: win.expanded ? 380 : 260; easing.type: win.expanded ? Easing.OutQuint : Easing.OutQuart } }
        readonly property bool animating: wAnim.running || hAnim.running
        readonly property real radius: Math.min(height / 2, Theme.radiusPanel)

        // The input region changes only when the target changes or an animation ends, never per frame.
        onTargetWChanged: Qt.callLater(win.updateInput)
        onTargetHChanged: Qt.callLater(win.updateInput)
        onAnimatingChanged: if (!animating) win.updateInput()
        onWidthChanged: if (win.blurOn) win.updateBlur()
        onHeightChanged: if (win.blurOn) win.updateBlur()

        Rectangle {
            id: bg
            anchors.fill: parent
            color: win.surfaceColor
            Behavior on color { ColorAnimation { duration: Theme.dur(250) } }
            topLeftRadius: win.island ? islandItem.radius : 0
            topRightRadius: win.island ? islandItem.radius : 0
            bottomLeftRadius: islandItem.radius
            bottomRightRadius: islandItem.radius
            // No outline over a fullscreen/maximized app (glass mode): it reads as a black ring there.
            // Glass gets its edge light from the KWin glass effect instead.
            border.width: (Theme.light || win.island) && !win.glassMode && !win.blurOn ? 1 : 0
            border.color: Theme.stroke
            // album-color wash while open on media
            Rectangle {
                anchors.fill: parent
                topLeftRadius: parent.topLeftRadius; topRightRadius: parent.topRightRadius
                bottomLeftRadius: parent.bottomLeftRadius; bottomRightRadius: parent.bottomRightRadius
                visible: opacity > 0
                opacity: win.expanded && Config.albumTint && Media.hasPlayer && Media.artUrl !== "" ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.dur(300) } }
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.alpha(Media.artColor, Theme.light ? 0.10 : 0.16) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }
        // Concave "ears" that join the notch to the top edge of the screen.
        Shape {
            visible: win.ear > 0
            x: -win.ear; y: 0; width: win.ear; height: win.ear
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: win.surfaceColor; strokeWidth: -1
                startX: 0; startY: 0
                PathLine { x: win.ear; y: 0 }
                PathLine { x: win.ear; y: win.ear }
                PathQuad { x: 0; y: 0; controlX: win.ear; controlY: 0 }
            }
        }
        Shape {
            visible: win.ear > 0
            x: islandItem.width; y: 0; width: win.ear; height: win.ear
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: win.surfaceColor; strokeWidth: -1
                startX: win.ear; startY: 0
                PathLine { x: 0; y: 0 }
                PathLine { x: 0; y: win.ear }
                PathQuad { x: win.ear; y: 0; controlX: 0; controlY: 0 }
            }
        }

        HoverHandler {
            id: hover
            // Moving over the pill reopens it even when no new "enter" happened (e.g. right after a close).
            onPointChanged: {
                if (hovered && !win.expanded && !win.hidden && Config.openOn === "hover" && !openTimer.running && Date.now() - win.closedAt > 450)
                    openTimer.restart()
            }
            onHoveredChanged: {
                if (hovered) {
                    closeTimer.stop()
                    win.hoveredSinceOpen = win.expanded
                    if (!win.expanded && !win.hidden) openTimer.restart()
                } else {
                    openTimer.stop()
                    if (win.expanded) closeTimer.restart()
                }
            }
        }
        // Click on the pill or a peek opens the panel (and is the only way in "click" mode).
        TapHandler {
            enabled: !win.expanded
            onTapped: {
                // A notification with a default action (e.g. open the chat) runs it, like a click on a popup.
                if (win.peek && win.peek.notifId && win.peek.defaultAction) {
                    Notifications.invoke(win.peek.notifId, win.peek.defaultAction)
                    Notch.peek = null
                    return
                }
                win.open(win.peek && win.peek.tab ? win.peek.tab : "", Config.openOn === "click")
            }
        }
        WheelHandler {
            enabled: !win.expanded && Volume.available
            onWheel: (e) => { Volume.setLevel(Volume.level + (e.angleDelta.y > 0 ? 5 : -5)); Notch.showPeek({ kind: "volume", seconds: 2 }) }
        }
        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            onEntered: (drag) => { win.fileDrag = true; if (!win.expanded) win.open("files", false) }
            onExited: win.fileDrag = false
            onDropped: (drop) => { win.fileDrag = false; if (drop.hasUrls) { Shelf.addUrls(drop.urls); Notch.tab = "files" } drop.acceptProposedAction() }
        }

        Item {
            id: content
            anchors.fill: parent
            clip: true

            Pill {
                id: pill
                anchors.fill: parent
                scale: 1
                opacity: !win.expanded && !win.peek && islandItem.height < Theme.pillHeight * 1.35 ? (win.glassMode ? 0.85 : 1) : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.dur(120) } }
            }
            Peek {
                anchors.fill: parent
                info: win.peek
                opacity: !win.expanded && win.peek && islandItem.height > win.peekH * 0.75 ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.dur(160) } }
            }
            Panel {
                id: panel
                width: Theme.panelWidth
                height: Theme.panelHeight
                onOpacityChanged: win.updateFrost()
                opacity: win.expanded && islandItem.height > Theme.panelHeight * 0.55 ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.dur(win.expanded ? 160 : 70); easing.type: Easing.OutQuad } }
                onCloseRequested: win.close()
            }
        }
    }

    function updateInput() {
        if (hidden) {
            Shell.setInput(0, 0, 0, 0, 0, false)
            Shell.setLayerBlur(glassLayer, [], 0, false)
            Shell.setLayerBlur(frostLayer, [], 0, false)
            return
        }
        // Growing: take the target size at once, so the pointer never "leaves" an island that is
        // still animating under it. Shrinking: keep the larger region until the animation ends.
        var w = Math.max(islandItem.targetW, islandItem.animating ? islandItem.width : 0)
        var h = Math.max(islandItem.targetH, islandItem.animating ? islandItem.height : 0)
        Shell.setInput(Math.round((win.width - w) / 2), islandItem.y, w, h, Math.min(h / 2, Theme.radiusPanel), !win.island)
        updateBlur()
    }
    // Two kinds of glass, each on its own click-through layer under this window: clear liquid
    // glass under the whole island (a "dock" layer: refraction, almost no blur) and frosted
    // glass under the cards (a "tooltip" layer: blurred, sampling the clear glass below it).
    function updateBlur() {
        Shell.setLayerBlur(glassLayer, win.blurOn ? [Qt.rect(islandItem.x, islandItem.y, islandItem.width, islandItem.height)] : [],
                           islandItem.radius, !win.island)
        updateFrost()
    }
    function updateFrost() {
        var rects = []
        // Comes in with the content and stays clipped to the island while it grows.
        if (win.blurOn && win.expanded && panel.opacity > 0) {
            const ix = islandItem.x, iy = islandItem.y, ir = ix + islandItem.width, ib = iy + islandItem.height
            for (const f of Notch.cards) {
                const c = f.surface
                if (!c || !c.visible || c.opacity < 0.5 || c.width <= 0 || c.height <= 0) continue
                const p = c.mapToItem(null, 0, 0)
                const x = Math.max(p.x, ix), y = Math.max(p.y, iy)
                const w = Math.min(p.x + c.width, ir) - x, h = Math.min(p.y + c.height, ib) - y
                if (w > 1 && h > 1) rects.push({ x: x, y: y, width: w, height: h, radius: f.radius })
            }
        }
        Shell.setLayerBlur(frostLayer, rects, Theme.radiusCard, false)
    }
    Connections { target: Notch; function onCardsMoved() { Qt.callLater(win.updateFrost) } function onTabChanged() { Qt.callLater(win.updateFrost) } }
    onHiddenChanged: updateInput()
    Connections { target: Theme; function onBlurChanged() { win.updateBlur() } }
    Window { id: glassLayer; transientParent: null; width: win.width; height: win.height; color: "transparent"; visible: false; title: "linPixel glass" }
    Window { id: frostLayer; transientParent: null; width: win.width; height: win.height; color: "transparent"; visible: false; title: "linPixel frost" }
    Component.onCompleted: {
        // Attached before this window is shown, so they stack under it: glass, then frost.
        Shell.attachLayer(glassLayer, "dock")
        Shell.attachLayer(frostLayer, "tooltip")
        Notch.tab = Config.lastTab
        updateInput()
    }

    Shortcut { sequences: ["Escape"]; enabled: win.expanded; onActivated: win.close() }

    // ---------------------------------------------------------------- other windows
    Loader {
        id: settingsLoader
        property string page: ""
        active: false
        source: "settings/SettingsWindow.qml"
        onLoaded: { item.showPage(page); item.closing.connect(() => settingsLoader.active = false) }
    }
    Loader {
        id: lyricsLoader
        active: false
        source: "LyricsWindow.qml"
        onLoaded: item.closing.connect(() => lyricsLoader.active = false)
    }
    Component.onDestruction: Config.lastTab = Notch.tab
    // First run: show the settings once so people find the options.
    Timer { interval: 1200; running: Config.firstRun; onTriggered: { Config.firstRun = false; Notch.settings("") } }
}
