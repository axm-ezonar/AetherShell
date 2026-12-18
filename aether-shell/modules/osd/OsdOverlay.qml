import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../core"
import "../../components"

// Sleek Animated OSD Pill (Volume, Mic, Brightness, CapsLock, Zoom, Game/Monolith Mode)
PanelWindow {
    id: root

    visible: ShellState.osdVisible && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { bottom: true }
    margins.bottom: 84

    readonly property bool isModeBadge: ShellState.osdKind === "mode" || ShellState.osdKind === "theme" || ShellState.osdKind === "capslock"
    readonly property color osdAccent: {
        if (ShellState.osdKind === "volume-mute" || ShellState.osdKind === "mic") return Theme.error;
        if (ShellState.osdLabel.indexOf("GAME MODE ON") !== -1) return Theme.error;
        if (ShellState.osdKind === "brightness") return Theme.tertiary;
        return Theme.primary;
    }
    readonly property string osdIcon: {
        switch (ShellState.osdKind) {
            case "volume": return ShellState.osdValue > 60 ? "󰕾" : (ShellState.osdValue > 20 ? "󰖀" : "󰕿");
            case "volume-mute": return "󰖁";
            case "mic": return ShellState.osdValue > 0 ? "󰍬" : "󰍭";
            case "brightness": return "󰃠";
            case "capslock": return "󰪛";
            case "zoom": return "󰍉";
            case "theme": return "󰏘";
            default: return "󱐋";
        }
    }

    implicitWidth: isModeBadge ? Math.max(230, osdRow.implicitWidth + 36) : 284
    implicitHeight: 54

    GlassSurface {
        anchors.fill: parent
        radius: Theme.radiusPill
        surfaceOpacity: 0.90
        accentRim: Theme.alpha(root.osdAccent, 0.65)

        RowLayout {
            id: osdRow
            anchors.fill: parent
            anchors.leftMargin: 18; anchors.rightMargin: 18
            spacing: 12

            Text {
                text: root.osdIcon
                font.family: Config.fontIcons; font.pixelSize: 20
                color: root.osdAccent
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: ShellState.osdLabel
                        font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold
                        color: Theme.fgSurface; elide: Text.ElideRight
                    }
                    Text {
                        visible: !root.isModeBadge && ShellState.osdKind !== "zoom"
                        text: ShellState.osdValue + "%"
                        font.family: Config.fontMono; font.pixelSize: 12; font.weight: Font.Bold
                        color: root.osdAccent
                    }
                }

                // Animated level bar for numeric OSDs
                Rectangle {
                    visible: !root.isModeBadge
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6; radius: 3
                    color: Theme.alpha(Theme.fgSurface, 0.16)

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, ShellState.osdValue / 100.0))
                        height: parent.height; radius: 3
                        color: root.osdAccent
                        Behavior on width { enabled: Theme.animate; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }
}
