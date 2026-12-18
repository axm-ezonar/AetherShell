import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../core"
import "../../components"

// Searchable Auto-Parsed Keybind Cheat Sheet (SUPER+/)
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "keybinds"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-keybinds"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    property var allBinds: []
    property string searchQuery: ""
    property string selectedCategory: "All"

    readonly property var categories: ["All", "AetherShell", "Modes", "Capture", "Display", "Media & Hardware", "Windows", "Workspaces", "System"]

    readonly property var filteredBinds: {
        const q = searchQuery.trim().toLowerCase();
        return allBinds.filter(b => {
            if (selectedCategory !== "All" && b.category !== selectedCategory) return false;
            if (!q) return true;
            return b.combo.toLowerCase().indexOf(q) >= 0 || b.description.toLowerCase().indexOf(q) >= 0 || b.category.toLowerCase().indexOf(q) >= 0;
        });
    }

    function initOpen() {
        kbSearch.text = "";
        searchQuery = "";
        selectedCategory = "All";
        kbProc.running = true;
        kbSearch.forceActiveFocus();
    }

    onIsOpenChanged: if (isOpen) initOpen()
    Component.onCompleted: if (isOpen) initOpen()

    MouseArea { anchors.fill: parent; onClicked: ShellState.closeAll() }

    GlassSurface {
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 920)
        height: Math.min(parent.height - 100, 620)
        radius: Theme.radiusLg
        surfaceOpacity: 0.94

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Text { text: "󰌌"; font.family: Config.fontIcons; font.pixelSize: 22; color: Theme.primary }
                Text { text: "Keybind Cheat Sheet"; font.family: Config.fontSans; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.fgSurface }
                Item { Layout.fillWidth: true }
                Text { text: root.filteredBinds.length + " shortcuts"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgMuted }
                PillButton { icon: "󰅖"; compact: true; minTouchHeight: 30; onClicked: ShellState.closeAll() }
            }

            // Search input
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 40; radius: Theme.radiusSm
                color: Theme.alpha(Theme.surfaceLow, 0.85); border.width: 1; border.color: Theme.glassBorder
                TextInput {
                    id: kbSearch
                    anchors.fill: parent; anchors.margins: 10
                    color: Theme.fgSurface; font.family: Config.fontSans; font.pixelSize: 13
                    onTextChanged: root.searchQuery = text
                    Keys.onEscapePressed: ShellState.closeAll()
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                    visible: kbSearch.text === ""
                    text: "Search shortcut or action (e.g. zoom, gamemode, wallpaper, lock)..."
                    font.family: Config.fontSans; font.pixelSize: 13; color: Theme.fgMuted
                }
            }

            // Category chips
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: root.categories
                    delegate: PillButton {
                        required property string modelData
                        text: modelData; compact: true; minTouchHeight: 28
                        active: root.selectedCategory === modelData
                        onClicked: root.selectedCategory = modelData
                    }
                }
            }

            // 2-Column Shortcut Grid
            GridView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                cellWidth: Math.floor(width / 2)
                cellHeight: 50
                model: root.filteredBinds

                delegate: Item {
                    required property var modelData
                    width: GridView.view.cellWidth
                    height: 46

                    Rectangle {
                        anchors.fill: parent; anchors.margins: 3; radius: Theme.radiusSm
                        color: Theme.alpha(Theme.surfaceHigh, 0.55)
                        border.width: 1; border.color: Theme.glassBorder

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8

                            // Keycap pill
                            Rectangle {
                                implicitWidth: keyTxt.implicitWidth + 14; implicitHeight: 26; radius: 6
                                color: Theme.primaryContainer
                                border.width: 1; border.color: Theme.alpha(Theme.primary, 0.45)
                                Text {
                                    id: keyTxt; anchors.centerIn: parent
                                    text: modelData.combo
                                    font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold
                                    color: Theme.fgPrimaryContainer
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.description
                                font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Medium
                                color: Theme.fgSurface; elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.category
                                font.family: Config.fontMono; font.pixelSize: 9; color: Theme.fgMuted
                            }
                        }
                    }
                }
            }
        }
    }

    Process {
        id: kbProc
        command: ["python3", Config.configDir + "/tools/aether-keybinds.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.allBinds = JSON.parse(text) || []; } catch (e) {}
            }
        }
    }
}
