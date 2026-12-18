import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.UPower
import "../../core"
import "../../components"

// Control Center (SUPER+C or right-edge swipe)
// Wi-Fi, Bluetooth, PipeWire Audio Engine + EQ + Balance + Mono, Blue Light/Gamma Scheduler,
// Brightness, DND, Power Profiles, Caffeine, Game/Monolith Mode, LocalSend
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "controlCenter"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-control"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    property string activeTab: "audio" // audio | wifi | bluetooth | gamma
    property var wifiNetworks: []
    property var btDevices: []
    property string selectedSsid: ""
    property bool wifiScanning: false
    property bool btScanning: false
    property int gammaTemp: Config.gammaTemperature

    function initOpen() {
        AudioService.refreshDetails();
        SystemService.refreshBrightness();
        if (activeTab === "wifi") scanWifi();
        if (activeTab === "bluetooth") scanBt();
    }

    onIsOpenChanged: if (isOpen) initOpen()
    Component.onCompleted: if (isOpen) initOpen()

    onActiveTabChanged: {
        if (!isOpen) return;
        if (activeTab === "audio") AudioService.refreshDetails();
        else if (activeTab === "wifi") scanWifi();
        else if (activeTab === "bluetooth") scanBt();
    }

    function scanWifi() {
        wifiScanning = true;
        wifiListProc.running = true;
    }

    function scanBt() {
        btScanning = true;
        btListProc.running = true;
    }

    Item {
        anchors.fill: parent
        focus: root.isOpen
        Keys.onEscapePressed: ShellState.closeAll()
        MouseArea { anchors.fill: parent; onClicked: ShellState.closeAll() }
    }

    GlassSurface {
        id: drawer
        anchors {
            top: parent.top; right: parent.right; bottom: parent.bottom
            topMargin: Config.barHeight + 14; rightMargin: 12; bottomMargin: 14
        }
        width: 430
        radius: Theme.radiusLg
        surfaceOpacity: Math.min(0.93, Theme.effectiveGlassOpacity + 0.14)

        transform: Translate {
            x: root.isOpen ? 0 : 48
            Behavior on x { enabled: Theme.animate; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Control Center"
                    font.family: Config.fontSans; font.pixelSize: 17; font.weight: Font.Bold
                    color: Theme.fgSurface
                }
                Item { Layout.fillWidth: true }
                PillButton { icon: "󰂚"; compact: true; minTouchHeight: 30; onClicked: ShellState.openPanel("notifications") }
                PillButton { icon: "󰒓"; compact: true; minTouchHeight: 30; onClicked: ShellState.openPanel("settings") }
                PillButton { icon: "󰌾"; compact: true; minTouchHeight: 30; onClicked: { ShellState.closeAll(); ShellState.screenLocked = true; } }
            }

            // Quick Toggles Grid (Touch-optimized 3x2 + Modes)
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 8
                rowSpacing: 8

                PillButton {
                    Layout.fillWidth: true
                    icon: SystemService.wifiEnabled ? "󰤨" : "󰖪"
                    text: SystemService.wifiSsid !== "" ? SystemService.wifiSsid.slice(0, 9) : "Wi-Fi"
                    active: SystemService.wifiEnabled
                    compact: true
                    onClicked: { wifiToggleProc.running = true; }
                    onRightClicked: root.activeTab = "wifi"
                }

                PillButton {
                    Layout.fillWidth: true
                    icon: "󰂯"
                    text: "Bluetooth"
                    active: SystemService.btPowered
                    compact: true
                    onClicked: { btToggleProc.running = true; }
                    onRightClicked: root.activeTab = "bluetooth"
                }

                PillButton {
                    Layout.fillWidth: true
                    icon: Config.dnd ? "󰂛" : "󰂚"
                    text: "DND"
                    active: Config.dnd
                    compact: true
                    onClicked: Config.setValue("notifications.dnd", !Config.dnd)
                }

                PillButton {
                    Layout.fillWidth: true
                    icon: "󰅶"
                    text: "Caffeine"
                    active: ShellState.caffeineActive
                    compact: true
                    onClicked: {
                        ShellState.caffeineActive = !ShellState.caffeineActive;
                        ShellState.showOsd("mode", ShellState.caffeineActive ? "Caffeine ON (Idle Inhibited)" : "Caffeine OFF", ShellState.caffeineActive ? 100 : 0);
                    }
                }

                PillButton {
                    Layout.fillWidth: true
                    icon: "󰊗"
                    text: "Game"
                    active: ShellState.gameMode
                    accent: Theme.error
                    compact: true
                    onClicked: gameProc.running = true
                }

                PillButton {
                    Layout.fillWidth: true
                    icon: "󰚀"
                    text: "Monolith"
                    active: ShellState.monolithMode
                    compact: true
                    onClicked: monolithProc.running = true
                }
            }

            // Power Profile + LocalSend Quick Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                PillButton {
                    Layout.fillWidth: true; icon: "󰌪"; text: "Saver"; compact: true; minTouchHeight: 32
                    active: SystemService.powerProfile === PowerProfile.PowerSaver
                    onClicked: SystemService.setPowerProfile(PowerProfile.PowerSaver)
                }
                PillButton {
                    Layout.fillWidth: true; icon: "󰾅"; text: "Bal"; compact: true; minTouchHeight: 32
                    active: SystemService.powerProfile === PowerProfile.Balanced
                    onClicked: SystemService.setPowerProfile(PowerProfile.Balanced)
                }
                PillButton {
                    Layout.fillWidth: true; icon: "󱐋"; text: "Perf"; compact: true; minTouchHeight: 32
                    active: SystemService.powerProfile === PowerProfile.Performance
                    accent: Theme.error
                    onClicked: SystemService.setPowerProfile(PowerProfile.Performance)
                }
                PillButton {
                    icon: "󰑊"; text: "Send"; compact: true; minTouchHeight: 32
                    accent: Theme.secondary
                    onClicked: localSendProc.running = true
                }
            }

            // Master Brightness & Volume Sliders
            GlassSurface {
                Layout.fillWidth: true
                Layout.preferredHeight: 88
                elevated: true
                surfaceOpacity: 0.65

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Text { text: "󰃠"; font.family: Config.fontIcons; font.pixelSize: 17; color: Theme.tertiary }
                        SmoothSlider {
                            Layout.fillWidth: true; from: 5; to: 100
                            value: SystemService.brightness; accent: Theme.tertiary
                            onMoved: v => SystemService.setBrightness(v)
                        }
                        Text { Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight; text: SystemService.brightness + "%"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Text {
                            text: AudioService.muted ? "󰖁" : "󰕾"
                            font.family: Config.fontIcons; font.pixelSize: 17
                            color: AudioService.muted ? Theme.error : Theme.primary
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AudioService.toggleMute() }
                        }
                        SmoothSlider {
                            Layout.fillWidth: true; from: 0; to: 150
                            value: AudioService.volume; accent: Theme.primary
                            onMoved: v => AudioService.setVolume(v)
                        }
                        Text { Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight; text: AudioService.volume + "%"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface }
                    }
                }
            }

            // Tab Strip: Audio Engine | Wi-Fi | Bluetooth | Gamma
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                PillButton { Layout.fillWidth: true; icon: "󰓃"; text: "Audio"; compact: true; active: root.activeTab === "audio"; onClicked: root.activeTab = "audio" }
                PillButton { Layout.fillWidth: true; icon: "󰤨"; text: "Wi-Fi"; compact: true; active: root.activeTab === "wifi"; onClicked: root.activeTab = "wifi" }
                PillButton { Layout.fillWidth: true; icon: "󰂯"; text: "BT"; compact: true; active: root.activeTab === "bluetooth"; onClicked: root.activeTab = "bluetooth" }
                PillButton { Layout.fillWidth: true; icon: "󰖔"; text: "Gamma"; compact: true; active: root.activeTab === "gamma"; onClicked: root.activeTab = "gamma" }
            }

            // Tab Content Pane
            GlassSurface {
                Layout.fillWidth: true
                Layout.fillHeight: true
                elevated: true
                surfaceOpacity: 0.65

                // === TAB 1: PIPEWIRE AUDIO ENGINE ===
                Flickable {
                    anchors.fill: parent
                    anchors.margins: 12
                    visible: root.activeTab === "audio"
                    clip: true
                    contentHeight: audioCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: audioCol
                        width: parent.width
                        spacing: 12

                        // Quick EQ Presets
                        Text { text: "PipeWire EQ Presets"; font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.fgMuted }
                        Flow {
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: [
                                    { id: "flat", label: "Flat" },
                                    { id: "bass", label: "Bass+" },
                                    { id: "vocal", label: "Vocal" },
                                    { id: "studio", label: "Studio" },
                                    { id: "night", label: "Night" }
                                ]
                                delegate: PillButton {
                                    required property var modelData
                                    text: modelData.label; compact: true; minTouchHeight: 28
                                    active: AudioService.eqPreset === modelData.id
                                    onClicked: AudioService.setEq(modelData.id)
                                }
                            }
                        }

                        // L/R Balance + Mono Toggle
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Text { text: "L"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgMuted }
                            SmoothSlider {
                                Layout.fillWidth: true; from: -1.0; to: 1.0
                                value: AudioService.balance
                                liveUpdate: false
                                onReleasedValue: v => AudioService.setBalance(Math.round(v * 20) / 20)
                            }
                            Text { text: "R"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgMuted }
                            PillButton {
                                text: "Mono"; compact: true; minTouchHeight: 28
                                active: AudioService.mono
                                onClicked: AudioService.setMono(!AudioService.mono)
                            }
                        }

                        // Per-App Volume Mixer
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Per-App Mixer"; font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.fgMuted }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "Refresh"; font.family: Config.fontSans; font.pixelSize: 11; color: Theme.primary
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AudioService.refreshDetails() }
                            }
                        }

                        Text {
                            visible: AudioService.apps.length === 0
                            text: "No active app audio streams"
                            font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgMuted
                        }

                        Repeater {
                            model: AudioService.apps
                            delegate: ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true; spacing: 3
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true; text: modelData.name
                                        font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Medium
                                        color: Theme.fgSurface; elide: Text.ElideRight
                                    }
                                    Text {
                                        text: modelData.muted ? "󰖁" : (modelData.volume + "%")
                                        font.family: Config.fontMono; font.pixelSize: 11
                                        color: modelData.muted ? Theme.error : Theme.primary
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AudioService.toggleAppMute(modelData.id) }
                                    }
                                }
                                SmoothSlider {
                                    Layout.fillWidth: true; from: 0; to: 150; value: modelData.volume
                                    onMoved: v => AudioService.setAppVolume(modelData.id, v)
                                }
                            }
                        }

                        // Output & Input Device Switchers
                        Text { text: "Output Devices"; font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.fgMuted }
                        Repeater {
                            model: AudioService.sinks
                            delegate: PillButton {
                                required property var modelData
                                Layout.fillWidth: true
                                icon: modelData.isDefault ? "󰄬" : "󰓃"
                                text: modelData.description
                                active: modelData.isDefault
                                compact: true
                                onClicked: AudioService.setDefaultSink(modelData.name)
                            }
                        }

                        Text { text: "Input Microphones"; font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.fgMuted }
                        Repeater {
                            model: AudioService.sources
                            delegate: PillButton {
                                required property var modelData
                                Layout.fillWidth: true
                                icon: modelData.isDefault ? "󰄬" : "󰍬"
                                text: modelData.description
                                active: modelData.isDefault
                                compact: true
                                onClicked: AudioService.setDefaultSource(modelData.name)
                            }
                        }
                    }
                }

                // === TAB 2: WI-FI INLINE SCANNER ===
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    visible: root.activeTab === "wifi"
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: root.wifiScanning ? "Scanning networks..." : "Wi-Fi Networks"; font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.fgSurface }
                        Item { Layout.fillWidth: true }
                        PillButton { icon: "󰑐"; text: "Scan"; compact: true; minTouchHeight: 28; onClicked: root.scanWifi() }
                    }

                    // Inline Password Box if connecting to secured SSID
                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.selectedSsid !== ""
                        spacing: 6
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 34; radius: Theme.radiusSm
                            color: Theme.surfaceLow; border.width: 1; border.color: Theme.primary
                            TextInput {
                                id: wifiPassInput
                                anchors.fill: parent; anchors.margins: 8
                                echoMode: TextInput.Password
                                color: Theme.fgSurface; font.family: Config.fontSans; font.pixelSize: 12
                                onAccepted: {
                                    wifiConnectProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "wifi-connect", root.selectedSsid, text]);
                                    text = ""; root.selectedSsid = "";
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                                visible: wifiPassInput.text === ""
                                text: "Password for " + root.selectedSsid + "..."
                                font.family: Config.fontSans; font.pixelSize: 11; color: Theme.fgMuted
                            }
                        }
                        PillButton {
                            text: "Join"; active: true; compact: true; minTouchHeight: 32
                            onClicked: {
                                wifiConnectProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "wifi-connect", root.selectedSsid, wifiPassInput.text]);
                                wifiPassInput.text = ""; root.selectedSsid = "";
                            }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                        model: root.wifiNetworks
                        delegate: PillButton {
                            required property var modelData
                            width: ListView.view.width
                            icon: modelData.signal > 65 ? "󰤨" : (modelData.signal > 35 ? "󰤥" : "󰤟")
                            text: modelData.ssid + "  (" + modelData.signal + "%)" + (modelData.active ? " · Connected" : "")
                            active: modelData.active
                            compact: true
                            onClicked: {
                                if (modelData.security && modelData.security !== "Open" && !modelData.active) {
                                    root.selectedSsid = modelData.ssid;
                                    wifiPassInput.forceActiveFocus();
                                } else {
                                    wifiConnectProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "wifi-connect", modelData.ssid]);
                                }
                            }
                        }
                    }
                }

                // === TAB 3: BLUETOOTH INLINE SCANNER ===
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    visible: root.activeTab === "bluetooth"
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: root.btScanning ? "Scanning..." : "Bluetooth Devices"; font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.fgSurface }
                        Item { Layout.fillWidth: true }
                        PillButton { icon: "󰂰"; text: "Discover"; compact: true; minTouchHeight: 28; onClicked: { btScanProc.running = true; root.scanBt(); } }
                    }

                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                        model: root.btDevices
                        delegate: PillButton {
                            required property var modelData
                            width: ListView.view.width
                            icon: modelData.connected ? "󰂱" : "󰂯"
                            text: modelData.name + (modelData.connected ? " · Connected" : (modelData.paired ? " · Paired" : ""))
                            active: modelData.connected
                            compact: true
                            onClicked: {
                                btActProc.exec(["python3", Config.configDir + "/tools/aether-sys.py",
                                    modelData.connected ? "bt-disconnect" : "bt-connect", modelData.mac]);
                                btRefreshDelay.restart();
                            }
                        }
                    }
                }

                // === TAB 4: BLUE LIGHT / GAMMA SCHEDULER ===
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    visible: root.activeTab === "gamma"
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Blue Light & Color Temperature"; font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.fgSurface }
                        Item { Layout.fillWidth: true }
                        PillButton {
                            text: Config.gammaEnabled ? "ON" : "OFF"
                            active: Config.gammaEnabled; compact: true; minTouchHeight: 28
                            onClicked: {
                                const next = !Config.gammaEnabled;
                                Config.setValue("gamma.enabled", next);
                                gammaProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "gamma", next ? String(root.gammaTemp) : "off"]);
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Text { text: "2500K"; font.family: Config.fontMono; font.pixelSize: 10; color: Theme.tertiary }
                        SmoothSlider {
                            Layout.fillWidth: true; from: 2500; to: 6500
                            value: root.gammaTemp; accent: Theme.tertiary
                            liveUpdate: false
                            onMoved: v => root.gammaTemp = Math.round(v / 100) * 100
                            onReleasedValue: v => {
                                const t = Math.round(v / 100) * 100;
                                root.gammaTemp = t;
                                Config.setValue("gamma.temperature", t);
                                Config.setValue("gamma.enabled", t < 6450);
                                gammaProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "gamma", t < 6450 ? String(t) : "off"]);
                            }
                        }
                        Text { text: root.gammaTemp + "K"; font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.fgSurface }
                    }

                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: [
                                { k: 6500, label: "Daylight (Off)" },
                                { k: 4800, label: "Warm 4800K" },
                                { k: 4000, label: "Evening 4000K" },
                                { k: 3200, label: "Night 3200K" }
                            ]
                            delegate: PillButton {
                                required property var modelData
                                text: modelData.label; compact: true; minTouchHeight: 28
                                active: root.gammaTemp === modelData.k
                                onClicked: {
                                    root.gammaTemp = modelData.k;
                                    Config.setValue("gamma.temperature", modelData.k);
                                    Config.setValue("gamma.enabled", modelData.k < 6450);
                                    gammaProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "gamma", modelData.k < 6450 ? String(modelData.k) : "off"]);
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: "Auto Sunrise / Sunset Schedule"; font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.fgSurface }
                            Text { text: "Warm " + Config.gammaNightTemperature + "K between " + Config.gammaSunset + " and " + Config.gammaSunrise; font.family: Config.fontSans; font.pixelSize: 11; color: Theme.fgMuted }
                        }
                        PillButton {
                            text: Config.gammaAutoSchedule ? "Auto" : "Manual"
                            active: Config.gammaAutoSchedule; compact: true
                            onClicked: Config.setValue("gamma.auto_schedule", !Config.gammaAutoSchedule)
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }

    // Subprocesses (strictly on-demand, zero polling!)
    Process {
        id: wifiListProc
        command: ["python3", Config.configDir + "/tools/aether-sys.py", "wifi-list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiScanning = false;
                try { root.wifiNetworks = JSON.parse(text).networks || []; } catch (e) {}
            }
        }
    }
    Process {
        id: wifiToggleProc
        command: ["python3", Config.configDir + "/tools/aether-sys.py", "wifi-toggle"]
        onExited: wifiListProc.running = true
    }
    Process { id: wifiConnectProc; onExited: wifiListProc.running = true }

    Process {
        id: btListProc
        command: ["python3", Config.configDir + "/tools/aether-sys.py", "bt-list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.btScanning = false;
                try { root.btDevices = JSON.parse(text).devices || []; } catch (e) {}
            }
        }
    }
    Process { id: btToggleProc; command: ["python3", Config.configDir + "/tools/aether-sys.py", "bt-toggle"]; onExited: btListProc.running = true }
    Process { id: btScanProc; command: ["python3", Config.configDir + "/tools/aether-sys.py", "bt-scan"] }
    Process { id: btActProc }
    Timer { id: btRefreshDelay; interval: 900; onTriggered: root.scanBt() }

    Process { id: gammaProc }
    Process { id: gameProc; command: ["aether", "ipc", "gamemode", "toggle"] }
    Process { id: monolithProc; command: ["aether", "ipc", "monolith", "toggle"] }
    Process {
        id: localSendProc
        command: ["sh", "-c", "command -v localsend >/dev/null 2>&1 && setsid localsend >/dev/null 2>&1 & notify-send -a AetherShell 'LocalSend' 'Install localsend-bin (AUR) for native LAN file sharing'"]
    }
}
