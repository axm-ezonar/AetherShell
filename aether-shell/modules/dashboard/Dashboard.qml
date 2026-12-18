import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import "../../core"
import "../../components"

// Unified Slide-Down Dashboard (SUPER+D or top-edge swipe)
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "dashboard"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-dashboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    property date viewMonth: new Date()

    function shiftMonth(delta) {
        const d = new Date(viewMonth.getFullYear(), viewMonth.getMonth() + delta, 1);
        viewMonth = d;
    }

    readonly property var calendarCells: {
        const y = viewMonth.getFullYear();
        const m = viewMonth.getMonth();
        const firstDay = new Date(y, m, 1).getDay(); // 0=Sun
        const startOffset = (firstDay + 6) % 7;      // Monday first
        const daysInMonth = new Date(y, m + 1, 0).getDate();
        const today = new Date();
        const isThisMonth = today.getFullYear() === y && today.getMonth() === m;
        const cells = [];
        for (let i = 0; i < startOffset; i++) cells.push({ day: "", isToday: false });
        for (let d = 1; d <= daysInMonth; d++) cells.push({ day: String(d), isToday: isThisMonth && today.getDate() === d });
        while (cells.length < 42) cells.push({ day: "", isToday: false });
        return cells;
    }

    // Backdrop dismiss + Escape key
    Item {
        anchors.fill: parent
        focus: root.isOpen
        Keys.onEscapePressed: ShellState.closeAll()
        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeAll()
        }
    }

    GlassSurface {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.isOpen ? (Config.barHeight + 14) : -540
        width: Math.min(parent.width - 36, 980)
        height: Math.min(parent.height - Config.barHeight - 40, 560)
        radius: Theme.radiusLg
        surfaceOpacity: Math.min(0.92, Theme.effectiveGlassOpacity + 0.12)

        Behavior on y {
            enabled: Theme.animate
            NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 0.45 }
        }

        MouseArea { anchors.fill: parent } // absorb inside clicks

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // Header bar: Big Date/Clock + Quick Profile Switcher
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                ColumnLayout {
                    spacing: 1
                    Text {
                        text: SystemService.timeSecStr
                        font.family: Config.fontMono; font.pixelSize: 28; font.weight: Font.Bold
                        color: Theme.fgSurface
                    }
                    Text {
                        text: SystemService.fullDateStr
                        font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Medium
                        color: Theme.fgMuted
                    }
                }

                Item { Layout.fillWidth: true }

                // Quick Visual Profile & Dark/Light Switcher
                RowLayout {
                    spacing: 6
                    PillButton {
                        icon: "󰚀"; text: "Glass"; compact: true
                        active: Config.profile === "liquid-glass" && !ShellState.monolithMode
                        onClicked: Config.setValue("general.profile", "liquid-glass")
                    }
                    PillButton {
                        icon: "󰏘"; text: "M3"; compact: true
                        active: Config.profile === "material3" && !ShellState.monolithMode
                        onClicked: Config.setValue("general.profile", "material3")
                    }
                    PillButton {
                        icon: Theme.isDark ? "󰖔" : "󰖙"
                        text: Theme.isDark ? "Dark" : "Light"
                        compact: true
                        onClicked: Theme.applyTheme(Theme.isDark ? "light" : "dark")
                    }
                    PillButton {
                        icon: "󰒓"; compact: true
                        onClicked: ShellState.openPanel("settings")
                    }
                }
            }

            // Main 3-Column Bento Grid
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                // COLUMN 1: Media Player + Live Audio Visualizer + Power Profiles
                ColumnLayout {
                    Layout.preferredWidth: 320
                    Layout.fillHeight: true
                    spacing: 12

                    GlassSurface {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        elevated: true
                        surfaceOpacity: 0.70

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: 74; Layout.preferredHeight: 74
                                    radius: Theme.radiusMd; clip: true
                                    color: Theme.primaryContainer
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
                                        text: "󰝚"; font.family: Config.fontIcons; font.pixelSize: 32
                                        color: Theme.fgPrimaryContainer
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3
                                    Text {
                                        Layout.fillWidth: true
                                        text: MediaService.title
                                        font.family: Config.fontSans; font.pixelSize: 15; font.weight: Font.Bold
                                        color: Theme.fgSurface; elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: MediaService.artist || (MediaService.hasPlayer ? "MPRIS Player" : "Play music to see live spectrum")
                                        font.family: Config.fontSans; font.pixelSize: 12
                                        color: Theme.fgMuted; elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        visible: MediaService.album !== ""
                                        text: MediaService.album
                                        font.family: Config.fontSans; font.pixelSize: 11
                                        color: Theme.primary; elide: Text.ElideRight
                                    }
                                }
                            }

                            // Scrubbable Progress
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text { text: MediaService.formatTime(MediaService.position); font.family: Config.fontMono; font.pixelSize: 10; color: Theme.fgMuted }
                                SmoothSlider {
                                    Layout.fillWidth: true
                                    from: 0; to: Math.max(1, MediaService.length)
                                    value: MediaService.position
                                    liveUpdate: false
                                    onReleasedValue: v => MediaService.seekTo(v)
                                }
                                Text { text: MediaService.formatTime(MediaService.length); font.family: Config.fontMono; font.pixelSize: 10; color: Theme.fgMuted }
                            }

                            // Controls
                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 14
                                PillButton { icon: "󰒮"; compact: true; onClicked: MediaService.previous() }
                                PillButton {
                                    icon: MediaService.isPlaying ? "󰏤" : "󰐊"
                                    active: true
                                    onClicked: MediaService.togglePlay()
                                }
                                PillButton { icon: "󰒭"; compact: true; onClicked: MediaService.next() }
                            }

                            // Live 24-Band PipeWire Audio Visualizer
                            AudioVisualizer {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 48
                                barCount: 24
                                active: root.isOpen && MediaService.isPlaying
                            }
                        }
                    }

                    // Power Profile Switcher
                    GlassSurface {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 68
                        elevated: true
                        surfaceOpacity: 0.70

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            PillButton {
                                Layout.fillWidth: true; icon: "󰌪"; text: "Saver"; compact: true
                                active: SystemService.powerProfile === PowerProfile.PowerSaver
                                onClicked: SystemService.setPowerProfile(PowerProfile.PowerSaver)
                            }
                            PillButton {
                                Layout.fillWidth: true; icon: "󰾅"; text: "Balanced"; compact: true
                                active: SystemService.powerProfile === PowerProfile.Balanced
                                onClicked: SystemService.setPowerProfile(PowerProfile.Balanced)
                            }
                            PillButton {
                                Layout.fillWidth: true; icon: "󱐋"; text: "Perf"; compact: true
                                active: SystemService.powerProfile === PowerProfile.Performance
                                accent: Theme.error
                                onClicked: SystemService.setPowerProfile(PowerProfile.Performance)
                            }
                        }
                    }
                }

                // COLUMN 2: Live System Telemetry Sparklines + Battery + Weather
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    // Sparkline Telemetry Grid
                    GlassSurface {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 205
                        elevated: true
                        surfaceOpacity: 0.70

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "System Telemetry"; font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.fgSurface }
                                Item { Layout.fillWidth: true }
                                PillButton { icon: "󰨇"; text: "Processes"; compact: true; minTouchHeight: 26; onClicked: ShellState.openPanel("procmon") }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 10

                                // CPU Sparkline
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                                    Text { text: "CPU  " + SystemService.cpuUsage + "%"; font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.primary }
                                    SparklineCanvas { Layout.fillWidth: true; Layout.fillHeight: true; values: SystemService.cpuHistory; strokeColor: Theme.primary; active: root.isOpen }
                                }
                                // RAM Sparkline
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                                    Text { text: "RAM  " + SystemService.ramUsedGb + "/" + SystemService.ramTotalGb + "G"; font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.secondary }
                                    SparklineCanvas { Layout.fillWidth: true; Layout.fillHeight: true; values: SystemService.ramHistory; strokeColor: Theme.secondary; active: root.isOpen }
                                }
                                // Temp Sparkline
                                ColumnLayout {
                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 4
                                    Text { text: "TEMP " + SystemService.cpuTemp + "°C"; font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.tertiary }
                                    SparklineCanvas { Layout.fillWidth: true; Layout.fillHeight: true; values: SystemService.tempHistory; minVal: 25; maxVal: 95; strokeColor: Theme.tertiary; active: root.isOpen }
                                }
                            }

                            // Battery Health & Wattage Bar
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Text {
                                    text: (SystemService.batteryCharging ? "󰂄 " : "󰁹 ") + SystemService.batteryPercent + "%"
                                    font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.primary
                                }
                                Text {
                                    text: SystemService.batteryWatts.toFixed(1) + "W"
                                    font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface
                                }
                                Text {
                                    text: "Health " + SystemService.batteryHealth + "%"
                                    font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgMuted
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "Screen " + Math.floor(SystemService.screenTimeMinutes / 60) + "h " + (SystemService.screenTimeMinutes % 60) + "m"
                                    font.family: Config.fontMono; font.pixelSize: 11; color: Theme.tertiary
                                }
                            }
                        }
                    }

                    // Weather Card (Open-Meteo Multi-Day Forecast)
                    GlassSurface {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        elevated: true
                        surfaceOpacity: 0.70

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Text {
                                    text: SystemService.weather.icon || "󰖕"
                                    font.family: Config.fontIcons; font.pixelSize: 34; color: Theme.primary
                                }
                                ColumnLayout {
                                    spacing: 1
                                    Text {
                                        text: (SystemService.weather.ok ? (SystemService.weather.temp + "°C") : "--°") + "  " + (SystemService.weather.description || "")
                                        font.family: Config.fontSans; font.pixelSize: 17; font.weight: Font.Bold; color: Theme.fgSurface
                                    }
                                    Text {
                                        text: (SystemService.weather.city || "Local") + " · Feels " + (SystemService.weather.feelsLike || 0) + "° · Humidity " + (SystemService.weather.humidity || 0) + "% · Wind " + (SystemService.weather.wind || 0) + " km/h"
                                        font.family: Config.fontSans; font.pixelSize: 11; color: Theme.fgMuted
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                PillButton { icon: "󰑐"; compact: true; minTouchHeight: 28; onClicked: SystemService.refreshWeather() }
                            }

                            // 5-Day Forecast Row
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 6

                                Repeater {
                                    model: SystemService.weather.forecast || []
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: Theme.radiusSm
                                        color: Theme.alpha(Theme.surfaceLow, 0.55)
                                        border.width: 1; border.color: Theme.glassBorder

                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: 3
                                            Text { Layout.alignment: Qt.AlignHCenter; text: modelData.day; font.family: Config.fontSans; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.fgMuted }
                                            Text { Layout.alignment: Qt.AlignHCenter; text: modelData.icon; font.family: Config.fontIcons; font.pixelSize: 18; color: Theme.secondary }
                                            Text { Layout.alignment: Qt.AlignHCenter; text: modelData.max + "°/" + modelData.min + "°"; font.family: Config.fontMono; font.pixelSize: 10; color: Theme.fgSurface }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // COLUMN 3: Interactive Calendar
                GlassSurface {
                    Layout.preferredWidth: 268
                    Layout.fillHeight: true
                    elevated: true
                    surfaceOpacity: 0.70

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            PillButton { icon: "󰅁"; compact: true; minTouchHeight: 28; onClicked: root.shiftMonth(-1) }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: Qt.formatDate(root.viewMonth, "MMMM yyyy")
                                font.family: Config.fontSans; font.pixelSize: 14; font.weight: Font.Bold
                                color: Theme.fgSurface
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.viewMonth = new Date() }
                            }
                            PillButton { icon: "󰅂"; compact: true; minTouchHeight: 28; onClicked: root.shiftMonth(1) }
                        }

                        // Day-of-week header
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 7
                            columnSpacing: 2
                            Repeater {
                                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                                delegate: Text {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData
                                    font.family: Config.fontMono; font.pixelSize: 10; font.weight: Font.Bold
                                    color: Theme.fgMuted
                                }
                            }
                        }

                        // Days Grid
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 7
                            rowSpacing: 4
                            columnSpacing: 2

                            Repeater {
                                model: root.calendarCells
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: Theme.radiusSm
                                    color: modelData.isToday ? Theme.primary : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.day
                                        font.family: Config.fontMono; font.pixelSize: 12
                                        font.weight: modelData.isToday ? Font.Bold : Font.Normal
                                        color: modelData.isToday ? Theme.fgPrimary : Theme.fgSurface
                                    }
                                }
                            }
                        }

                        // Quick Capture Row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            PillButton {
                                Layout.fillWidth: true; icon: "󰄀"; text: "Shot"; compact: true
                                onClicked: { ShellState.closeAll(); ShellState.regionSelectorMode = "screenshot"; ShellState.regionSelectorOpen = true; }
                            }
                            PillButton {
                                Layout.fillWidth: true; icon: "󰸉"; text: "Wall"; compact: true
                                onClicked: ShellState.openPanel("wallpaper")
                            }
                        }
                    }
                }
            }
        }
    }
}
