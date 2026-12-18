import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../core"
import "../../components"

// Auto-Hide Floating Dock with Foreign-Toplevel tracking, Hover Magnification & Drag-to-Reorder
PanelWindow {
    id: root

    visible: Config.dockEnabled && Config.pluginEnabled("dock") && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-dock"
    WlrLayershell.layer: WlrLayer.Top
    exclusiveZone: 0
    color: "transparent"

    anchors {
        bottom: true
    }

    property bool revealed: !Config.dockAutohide
    property real mouseDockX: -999
    property int dragSourceIdx: -1

    readonly property bool dockVisible: (!Config.dockAutohide && !ShellState.isFullscreen && !ShellState.monolithMode) || revealed

    // Merge pinned apps + running Wayland foreign-toplevels
    readonly property var dockItems: {
        const pinned = Config.dockPinnedApps || [];
        const tls = ToplevelManager.toplevels.values || [];
        const map = {};
        const order = [];

        for (let i = 0; i < pinned.length; i++) {
            const id = pinned[i];
            const k = id.toLowerCase();
            map[k] = { appId: id, pinned: true, running: false, activated: false, toplevel: null, pinIndex: i };
            order.push(k);
        }
        for (let j = 0; j < tls.length; j++) {
            const tl = tls[j];
            if (!tl || !tl.appId) continue;
            const k = tl.appId.toLowerCase();
            if (map[k]) {
                map[k].running = true;
                if (tl.activated) map[k].activated = true;
                if (!map[k].toplevel || tl.activated) map[k].toplevel = tl;
            } else {
                map[k] = { appId: tl.appId, pinned: false, running: true, activated: Boolean(tl.activated), toplevel: tl, pinIndex: -1 };
                order.push(k);
            }
        }
        return order.map(k => map[k]);
    }

    implicitWidth: Math.max(220, dockRow.implicitWidth + 44)
    implicitHeight: Config.dockHeight + 28
    margins.bottom: 6

    // Bottom edge reveal trigger when hidden
    MouseArea {
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 10
        visible: !root.dockVisible
        hoverEnabled: true
        onEntered: {
            hideTimer.stop();
            root.revealed = true;
        }
    }

    GlassSurface {
        id: dockPlate
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.dockVisible ? (parent.height - height) : (parent.height + 16)
        width: dockRow.implicitWidth + 24
        height: Config.dockHeight
        radius: Theme.radiusLg
        surfaceOpacity: Math.min(0.88, Theme.effectiveGlassOpacity + 0.08)

        Behavior on y {
            enabled: Theme.animate
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: {
                hideTimer.stop();
                root.revealed = true;
            }
            onPositionChanged: ev => root.mouseDockX = ev.x
            onExited: {
                root.mouseDockX = -999;
                if (Config.dockAutohide || ShellState.isFullscreen || ShellState.monolithMode) {
                    hideTimer.restart();
                }
            }
        }

        RowLayout {
            id: dockRow
            anchors.centerIn: parent
            spacing: 8

            Repeater {
                model: root.dockItems
                delegate: Item {
                    id: slot
                    required property var modelData
                    required property int index

                    readonly property real centerX: x + width / 2 + 12
                    readonly property real dist: Math.abs(root.mouseDockX - centerX)
                    readonly property real magFactor: {
                        if (root.mouseDockX < 0 || ShellState.gameMode) return 1.0;
                        const radius = 86.0;
                        if (dist > radius) return 1.0;
                        const norm = (1.0 + Math.cos(Math.PI * dist / radius)) * 0.5;
                        return 1.0 + norm * (Config.dockMagnification - 1.0);
                    }

                    implicitWidth: Config.dockIconSize + 6
                    implicitHeight: Config.dockIconSize + 10

                    Item {
                        id: iconWrap
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6 + (slot.magFactor - 1.0) * 26
                        width: Config.dockIconSize
                        height: Config.dockIconSize
                        scale: slot.magFactor

                        Behavior on scale { enabled: Theme.animate; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        Behavior on anchors.bottomMargin { enabled: Theme.animate; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -3
                            radius: Theme.radiusSm + 2
                            color: slot.modelData.activated ? Theme.alpha(Theme.primary, 0.22) : (itemMouse.containsMouse ? Theme.alpha(Theme.fgSurface, 0.12) : "transparent")
                            border.width: slot.modelData.activated ? 1 : 0
                            border.color: Theme.alpha(Theme.primary, 0.55)
                        }

                        AppIcon {
                            anchors.centerIn: parent
                            size: Config.dockIconSize - 4
                            appId: slot.modelData.appId
                        }
                    }

                    // Running indicator dot
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1
                        width: slot.modelData.activated ? 16 : (slot.modelData.running ? 6 : 0)
                        height: 3.5
                        radius: 2
                        color: slot.modelData.activated ? Theme.primary : Theme.fgMuted
                        visible: slot.modelData.running
                        Behavior on width { enabled: Theme.animate; NumberAnimation { duration: 160 } }
                    }

                    // Drag-to-reorder pinned dock icons
                    DropArea {
                        anchors.fill: parent
                        keys: ["aether-dock"]
                        onDropped: {
                            if (root.dragSourceIdx >= 0 && slot.modelData.pinIndex >= 0 && root.dragSourceIdx !== slot.modelData.pinIndex) {
                                const arr = (Config.dockPinnedApps || []).slice();
                                const moved = arr.splice(root.dragSourceIdx, 1)[0];
                                arr.splice(slot.modelData.pinIndex, 0, moved);
                                Config.setValue("dock.pinned_apps", arr);
                            }
                            root.dragSourceIdx = -1;
                        }
                    }

                    Drag.active: itemMouse.drag.active
                    Drag.keys: ["aether-dock"]

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        drag.target: slot.modelData.pinned ? dockGhost : null
                        onEntered: root.mouseDockX = slot.centerX
                        onPressed: {
                            if (slot.modelData.pinned) root.dragSourceIdx = slot.modelData.pinIndex;
                        }
                        onClicked: ev => {
                            if (ev.button === Qt.RightButton) {
                                // Toggle pin/unpin cleanly (never closes Antigravity!)
                                const arr = (Config.dockPinnedApps || []).slice();
                                const idx = arr.findIndex(x => x.toLowerCase() === slot.modelData.appId.toLowerCase());
                                if (idx >= 0) arr.splice(idx, 1);
                                else arr.push(slot.modelData.appId);
                                Config.setValue("dock.pinned_apps", arr);
                            } else {
                                if (slot.modelData.toplevel) {
                                    slot.modelData.toplevel.activate();
                                } else {
                                    root.launchApp(slot.modelData.appId);
                                }
                            }
                        }
                    }
                    Item { id: dockGhost; width: 1; height: 1 }
                }
            }
        }
    }

    function launchApp(appId) {
        const entry = DesktopEntries.heuristicLookup(appId);
        if (entry) {
            entry.execute();
        } else {
            launchProc.exec(["hyprctl", "dispatch", "exec", appId]);
        }
    }

    Process { id: launchProc }

    Timer {
        id: hideTimer
        interval: 650
        onTriggered: root.revealed = false
    }
}
