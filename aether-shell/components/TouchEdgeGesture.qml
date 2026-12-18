import QtQuick
import Quickshell
import Quickshell.Wayland
import "../core"

// Invisible touchscreen edge gesture zones:
// - Swipe down from top edge -> Dashboard
// - Swipe left from right edge -> Control Center
Scope {
    id: root

    // Top-edge swipe down strip (4px thin so it never interferes with top bar clicks)
    PanelWindow {
        visible: Config.pluginEnabled("touch_gestures") && Config.touchMode && !ShellState.screenLocked
        WlrLayershell.namespace: "aether-touch-edge"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; left: true; right: true }
        implicitHeight: 5

        MouseArea {
            anchors.fill: parent
            property real startY: 0
            property bool fired: false
            onPressed: ev => { startY = ev.y; fired = false; }
            onPositionChanged: ev => {
                if (!fired && (ev.y - startY) > 26) {
                    fired = true;
                    ShellState.openPanel("dashboard");
                }
            }
        }
    }

    // Right-edge swipe left strip (6px thin)
    PanelWindow {
        visible: Config.pluginEnabled("touch_gestures") && Config.touchMode && !ShellState.screenLocked
        WlrLayershell.namespace: "aether-touch-edge"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { right: true; top: true; bottom: true }
        margins.top: 48
        margins.bottom: 48
        implicitWidth: 6

        MouseArea {
            anchors.fill: parent
            property real startX: 0
            property bool fired: false
            onPressed: ev => { startX = ev.x; fired = false; }
            onPositionChanged: ev => {
                if (!fired && (startX - ev.x) > 26) {
                    fired = true;
                    ShellState.openPanel("controlCenter");
                }
            }
        }
    }
}
