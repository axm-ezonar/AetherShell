import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../core"
import "../../components"

// DMS-Style Live Process Monitor Popup (SUPER+P or click CPU/RAM pill)
// Antigravity & critical session daemons are PERMANENTLY filtered and protected.
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "procmon"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-procmon"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    property string sortBy: "cpu" // cpu | mem
    property string filterText: ""
    property var processes: []

    function refresh() {
        procList.exec(["python3", Config.configDir + "/tools/aether-sys.py", "processes", sortBy, filterText]);
    }

    onIsOpenChanged: if (isOpen) { refresh(); searchBox.forceActiveFocus(); }
    Component.onCompleted: if (isOpen) { refresh(); searchBox.forceActiveFocus(); }
    onSortByChanged: if (isOpen) refresh()

    // Live 2s refresh ONLY while popup is open!
    Timer {
        interval: 2000
        repeat: true
        running: root.isOpen
        onTriggered: root.refresh()
    }

    Item {
        anchors.fill: parent
        focus: root.isOpen
        Keys.onEscapePressed: ShellState.closeAll()
        MouseArea { anchors.fill: parent; onClicked: ShellState.closeAll() }
    }

    GlassSurface {
        anchors {
            top: parent.top; right: parent.right
            topMargin: Config.barHeight + 14; rightMargin: 120
        }
        width: 520
        height: 480
        radius: Theme.radiusLg
        surfaceOpacity: 0.92

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Process Monitor"; font.family: Config.fontSans; font.pixelSize: 16; font.weight: Font.Bold; color: Theme.fgSurface }
                Item { Layout.fillWidth: true }
                PillButton { text: "CPU"; compact: true; minTouchHeight: 28; active: root.sortBy === "cpu"; onClicked: root.sortBy = "cpu" }
                PillButton { text: "RAM"; compact: true; minTouchHeight: 28; active: root.sortBy === "mem"; onClicked: root.sortBy = "mem" }
            }

            // Live summary strip
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Text { text: "CPU: " + SystemService.cpuUsage + "%"; font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.primary }
                Text { text: "RAM: " + SystemService.ramUsedGb + " / " + SystemService.ramTotalGb + " GB (" + SystemService.ramUsage + "%)"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.secondary }
                Item { Layout.fillWidth: true }
                Text { text: "Temp: " + SystemService.cpuTemp + "°C"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.tertiary }
            }

            // Search bar
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 36; radius: Theme.radiusSm
                color: Theme.alpha(Theme.surfaceLow, 0.8); border.width: 1; border.color: Theme.glassBorder
                TextInput {
                    id: searchBox
                    anchors.fill: parent; anchors.margins: 9
                    color: Theme.fgSurface; font.family: Config.fontSans; font.pixelSize: 13
                    onTextChanged: { root.filterText = text; root.refresh(); }
                    Keys.onEscapePressed: ShellState.closeAll()
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                    visible: searchBox.text === ""
                    text: "Filter processes... (Protected session apps hidden)"
                    font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgMuted
                }
            }

            // Process list
            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 4
                model: root.processes
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 44
                    radius: Theme.radiusSm
                    color: pmMouse.containsMouse ? Theme.alpha(Theme.surfaceHigh, 0.85) : Theme.alpha(Theme.surfaceLow, 0.55)
                    border.width: 1; border.color: Theme.glassBorder

                    MouseArea { id: pmMouse; anchors.fill: parent; hoverEnabled: true }

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name + "  [" + modelData.pid + "]"
                                font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.DemiBold
                                color: Theme.fgSurface; elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.cmd
                                font.family: Config.fontMono; font.pixelSize: 10
                                color: Theme.fgMuted; elide: Text.ElideRight
                            }
                        }

                        Text {
                            Layout.preferredWidth: 52; horizontalAlignment: Text.AlignRight
                            text: modelData.cpu.toFixed(1) + "%"
                            font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold
                            color: modelData.cpu > 25 ? Theme.error : Theme.primary
                        }

                        Text {
                            Layout.preferredWidth: 66; horizontalAlignment: Text.AlignRight
                            text: modelData.rssMb.toFixed(0) + " MB"
                            font.family: Config.fontMono; font.pixelSize: 11
                            color: Theme.secondary
                        }

                        PillButton {
                            icon: "󰅖"; compact: true; minTouchHeight: 28; accent: Theme.error
                            onClicked: {
                                killProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "kill", String(modelData.pid)]);
                                refreshAfterKill.restart();
                            }
                        }
                    }
                }
            }
        }
    }

    Process {
        id: procList
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.processes = JSON.parse(text) || []; } catch (e) {}
            }
        }
    }
    Process { id: killProc }
    Timer { id: refreshAfterKill; interval: 350; onTriggered: root.refresh() }
}
