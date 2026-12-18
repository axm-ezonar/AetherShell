pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.UPower

Singleton {
    id: root

    // Clock
    property string timeStr: Qt.formatTime(new Date(), "HH:mm")
    property string timeSecStr: Qt.formatTime(new Date(), "HH:mm:ss")
    property string dateStr: Qt.formatDate(new Date(), "ddd, MMM d")
    property string fullDateStr: Qt.formatDate(new Date(), "dddd, MMMM d, yyyy")

    // Telemetry (event-friendly low-overhead reads, paused when gameMode/occluded!)
    property real cpuUsage: 0.0
    property real ramUsage: 0.0
    property real ramUsedGb: 0.0
    property real ramTotalGb: 32.0
    property int cpuTemp: 45
    property var cpuHistory: [12, 14, 10, 15, 18, 12, 14, 16, 11, 13, 15, 14, 12, 16, 18, 14]
    property var ramHistory: [24, 24, 25, 25, 25, 26, 26, 25, 25, 26, 26, 26, 26, 27, 26, 26]
    property var tempHistory: [45, 45, 46, 46, 47, 46, 45, 46, 47, 46, 46, 47, 48, 47, 46, 46]

    // Internal CPU delta tracking
    property real _prevIdle: 0
    property real _prevTotal: 0

    // Battery (Event-driven via UPower!)
    readonly property var batDev: UPower.displayDevice
    readonly property int batteryPercent: batDev ? Math.round((batDev.percentage || 0) * 100) : 100
    readonly property bool onBattery: UPower.onBattery
    readonly property bool batteryCharging: batDev ? (batDev.state === UPowerDeviceState.Charging) : false
    readonly property real batteryWatts: batDev ? Math.abs(batDev.changeRate || 0) : 0.0
    readonly property int batteryHealth: batDev && batDev.healthPercentage > 0 ? Math.round(batDev.healthPercentage) : 75
    readonly property int batteryTimeToEmpty: batDev ? (batDev.timeToEmpty || 0) : 0

    // Power Profile (Event-driven via UPower PowerProfiles!)
    readonly property int powerProfile: PowerProfiles.profile
    readonly property string powerProfileName: {
        if (powerProfile === PowerProfile.PowerSaver) return "Power Saver";
        if (powerProfile === PowerProfile.Performance) return "Performance";
        return "Balanced";
    }

    // Brightness
    property int brightness: 80

    // Network summary
    property bool wifiEnabled: true
    property string wifiSsid: ""
    property int wifiSignal: 0
    property bool btPowered: false

    // Weather (Open-Meteo cached + auto-retry)
    property var weather: ({
        ok: false, city: "Local", temp: 0, feelsLike: 0, humidity: 0, wind: 0,
        description: "Loading...", icon: "󰖕", forecast: []
    })

    // Wellbeing Screen Time
    property int screenTimeMinutes: 0

    // CapsLock state
    property bool capsLockOn: false

    // Active Hyprland window info
    readonly property string activeWindowTitle: {
        const tl = Hyprland.activeToplevel;
        return (tl && tl.title) ? tl.title : "Desktop";
    }
    readonly property string activeWindowClass: {
        const tl = Hyprland.activeToplevel;
        return (tl && tl.wayland && tl.wayland.appId) ? tl.wayland.appId : "";
    }

    function setPowerProfile(prof) {
        PowerProfiles.profile = prof;
        const name = prof === PowerProfile.PowerSaver ? "Power Saver"
            : (prof === PowerProfile.Performance ? "Performance" : "Balanced");
        ShellState.showOsd("mode", "Power: " + name, prof === PowerProfile.Performance ? 100 : (prof === PowerProfile.Balanced ? 60 : 25));
    }

    function setBrightness(pct) {
        const clamped = Math.max(5, Math.min(100, Math.round(pct)));
        brightness = clamped;
        brightSetProc.exec(["brightnessctl", "set", clamped + "%"]);
    }

    function refreshBrightness() {
        brightGetProc.running = true;
    }

    function refreshWeather() {
        if (!Config.pluginEnabled("weather")) return;
        weatherProc.exec([
            "python3", Config.configDir + "/tools/aether-sys.py", "weather",
            String(Config.weatherLat), String(Config.weatherLon), Config.weatherCity
        ]);
    }

    function syncRecordingStatus() {
        recStatusProc.running = true;
    }

    function pushHistory(arr, val) {
        const next = arr.slice(1);
        next.push(val);
        return next;
    }

    function formatDuration(sec) {
        if (!sec || sec <= 0) return "";
        const h = Math.floor(sec / 3600);
        const m = Math.floor((sec % 3600) / 60);
        return h > 0 ? (h + "h " + m + "m") : (m + "m");
    }

    // 1s Clock tick (super light)
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: {
            const now = new Date();
            root.timeStr = Qt.formatTime(now, "HH:mm");
            root.timeSecStr = Qt.formatTime(now, "HH:mm:ss");
            root.dateStr = Qt.formatDate(now, "ddd, MMM d");
            root.fullDateStr = Qt.formatDate(now, "dddd, MMMM d, yyyy");
        }
    }

    // Telemetry reader: 2.5s when Dashboard/Bar visible, paused during Game Mode or Fullscreen!
    Timer {
        interval: ShellState.activePanel === "dashboard" ? 2000 : 4000
        repeat: true
        running: !ShellState.gameMode && (!ShellState.isFullscreen || ShellState.activePanel === "dashboard")
        triggeredOnStart: true
        onTriggered: {
            statFile.reload();
            memFile.reload();
            tempFile.reload();
        }
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        onLoaded: {
            const line = text().split("\n")[0] || "";
            const p = line.trim().split(/\s+/);
            if (p.length >= 5) {
                const idle = Number(p[4]) + (Number(p[5]) || 0);
                let total = 0;
                for (let i = 1; i < Math.min(p.length, 9); i++) total += Number(p[i]) || 0;
                if (root._prevTotal > 0 && total > root._prevTotal) {
                    const di = idle - root._prevIdle;
                    const dt = total - root._prevTotal;
                    const pct = Math.max(0, Math.min(100, Math.round((1 - di / dt) * 100)));
                    root.cpuUsage = pct;
                    root.cpuHistory = root.pushHistory(root.cpuHistory, pct);
                }
                root._prevIdle = idle;
                root._prevTotal = total;
            }
        }
    }

    FileView {
        id: memFile
        path: "/proc/meminfo"
        onLoaded: {
            const lines = text().split("\n");
            let total = 0, avail = 0;
            for (const l of lines) {
                if (l.startsWith("MemTotal:")) total = parseInt(l.split(/\s+/)[1], 10);
                else if (l.startsWith("MemAvailable:")) avail = parseInt(l.split(/\s+/)[1], 10);
            }
            if (total > 0) {
                const used = total - avail;
                const pct = Math.round((used / total) * 100);
                root.ramUsage = pct;
                root.ramUsedGb = Math.round((used / 1048576) * 10) / 10;
                root.ramTotalGb = Math.round((total / 1048576) * 10) / 10;
                root.ramHistory = root.pushHistory(root.ramHistory, pct);
            }
        }
    }

    FileView {
        id: tempFile
        path: "/sys/class/thermal/thermal_zone6/temp"
        onLoaded: {
            const v = parseInt(text().trim(), 10);
            if (!isNaN(v)) {
                const c = Math.round(v / 1000);
                root.cpuTemp = c;
                root.tempHistory = root.pushHistory(root.tempHistory, c);
            }
        }
    }

    // Backlight watcher (event-driven FileView on sysfs!)
    FileView {
        id: backlightWatcher
        path: "/sys/class/backlight/intel_backlight/brightness"
        watchChanges: true
        onFileChanged: root.refreshBrightness()
    }

    Process {
        id: brightGetProc
        command: ["sh", "-c", "echo $(( $(brightnessctl get) * 100 / $(brightnessctl max) ))"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseInt(text.trim(), 10);
                if (!isNaN(v)) root.brightness = v;
            }
        }
    }
    Process { id: brightSetProc }

    // Lightweight network/bt summary refresh (every 15s, paused in gameMode)
    Timer {
        interval: 15000
        repeat: true
        running: !ShellState.gameMode
        triggeredOnStart: true
        onTriggered: netSummaryProc.running = true
    }

    Process {
        id: netSummaryProc
        command: ["sh", "-c", "nmcli -t -f ACTIVE,SSID,SIGNAL dev wifi 2>/dev/null | grep '^yes:' | head -n1 ; echo '---' ; nmcli radio wifi 2>/dev/null ; echo '---' ; bluetoothctl show 2>/dev/null | grep -c 'Powered: yes' || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("---");
                const line = (parts[0] || "").trim();
                const radio = (parts[1] || "").trim();
                const bt = (parts[2] || "").trim();
                root.wifiEnabled = radio === "enabled";
                root.btPowered = bt === "1";
                if (line.startsWith("yes:")) {
                    const f = line.split(":");
                    root.wifiSsid = f[1] || "";
                    root.wifiSignal = parseInt(f[2], 10) || 0;
                } else {
                    root.wifiSsid = "";
                    root.wifiSignal = 0;
                }
            }
        }
    }

    // Weather refresh every 20 minutes
    Timer {
        interval: 1200000
        repeat: true
        running: Config.pluginEnabled("weather")
        triggeredOnStart: true
        onTriggered: root.refreshWeather()
    }

    Process {
        id: weatherProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(text);
                    if (obj) root.weather = obj;
                } catch (e) {}
            }
        }
    }

    // Wellbeing screen time tick (1 minute)
    Timer {
        interval: 60000
        repeat: true
        running: Config.wellbeingEnabled && Config.pluginEnabled("screentime") && !ShellState.screenLocked
        onTriggered: screenTimeTickProc.running = true
    }

    Process {
        id: screenTimeTickProc
        command: ["python3", Config.configDir + "/tools/aether-sys.py", "screentime", "--tick"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.screenTimeMinutes = JSON.parse(text).minutes || 0; } catch (e) {}
            }
        }
    }

    Process {
        id: screenTimeReadProc
        command: ["python3", Config.configDir + "/tools/aether-sys.py", "screentime"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.screenTimeMinutes = JSON.parse(text).minutes || 0; } catch (e) {}
            }
        }
    }

    Process {
        id: recStatusProc
        command: ["python3", Config.configDir + "/tools/aether-screenshot.py", "record", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    ShellState.isRecording = Boolean(d.recording);
                    ShellState.recordingStartEpoch = d.startedAt || 0;
                    if (!d.recording) ShellState.recordingSeconds = 0;
                } catch (e) {}
            }
        }
    }

    // Auto-schedule Blue Light / Gamma check (every 5 min when auto_schedule enabled)
    Timer {
        interval: 300000
        repeat: true
        running: Config.gammaAutoSchedule
        triggeredOnStart: true
        onTriggered: {
            const now = new Date();
            const curMin = now.getHours() * 60 + now.getMinutes();
            const parseHM = s => {
                const p = (s || "20:00").split(":");
                return (parseInt(p[0], 10) || 0) * 60 + (parseInt(p[1], 10) || 0);
            };
            const rise = parseHM(Config.gammaSunrise);
            const set = parseHM(Config.gammaSunset);
            const isNight = (curMin >= set || curMin < rise);
            gammaAutoProc.exec([
                "python3", Config.configDir + "/tools/aether-sys.py", "gamma",
                isNight ? String(Config.gammaNightTemperature) : "off"
            ]);
        }
    }
    Process { id: gammaAutoProc }

    Component.onCompleted: {
        refreshBrightness();
        screenTimeReadProc.running = true;
        syncRecordingStatus();
    }
}
