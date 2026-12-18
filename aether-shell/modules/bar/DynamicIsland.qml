import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../core"
import "../../components"

// Centered Morphing Dynamic Island (Serpantinum + Caelestia inspired)
PanelWindow {
    id: root

    visible: Config.barEnabled && Config.isModuleVisible("dynamic_island") && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-island"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
    }

    readonly property color islandAccent: Config.moduleAccent("dynamic_island", Theme.primary)
    readonly property bool expanded: ShellState.islandExpanded
    readonly property int topOffset: (Config.barFloating && !Theme.isMonolith) ? Config.barMargin + 4 : 4

    margins.top: topOffset

    implicitWidth: expanded ? 450 : (ShellState.isRecording ? 196 : (ShellState.islandNoticeActive ? 310 : (MediaService.hasPlayer ? 256 : 168)))
    implicitHeight: expanded ? 196 : 32

    Behavior on implicitWidth {
        enabled: Theme.animate
        NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 0.7 }
    }
    Behavior on implicitHeight {
        enabled: Theme.animate
        NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 0.6 }
    }

    GlassSurface {
        id: pill
        anchors.fill: parent
        radius: root.expanded ? Theme.radiusLg : Theme.radiusPill
        surfaceOpacity: root.expanded ? Math.min(0.92, Theme.effectiveGlassOpacity + 0.14) : 0.84
        tintColor: Theme.surfaceLowest
        accentRim: ShellState.isRecording
            ? Theme.alpha(Theme.error, 0.85)
            : (ShellState.gameMode ? Theme.alpha(Theme.error, 0.75) : Theme.alpha(root.islandAccent, root.expanded ? 0.45 : 0.25))

        Behavior on radius { enabled: Theme.animate; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        HoverHandler {
            onHoveredChanged: {
                if (hovered) collapseTimer.stop();
                else if (ShellState.islandExpanded) collapseTimer.restart();
            }
        }

        Timer {
            id: collapseTimer
            interval: 650
            onTriggered: ShellState.islandExpanded = false
        }

        // COMPACT VIEW
        Item {
            anchors.fill: parent
            visible: !root.expanded
            opacity: root.expanded ? 0 : 1
            Behavior on opacity { enabled: Theme.animate; NumberAnimation { duration: 130 } }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: ShellState.islandExpanded = true
            }

            // 1. Live Pulsing Recording Pill (Highest Priority)
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 10
                spacing: 8
                visible: ShellState.isRecording

                Rectangle {
                    Layout.preferredWidth: 10; Layout.preferredHeight: 10; radius: 5
                    color: Theme.error
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: ShellState.isRecording && !ShellState.gameMode
                        NumberAnimation { to: 0.25; duration: 550 }
                        NumberAnimation { to: 1.0; duration: 550 }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "REC  " + MediaService.formatTime(ShellState.recordingSeconds)
                    font.family: Config.fontMono; font.pixelSize: 12; font.weight: Font.Bold
                    color: Theme.error
                }

                Rectangle {
                    implicitWidth: 44; implicitHeight: 20; radius: 10
                    color: Theme.error
                    Text {
                        anchors.centerIn: parent; text: "STOP"
                        font.family: Config.fontSans; font.pixelSize: 10; font.weight: Font.Bold
                        color: Theme.fgError
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: stopRecProc.running = true
                    }
                }
            }

            // 2. Notification Toast Pulse
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 12
                spacing: 8
                visible: !ShellState.isRecording && ShellState.islandNoticeActive

                Text { text: "󰂚"; font.family: Config.fontIcons; font.pixelSize: 14; color: root.islandAccent }
                Text {
                    Layout.fillWidth: true
                    text: ShellState.islandNoticeTitle + (ShellState.islandNoticeBody ? " — " + ShellState.islandNoticeBody : "")
                    font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Medium
                    color: Theme.fgSurface; elide: Text.ElideRight
                }
            }

            // 3. Active Media Compact Pill
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8; anchors.rightMargin: 10
                spacing: 8
                visible: !ShellState.isRecording && !ShellState.islandNoticeActive && MediaService.hasPlayer

                Rectangle {
                    Layout.preferredWidth: 20; Layout.preferredHeight: 20; radius: 10
                    color: Theme.primaryContainer
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: MediaService.artUrl
                        fillMode: Image.PreserveAspectCrop
                        visible: MediaService.artUrl !== ""
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: MediaService.artUrl === ""
                        text: "󰎈"; font.family: Config.fontIcons; font.pixelSize: 12; color: Theme.fgPrimaryContainer
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: MediaService.title
                    font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Medium
                    color: Theme.fgSurface; elide: Text.ElideRight
                }

                // Mini play/pause button
                Text {
                    text: MediaService.isPlaying ? "󰏤" : "󰐊"
                    font.family: Config.fontIcons; font.pixelSize: 14
                    color: root.islandAccent
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.togglePlay()
                    }
                }
            }

            // 4. Idle Ambient Pill (Weather / Mode Badge)
            RowLayout {
                anchors.centerIn: parent
                spacing: 8
                visible: !ShellState.isRecording && !ShellState.islandNoticeActive && !MediaService.hasPlayer

                Text {
                    visible: ShellState.gameMode || ShellState.monolithMode
                    text: ShellState.gameMode ? "󰊗 GAME" : "󰚀 MONOLITH"
                    font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold
                    color: ShellState.gameMode ? Theme.error : Theme.primary
                }

                Text {
                    visible: !ShellState.gameMode && !ShellState.monolithMode
                    text: (SystemService.weather.icon || "󰖕") + " " + (SystemService.weather.ok ? (SystemService.weather.temp + "°") : "Aether")
                    font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Medium
                    color: Theme.fgSurface
                }
            }
        }

        // EXPANDED MORPHING CARD (Media Player + Live Visualizer + Quick Capture)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10
            visible: root.expanded
            opacity: root.expanded ? 1 : 0
            Behavior on opacity { enabled: Theme.animate; NumberAnimation { duration: 180 } }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                // Album Art
                Rectangle {
                    Layout.preferredWidth: 64; Layout.preferredHeight: 64; radius: Theme.radiusMd
                    color: Theme.surfaceHigh
                    clip: true
                    border.width: 1; border.color: Theme.glassBorder

                    Image {
                        anchors.fill: parent
                        source: MediaService.artUrl
                        fillMode: Image.PreserveAspectCrop
                        visible: MediaService.artUrl !== ""
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: MediaService.artUrl === ""
                        text: "󰝚"; font.family: Config.fontIcons; font.pixelSize: 28
                        color: root.islandAccent
                    }
                }

                // Track Metadata + Controls
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    Text {
                        Layout.fillWidth: true
                        text: MediaService.hasPlayer ? MediaService.title : "AetherShell Dynamic Island"
                        font.family: Config.fontSans; font.pixelSize: 14; font.weight: Font.Bold
                        color: Theme.fgSurface; elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: MediaService.hasPlayer
                            ? (MediaService.artist || "Unknown Artist")
                            : (SystemService.weather.ok ? (SystemService.weather.city + " · " + SystemService.weather.temp + "° " + SystemService.weather.description) : "Tap Dashboard for telemetry")
                        font.family: Config.fontSans; font.pixelSize: 12
                        color: Theme.fgMuted; elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.topMargin: 4
                        spacing: 8
                        visible: MediaService.hasPlayer

                        PillButton { icon: "󰒮"; compact: true; minTouchHeight: 30; onClicked: MediaService.previous() }
                        PillButton {
                            icon: MediaService.isPlaying ? "󰏤" : "󰐊"
                            active: true; compact: true; minTouchHeight: 30
                            accent: root.islandAccent
                            onClicked: MediaService.togglePlay()
                        }
                        PillButton { icon: "󰒭"; compact: true; minTouchHeight: 30; onClicked: MediaService.next() }
                        Item { Layout.fillWidth: true }
                        PillButton { icon: "󰕮"; compact: true; minTouchHeight: 30; onClicked: ShellState.openPanel("dashboard") }
                    }
                }
            }

            // Scrubbable Seek Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: MediaService.hasPlayer && MediaService.length > 0

                Text {
                    text: MediaService.formatTime(MediaService.position)
                    font.family: Config.fontMono; font.pixelSize: 10; color: Theme.fgMuted
                }
                SmoothSlider {
                    Layout.fillWidth: true
                    from: 0; to: Math.max(1, MediaService.length)
                    value: MediaService.position
                    accent: root.islandAccent
                    liveUpdate: false
                    onReleasedValue: v => MediaService.seekTo(v)
                }
                Text {
                    text: MediaService.formatTime(MediaService.length)
                    font.family: Config.fontMono; font.pixelSize: 10; color: Theme.fgMuted
                }
            }

            // Live 24-Band PipeWire Audio Visualizer (strictly culled when hidden!)
            AudioVisualizer {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                barCount: 24
                barColor: root.islandAccent
                barColorHigh: Theme.tertiary
                active: root.expanded && MediaService.isPlaying
                visible: MediaService.hasPlayer
            }

            // Quick Actions when idle
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: !MediaService.hasPlayer

                PillButton { Layout.fillWidth: true; icon: "󰕮"; text: "Dashboard"; compact: true; onClicked: ShellState.openPanel("dashboard") }
                PillButton { Layout.fillWidth: true; icon: "󰄀"; text: "Capture"; compact: true; onClicked: { ShellState.islandExpanded = false; ShellState.regionSelectorMode = "screenshot"; ShellState.regionSelectorOpen = true; } }
                PillButton { Layout.fillWidth: true; icon: ShellState.isRecording ? "󰓛" : "󰻃"; text: ShellState.isRecording ? "Stop Rec" : "Record"; active: ShellState.isRecording; accent: Theme.error; compact: true; onClicked: stopRecProc.running = true }
            }
        }
    }

    Process {
        id: stopRecProc
        command: ["aether", "ipc", "record", "toggle"]
        onExited: SystemService.syncRecordingStatus()
    }
}
