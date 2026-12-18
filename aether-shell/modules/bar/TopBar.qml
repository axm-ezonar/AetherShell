import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import "../../core"
import "../../components"

PanelWindow {
    id: root

    visible: Config.barEnabled && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-bar"
    WlrLayershell.layer: WlrLayer.Top
    color: "transparent"

    anchors {
        top: true
        left: true
        right: true
    }

    property bool revealHovered: false
    readonly property bool barShown: !Config.barAutohide || revealHovered || ShellState.anyPopupOpen
    readonly property int topGap: (Config.barFloating && !Theme.isMonolith) ? Config.barMargin : 0
    readonly property int sideGap: (Config.barFloating && !Theme.isMonolith) ? Config.barMargin * 2 : 0

    implicitHeight: Config.barHeight + topGap + 2
    exclusiveZone: Config.barAutohide ? 0 : (Config.barHeight + topGap)

    // Thin hover trigger when autohide is active
    MouseArea {
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 6
        visible: Config.barAutohide && !root.barShown
        hoverEnabled: true
        onEntered: root.revealHovered = true
    }

    GlassSurface {
        id: barFrame
        x: root.sideGap
        y: root.barShown ? root.topGap : -(Config.barHeight + 12)
        width: parent.width - root.sideGap * 2
        height: Config.barHeight
        radius: (Config.barFloating && !Theme.isMonolith) ? Theme.radiusMd : 0
        surfaceOpacity: Theme.effectiveGlassOpacity

        Behavior on y {
            enabled: Theme.animate
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }

        HoverHandler {
            onHoveredChanged: {
                if (hovered) hideDebounce.stop();
                else if (Config.barAutohide) hideDebounce.restart();
            }
        }

        Timer {
            id: hideDebounce
            interval: 500
            onTriggered: root.revealHovered = false
        }

        // Swipe down anywhere on bar to open Dashboard (Touchscreen ergonomics!)
        DragHandler {
            id: barSwipe
            yAxis.enabled: true
            xAxis.enabled: false
            target: null
            onActiveTranslationChanged: {
                if (active && activeTranslation.y > 32) {
                    ShellState.openPanel("dashboard");
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8

            // LEFT MODULES
            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 6
                Repeater {
                    model: Config.barModulesLeft
                    delegate: Loader {
                        required property string modelData
                        active: Config.isModuleVisible(modelData)
                        visible: active
                        sourceComponent: root.componentFor(modelData)
                    }
                }
            }

            // CENTER SPACER (Dynamic Island occupies top-center overlay cleanly)
            Item { Layout.fillWidth: true }

            // RIGHT MODULES
            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 6
                Repeater {
                    model: Config.barModulesRight
                    delegate: Loader {
                        required property string modelData
                        active: Config.isModuleVisible(modelData)
                        visible: active
                        sourceComponent: root.componentFor(modelData)
                    }
                }
            }
        }
    }

    function componentFor(modId) {
        switch (modId) {
            case "launcher": return modLauncher;
            case "workspaces": return modWorkspaces;
            case "active_window": return modActiveWindow;
            case "telemetry": return modTelemetry;
            case "wellbeing": return modWellbeing;
            case "tray": return modTray;
            case "audio": return modAudio;
            case "network": return modNetwork;
            case "battery": return modBattery;
            case "clock": return modClock;
            case "control_btn": return modControlBtn;
            default: return modEmpty;
        }
    }

    Component { id: modEmpty; Item { implicitWidth: 0; implicitHeight: 0 } }

    // 1. Launcher / Aether Crest Button
    Component {
        id: modLauncher
        Rectangle {
            readonly property color acc: Config.moduleAccent("launcher", Theme.primary)
            implicitWidth: 32; implicitHeight: 28; radius: Theme.radiusSm
            color: m.containsMouse ? Theme.alpha(acc, 0.24) : Theme.alpha(Theme.surfaceHigh, 0.55)
            border.width: 1; border.color: m.containsMouse ? Theme.alpha(acc, 0.7) : Theme.glassBorder
            Behavior on color { enabled: Theme.animate; ColorAnimation { duration: 130 } }

            Text {
                anchors.centerIn: parent
                text: "󰣇"
                font.family: Config.fontIcons; font.pixelSize: 16
                color: parent.acc
            }
            MouseArea {
                id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: ev => ev.button === Qt.RightButton ? ShellState.togglePanel("settings") : ShellState.togglePanel("launcher")
            }
        }
    }

    // 2. Interactive Hyprland Workspaces (with app icons + drag-and-drop move!)
    Component {
        id: modWorkspaces
        Rectangle {
            id: wsBox
            readonly property color acc: Config.moduleAccent("workspaces", Theme.primary)
            property int draggedWsId: -1

            implicitHeight: 28
            implicitWidth: wsRow.implicitWidth + 10
            radius: Theme.radiusSm
            color: Theme.alpha(Theme.surfaceLow, 0.55)
            border.width: 1; border.color: Theme.glassBorder

            function switchWs(target) {
                if (Hyprland.usingLua) Hyprland.dispatch('hl.dsp.focus({ workspace = "' + target + '" })');
                else Hyprland.dispatch("workspace " + target);
            }
            function moveWinToWs(target) {
                if (Hyprland.usingLua) Hyprland.dispatch('hl.dsp.window.move({ workspace = "' + target + '", silent = true })');
                else Hyprland.dispatch("movetoworkspacesilent " + target);
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                onWheel: ev => wsBox.switchWs(ev.angleDelta.y > 0 ? "e-1" : "e+1")
            }

            RowLayout {
                id: wsRow
                anchors.centerIn: parent
                spacing: 4

                Repeater {
                    model: {
                        const list = [];
                        const occupied = {};
                        const wsVals = Hyprland.workspaces.values || [];
                        let maxId = 5;
                        for (let i = 0; i < wsVals.length; i++) {
                            const w = wsVals[i];
                            if (w && w.id > 0) {
                                occupied[w.id] = w;
                                if (w.id > maxId) maxId = w.id;
                            }
                        }
                        maxId = Math.min(10, maxId);
                        for (let id = 1; id <= maxId; id++) {
                            list.push({ id: id, ws: occupied[id] || null });
                        }
                        return list;
                    }

                    delegate: Rectangle {
                        id: pill
                        required property var modelData
                        readonly property int wsId: modelData.id
                        readonly property var wsObj: modelData.ws
                        readonly property bool isFocused: Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id === wsId
                        readonly property var tls: (wsObj && wsObj.toplevels && wsObj.toplevels.values) ? wsObj.toplevels.values : []
                        readonly property bool hasWindows: tls.length > 0
                        readonly property bool isUrgent: wsObj ? Boolean(wsObj.urgent) : false

                        implicitHeight: 22
                        implicitWidth: Math.max(isFocused ? 30 : 22, innerRow.implicitWidth + 12)
                        radius: Theme.radiusPill

                        color: {
                            if (dropArea.containsDrag) return Theme.alpha(Theme.tertiary, 0.6);
                            if (isUrgent) return Theme.error;
                            if (isFocused) return wsBox.acc;
                            if (hasWindows) return Theme.alpha(Theme.fgSurface, 0.14);
                            return pillMouse.containsMouse ? Theme.alpha(Theme.fgSurface, 0.10) : "transparent";
                        }

                        Behavior on implicitWidth { enabled: Theme.animate; NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                        Behavior on color { enabled: Theme.animate; ColorAnimation { duration: 150 } }

                        RowLayout {
                            id: innerRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: String(pill.wsId)
                                font.family: Config.fontMono
                                font.pixelSize: 11
                                font.weight: pill.isFocused ? Font.Bold : Font.Medium
                                color: pill.isFocused ? Theme.fgPrimary : (pill.hasWindows ? Theme.fgSurface : Theme.fgMuted)
                            }

                            Repeater {
                                model: pill.tls.slice(0, 3)
                                delegate: AppIcon {
                                    required property var modelData
                                    size: 13
                                    appId: (modelData && modelData.wayland && modelData.wayland.appId) ? modelData.wayland.appId : ""
                                }
                            }
                        }

                        Drag.active: pillMouse.drag.active
                        Drag.hotSpot.x: width / 2
                        Drag.hotSpot.y: height / 2
                        Drag.keys: ["aether-ws"]

                        DropArea {
                            id: dropArea
                            anchors.fill: parent
                            keys: ["aether-ws"]
                            onDropped: {
                                if (wsBox.draggedWsId > 0 && wsBox.draggedWsId !== pill.wsId) {
                                    wsBox.moveWinToWs(String(pill.wsId));
                                }
                                wsBox.draggedWsId = -1;
                            }
                        }

                        MouseArea {
                            id: pillMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            drag.target: pill.hasWindows ? dragGhost : null
                            onPressed: wsBox.draggedWsId = pill.wsId
                            onClicked: wsBox.switchWs(String(pill.wsId))
                        }

                        Item { id: dragGhost; width: 1; height: 1 }
                    }
                }
            }
        }
    }

    // 3. Active Window Pill
    Component {
        id: modActiveWindow
        Rectangle {
            readonly property color acc: Config.moduleAccent("active_window", Theme.fgSurface)
            implicitHeight: 28
            implicitWidth: Math.min(240, titleRow.implicitWidth + 16)
            radius: Theme.radiusSm
            color: Theme.alpha(Theme.surfaceLow, 0.45)
            border.width: 1; border.color: Theme.glassBorder
            visible: SystemService.activeWindowTitle !== "Desktop"

            RowLayout {
                id: titleRow
                anchors.fill: parent
                anchors.leftMargin: 8; anchors.rightMargin: 8
                spacing: 6

                AppIcon {
                    size: 15
                    appId: SystemService.activeWindowClass
                    visible: SystemService.activeWindowClass !== ""
                }

                Text {
                    Layout.fillWidth: true
                    text: SystemService.activeWindowTitle
                    font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Medium
                    color: parent.parent.acc
                    elide: Text.ElideRight
                }
            }
        }
    }

    // 4. Clickable Telemetry Pill (CPU / RAM / Temp -> opens Process Monitor!)
    Component {
        id: modTelemetry
        Rectangle {
            readonly property color acc: Config.moduleAccent("telemetry", Theme.secondary)
            implicitHeight: 28
            implicitWidth: telRow.implicitWidth + 16
            radius: Theme.radiusSm
            color: tm.containsMouse ? Theme.alpha(acc, 0.22) : Theme.alpha(Theme.surfaceLow, 0.55)
            border.width: 1; border.color: ShellState.activePanel === "procmon" ? acc : Theme.glassBorder
            Behavior on color { enabled: Theme.animate; ColorAnimation { duration: 140 } }

            RowLayout {
                id: telRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: "󰻠 " + SystemService.cpuUsage + "%"
                    font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.DemiBold
                    color: SystemService.cpuUsage > 80 ? Theme.error : parent.parent.acc
                }
                Text {
                    text: "󰍛 " + SystemService.ramUsage + "%"
                    font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Medium
                    color: Theme.fgSurface
                }
                Text {
                    text: SystemService.cpuTemp + "°"
                    font.family: Config.fontMono; font.pixelSize: 11
                    color: SystemService.cpuTemp >= 78 ? Theme.error : Theme.fgMuted
                }
            }

            MouseArea {
                id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.togglePanel("procmon")
            }
        }
    }

    // 5. Wellbeing Screen-Time Ring
    Component {
        id: modWellbeing
        Rectangle {
            readonly property color acc: Config.moduleAccent("wellbeing", Theme.tertiary)
            readonly property real ratio: Math.min(1.0, SystemService.screenTimeMinutes / Math.max(1, Config.wellbeingGoalMinutes))
            visible: Config.wellbeingEnabled && Config.pluginEnabled("screentime")
            implicitHeight: 28
            implicitWidth: wbRow.implicitWidth + 14
            radius: Theme.radiusSm
            color: Theme.alpha(Theme.surfaceLow, 0.55)
            border.width: 1; border.color: Theme.glassBorder

            RowLayout {
                id: wbRow
                anchors.centerIn: parent
                spacing: 6

                Canvas {
                    id: ring
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                    property real pct: parent.parent.ratio
                    property color ringCol: parent.parent.acc
                    onPctChanged: requestPaint()
                    onRingColChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.lineWidth = 2.5;
                        ctx.beginPath();
                        ctx.arc(9, 9, 6.5, 0, Math.PI * 2);
                        ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.16);
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.arc(9, 9, 6.5, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.04, pct));
                        ctx.strokeStyle = pct > 0.9 ? Theme.error : ringCol;
                        ctx.lineCap = "round";
                        ctx.stroke();
                    }
                }

                Text {
                    text: {
                        const m = SystemService.screenTimeMinutes;
                        const h = Math.floor(m / 60);
                        const r = m % 60;
                        return h > 0 ? (h + "h" + (r < 10 ? "0" : "") + r) : (m + "m");
                    }
                    font.family: Config.fontMono; font.pixelSize: 11
                    color: Theme.fgMuted
                }
            }
        }
    }

    // 6. System Tray
    Component {
        id: modTray
        RowLayout {
            spacing: 4
            visible: SystemTray.items.values && SystemTray.items.values.length > 0
            Repeater {
                model: SystemTray.items.values
                delegate: Item {
                    required property var modelData
                    implicitWidth: 24; implicitHeight: 24
                    Image {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        source: modelData.icon || ""
                        smooth: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: ev => {
                            if (ev.button === Qt.RightButton && modelData.hasMenu) {
                                modelData.display(root, mapToItem(null, 0, height).x, Config.barHeight + 8);
                            } else {
                                modelData.activate();
                            }
                        }
                    }
                }
            }
        }
    }

    // 7. Audio Pill (scroll wheel adjusts PipeWire volume!)
    Component {
        id: modAudio
        Rectangle {
            readonly property color acc: Config.moduleAccent("audio", Theme.primary)
            implicitHeight: 28
            implicitWidth: auRow.implicitWidth + 14
            radius: Theme.radiusSm
            color: am.containsMouse ? Theme.alpha(acc, 0.20) : Theme.alpha(Theme.surfaceLow, 0.55)
            border.width: 1; border.color: Theme.glassBorder

            RowLayout {
                id: auRow
                anchors.centerIn: parent
                spacing: 5
                Text {
                    text: AudioService.muted ? "󰖁" : (AudioService.volume > 60 ? "󰕾" : (AudioService.volume > 20 ? "󰖀" : "󰕿"))
                    font.family: Config.fontIcons; font.pixelSize: 14
                    color: AudioService.muted ? Theme.error : parent.parent.acc
                }
                Text {
                    text: AudioService.muted ? "Mute" : (AudioService.volume + "%")
                    font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Medium
                    color: Theme.fgSurface
                }
            }

            MouseArea {
                id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: ev => ev.button === Qt.RightButton ? AudioService.toggleMute() : ShellState.togglePanel("controlCenter")
                onWheel: ev => AudioService.stepVolume(ev.angleDelta.y > 0 ? 5 : -5)
            }
        }
    }

    // 8. Network & BT Pill
    Component {
        id: modNetwork
        Rectangle {
            readonly property color acc: Config.moduleAccent("network", Theme.secondary)
            implicitHeight: 28
            implicitWidth: nwRow.implicitWidth + 14
            radius: Theme.radiusSm
            color: nm.containsMouse ? Theme.alpha(acc, 0.20) : Theme.alpha(Theme.surfaceLow, 0.55)
            border.width: 1; border.color: Theme.glassBorder

            RowLayout {
                id: nwRow
                anchors.centerIn: parent
                spacing: 6
                Text {
                    text: !SystemService.wifiEnabled ? "󰖪" : (SystemService.wifiSignal > 65 ? "󰤨" : (SystemService.wifiSignal > 35 ? "󰤥" : "󰤟"))
                    font.family: Config.fontIcons; font.pixelSize: 14
                    color: SystemService.wifiEnabled ? parent.parent.acc : Theme.fgMuted
                }
                Text {
                    visible: SystemService.btPowered
                    text: "󰂯"
                    font.family: Config.fontIcons; font.pixelSize: 13
                    color: Theme.tertiary
                }
            }

            MouseArea {
                id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.togglePanel("controlCenter")
            }
        }
    }

    // 9. Battery Pill (UPower % + Charging + Wattage)
    Component {
        id: modBattery
        Rectangle {
            readonly property color acc: Config.moduleAccent("battery",
                SystemService.batteryCharging ? Theme.primary : (SystemService.batteryPercent <= 20 ? Theme.error : Theme.fgSurface))
            implicitHeight: 28
            implicitWidth: batRow.implicitWidth + 14
            radius: Theme.radiusSm
            color: bm.containsMouse ? Theme.alpha(acc, 0.18) : Theme.alpha(Theme.surfaceLow, 0.55)
            border.width: 1; border.color: Theme.glassBorder

            RowLayout {
                id: batRow
                anchors.centerIn: parent
                spacing: 5
                Text {
                    text: SystemService.batteryCharging ? "󰂄"
                        : (SystemService.batteryPercent > 85 ? "󰁹"
                        : (SystemService.batteryPercent > 55 ? "󰂀"
                        : (SystemService.batteryPercent > 25 ? "󰁼" : "󰁺")))
                    font.family: Config.fontIcons; font.pixelSize: 14
                    color: parent.parent.acc
                }
                Text {
                    text: SystemService.batteryPercent + "%" + (SystemService.batteryWatts > 0.5 ? (" · " + SystemService.batteryWatts.toFixed(1) + "W") : "")
                    font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Medium
                    color: Theme.fgSurface
                }
            }

            MouseArea {
                id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.togglePanel("dashboard")
            }
        }
    }

    // 10. Clock Pill
    Component {
        id: modClock
        Rectangle {
            readonly property color acc: Config.moduleAccent("clock", Theme.fgSurface)
            implicitHeight: 28
            implicitWidth: clkRow.implicitWidth + 16
            radius: Theme.radiusSm
            color: cm.containsMouse ? Theme.alpha(Theme.primary, 0.20) : Theme.alpha(Theme.surfaceLow, 0.55)
            border.width: 1; border.color: ShellState.activePanel === "dashboard" ? Theme.primary : Theme.glassBorder

            RowLayout {
                id: clkRow
                anchors.centerIn: parent
                spacing: 6
                Text {
                    text: SystemService.dateStr
                    font.family: Config.fontSans; font.pixelSize: 11
                    color: Theme.fgMuted
                }
                Text {
                    text: SystemService.timeStr
                    font.family: Config.fontMono; font.pixelSize: 12; font.weight: Font.Bold
                    color: parent.parent.acc
                }
            }

            MouseArea {
                id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.togglePanel("dashboard")
            }
        }
    }

    // 11. Control Center + Notification Bell Button
    Component {
        id: modControlBtn
        Rectangle {
            readonly property color acc: Config.moduleAccent("control_btn", Theme.primary)
            implicitHeight: 28
            implicitWidth: cbRow.implicitWidth + 14
            radius: Theme.radiusSm
            color: cbm.containsMouse || ShellState.activePanel === "controlCenter"
                ? Theme.alpha(acc, 0.25) : Theme.alpha(Theme.surfaceLow, 0.55)
            border.width: 1; border.color: ShellState.activePanel === "controlCenter" ? acc : Theme.glassBorder

            RowLayout {
                id: cbRow
                anchors.centerIn: parent
                spacing: 6
                Text {
                    text: Config.dnd ? "󰂛" : "󰂚"
                    font.family: Config.fontIcons; font.pixelSize: 14
                    color: NotificationService.history.length > 0 && !Config.dnd ? parent.parent.acc : Theme.fgMuted
                }
                Text {
                    text: "󰒓"
                    font.family: Config.fontIcons; font.pixelSize: 14
                    color: Theme.fgSurface
                }
            }

            MouseArea {
                id: cbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: ev => ev.button === Qt.RightButton ? ShellState.togglePanel("notifications") : ShellState.togglePanel("controlCenter")
            }
        }
    }
}
