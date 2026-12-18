import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../../core"
import "../../components"

// Animated Notification Toasts with Urgency Styling, Action Buttons & Swipe-to-Dismiss
PanelWindow {
    id: root

    visible: NotificationService.activeToasts.length > 0 && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        right: true
    }
    margins.top: Config.barHeight + 16
    margins.right: 12

    implicitWidth: 368
    implicitHeight: Math.min(620, toastCol.implicitHeight + 12)

    ColumnLayout {
        id: toastCol
        anchors { top: parent.top; left: parent.left; right: parent.right }
        spacing: 8

        Repeater {
            model: NotificationService.activeToasts
            delegate: Item {
                id: toastWrap
                required property var modelData
                readonly property bool isCritical: modelData.urgency === NotificationUrgency.Critical

                Layout.fillWidth: true
                implicitHeight: card.implicitHeight

                GlassSurface {
                    id: card
                    width: parent.width
                    implicitHeight: innerCol.implicitHeight + 20
                    radius: Theme.radiusMd
                    surfaceOpacity: 0.90
                    accentRim: toastWrap.isCritical ? Theme.error : Theme.alpha(Theme.primary, 0.35)

                    // Swipe right to dismiss (touch & mouse friendly!)
                    DragHandler {
                        id: swipe
                        yAxis.enabled: false
                        xAxis.enabled: true
                        xAxis.minimum: 0
                        onActiveChanged: {
                            if (!active) {
                                if (card.x > 90) {
                                    NotificationService.dismissToast(toastWrap.modelData.id);
                                } else {
                                    card.x = 0;
                                }
                            }
                        }
                    }

                    opacity: Math.max(0.15, 1.0 - (card.x / 180.0))
                    Behavior on x { enabled: !swipe.active && Theme.animate; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    // Left urgency accent strip
                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 6 }
                        width: 3.5; radius: 2
                        color: toastWrap.isCritical ? Theme.error : Theme.primary
                    }

                    ColumnLayout {
                        id: innerCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 18; rightMargin: 12; topMargin: 10 }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            AppIcon {
                                size: 22
                                appId: toastWrap.modelData.appName
                                iconName: toastWrap.modelData.appIcon
                            }

                            Text {
                                Layout.fillWidth: true
                                text: toastWrap.modelData.appName
                                font.family: Config.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold
                                color: toastWrap.isCritical ? Theme.error : Theme.primary
                                elide: Text.ElideRight
                            }

                            Text {
                                text: toastWrap.modelData.timeStr
                                font.family: Config.fontMono; font.pixelSize: 10
                                color: Theme.fgMuted
                            }

                            Text {
                                text: "󰅖"
                                font.family: Config.fontIcons; font.pixelSize: 13
                                color: Theme.fgMuted
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.dismissToast(toastWrap.modelData.id)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                visible: toastWrap.modelData.image !== ""
                                Layout.preferredWidth: 42; Layout.preferredHeight: 42; radius: Theme.radiusSm; clip: true
                                color: Theme.surfaceHigh
                                Image {
                                    anchors.fill: parent
                                    source: toastWrap.modelData.image
                                    fillMode: Image.PreserveAspectCrop
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: toastWrap.modelData.summary
                                    font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold
                                    color: Theme.fgSurface; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    visible: toastWrap.modelData.body !== ""
                                    text: toastWrap.modelData.body
                                    font.family: Config.fontSans; font.pixelSize: 12
                                    color: Theme.fgMuted; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                                }
                            }
                        }

                        // Action buttons
                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: toastWrap.modelData.actions && toastWrap.modelData.actions.length > 0

                            Repeater {
                                model: toastWrap.modelData.actions
                                delegate: PillButton {
                                    required property var modelData
                                    text: modelData.text || "Open"
                                    compact: true
                                    minTouchHeight: 28
                                    onClicked: NotificationService.invokeAction(toastWrap.modelData, modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
