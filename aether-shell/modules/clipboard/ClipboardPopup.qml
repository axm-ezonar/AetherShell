import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../core"
import "../../components"

// Rich Clipboard Manager (SUPER+V) — text + inline image thumbnails, search, pin/delete, clear-all
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "clipboard"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-clipboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    function initOpen() {
        clipSearch.text = "";
        ClipboardService.refresh("");
        clipSearch.forceActiveFocus();
    }

    onIsOpenChanged: if (isOpen) initOpen()
    Component.onCompleted: if (isOpen) initOpen()

    MouseArea { anchors.fill: parent; onClicked: ShellState.closeAll() }

    GlassSurface {
        anchors.centerIn: parent
        width: 580
        height: 540
        radius: Theme.radiusLg
        surfaceOpacity: 0.93
        accentRim: Theme.alpha(Theme.primary, 0.35)

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text { text: "󰅌"; font.family: Config.fontIcons; font.pixelSize: 20; color: Theme.primary }
                Text { text: "Clipboard History"; font.family: Config.fontSans; font.pixelSize: 17; font.weight: Font.Bold; color: Theme.fgSurface }
                Item { Layout.fillWidth: true }
                PillButton { icon: "󰎟"; text: "Clear Unpinned"; compact: true; minTouchHeight: 30; onClicked: ClipboardService.clearAll(false) }
                PillButton { icon: "󰩹"; text: "All"; compact: true; minTouchHeight: 30; accent: Theme.error; onClicked: ClipboardService.clearAll(true) }
            }

            // Search box
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 40; radius: Theme.radiusSm
                color: Theme.alpha(Theme.surfaceLow, 0.85); border.width: 1; border.color: Theme.glassBorder
                TextInput {
                    id: clipSearch
                    anchors.fill: parent; anchors.margins: 10
                    color: Theme.fgSurface; font.family: Config.fontSans; font.pixelSize: 13
                    onTextChanged: ClipboardService.refresh(text)
                    Keys.onEscapePressed: ShellState.closeAll()
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                    visible: clipSearch.text === ""
                    text: "Search copied text or images..."
                    font.family: Config.fontSans; font.pixelSize: 13; color: Theme.fgMuted
                }
            }

            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 8
                model: ClipboardService.entries

                delegate: GlassSurface {
                    required property var modelData
                    width: ListView.view.width
                    implicitHeight: modelData.kind === "image" ? 96 : Math.max(54, clipRow.implicitHeight + 16)
                    elevated: true
                    radius: Theme.radiusMd
                    surfaceOpacity: 0.72
                    accentRim: modelData.pinned ? Theme.alpha(Theme.primary, 0.7) : "transparent"

                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ClipboardService.copyItem(modelData.id);
                            ShellState.closeAll();
                        }
                    }

                    RowLayout {
                        id: clipRow
                        anchors.fill: parent; anchors.margins: 10; spacing: 10

                        // Inline image thumbnail
                        Rectangle {
                            visible: modelData.kind === "image" && modelData.imagePath !== ""
                            Layout.preferredWidth: 112; Layout.preferredHeight: 74
                            radius: Theme.radiusSm; clip: true
                            color: Theme.surfaceLow
                            Image {
                                anchors.fill: parent
                                source: modelData.imagePath ? ("file://" + modelData.imagePath) : ""
                                sourceSize: Qt.size(224, 148)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 3
                            Text {
                                Layout.fillWidth: true
                                text: modelData.preview
                                font.family: modelData.kind === "text" ? Config.fontMono : Config.fontSans
                                font.pixelSize: 12
                                color: Theme.fgSurface
                                wrapMode: Text.WrapAnywhere
                                maximumLineCount: 3; elide: Text.ElideRight
                            }
                            Text {
                                text: (modelData.pinned ? "󰐃 Pinned · " : "") + modelData.mime
                                font.family: Config.fontSans; font.pixelSize: 10; color: modelData.pinned ? Theme.primary : Theme.fgMuted
                            }
                        }

                        PillButton {
                            icon: modelData.pinned ? "󰐃" : "󰐄"
                            active: modelData.pinned
                            compact: true; minTouchHeight: 30
                            onClicked: ClipboardService.togglePin(modelData.id)
                        }
                        PillButton {
                            icon: "󰩹"; compact: true; minTouchHeight: 30; accent: Theme.error
                            onClicked: ClipboardService.deleteItem(modelData.id)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: ClipboardService.entries.length === 0
                    text: "Clipboard is empty — copy anything to start tracking"
                    font.family: Config.fontSans; font.pixelSize: 13; color: Theme.fgMuted
                }
            }
        }
    }
}
