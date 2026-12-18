import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../../core"
import "../../components"

// Persistent Notification History Drawer (SUPER+N)
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "notifications"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    onVisibleChanged: if (visible) NotificationService.unreadCount = 0
    Component.onCompleted: if (visible) NotificationService.unreadCount = 0

    // Click outside to close
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.closeAll()
    }

    GlassSurface {
        id: drawer
        anchors {
            top: parent.top; right: parent.right; bottom: parent.bottom
            topMargin: Config.barHeight + 16; rightMargin: 12; bottomMargin: 16
        }
        width: 380
        radius: Theme.radiusLg
        surfaceOpacity: 0.90

        transform: Translate {
            x: root.isOpen ? 0 : 40
            Behavior on x { enabled: Theme.animate; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        MouseArea { anchors.fill: parent } // absorb clicks inside drawer

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Notifications"
                    font.family: Config.fontSans; font.pixelSize: 17; font.weight: Font.Bold
                    color: Theme.fgSurface
                }
                Rectangle {
                    visible: NotificationService.history.length > 0
                    implicitWidth: cntTxt.implicitWidth + 12; implicitHeight: 20; radius: 10
                    color: Theme.primaryContainer
                    Text {
                        id: cntTxt; anchors.centerIn: parent
                        text: String(NotificationService.history.length)
                        font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold
                        color: Theme.fgPrimaryContainer
                    }
                }
                Item { Layout.fillWidth: true }
                PillButton {
                    icon: Config.dnd ? "󰂛" : "󰂚"
                    text: "DND"
                    active: Config.dnd
                    compact: true
                    onClicked: Config.setValue("notifications.dnd", !Config.dnd)
                }
                PillButton {
                    icon: "󰎟"
                    text: "Clear"
                    compact: true
                    onClicked: NotificationService.clearHistory()
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: NotificationService.history

                delegate: GlassSurface {
                    required property var modelData
                    width: ListView.view.width
                    implicitHeight: hCol.implicitHeight + 18
                    elevated: true
                    radius: Theme.radiusMd
                    surfaceOpacity: 0.72
                    accentRim: modelData.urgency === NotificationUrgency.Critical ? Theme.error : "transparent"

                    ColumnLayout {
                        id: hCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            AppIcon { size: 18; appId: modelData.appName; iconName: modelData.appIcon }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.appName
                                font.family: Config.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold
                                color: Theme.primary; elide: Text.ElideRight
                            }
                            Text {
                                text: modelData.timeStr
                                font.family: Config.fontMono; font.pixelSize: 10; color: Theme.fgMuted
                            }
                            Text {
                                text: "󰅖"
                                font.family: Config.fontIcons; font.pixelSize: 13; color: Theme.fgMuted
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.dismissHistoryItem(modelData.id)
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.summary
                            font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold
                            color: Theme.fgSurface; wrapMode: Text.WordWrap
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: modelData.body !== ""
                            text: modelData.body
                            font.family: Config.fontSans; font.pixelSize: 12
                            color: Theme.fgMuted; wrapMode: Text.WordWrap; maximumLineCount: 4; elide: Text.ElideRight
                        }
                    }
                }

                Item {
                    anchors.centerIn: parent
                    visible: NotificationService.history.length === 0
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰂜"; font.family: Config.fontIcons; font.pixelSize: 36
                            color: Theme.fgMuted
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "All caught up"
                            font.family: Config.fontSans; font.pixelSize: 14; font.weight: Font.Medium
                            color: Theme.fgMuted
                        }
                    }
                }
            }
        }
    }
}
