pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string configDir: homeDir + "/.config/aether-shell"
    readonly property string configJsonPath: configDir + "/config.json"
    readonly property string configTomlPath: configDir + "/config.toml"

    property var raw: ({})
    property bool loaded: false

    // General
    readonly property string profile: (raw.general && raw.general.profile) || "liquid-glass"
    readonly property int rounding: (raw.general && raw.general.rounding !== undefined) ? raw.general.rounding : 14
    readonly property string fontSans: (raw.general && raw.general.font_sans) || "Adwaita Sans"
    readonly property string fontMono: (raw.general && raw.general.font_mono) || "MesloLGS Nerd Font"
    readonly property string fontIcons: (raw.general && raw.general.font_icons) || "Symbols Nerd Font"
    readonly property bool animationsEnabled: (raw.general && raw.general.animations_enabled !== undefined) ? raw.general.animations_enabled : true
    readonly property bool touchMode: (raw.general && raw.general.touch_mode !== undefined) ? raw.general.touch_mode : true

    // Theme
    readonly property string themeMode: (raw.theme && raw.theme.mode) || "dark"
    readonly property string themeSource: (raw.theme && raw.theme.source) || "wallpaper"
    readonly property string matugenScheme: (raw.theme && raw.theme.matugen_scheme) || "scheme-expressive"
    readonly property real glassOpacity: (raw.theme && raw.theme.glass_opacity !== undefined) ? raw.theme.glass_opacity : 0.72
    readonly property real borderOpacity: (raw.theme && raw.theme.border_opacity !== undefined) ? raw.theme.border_opacity : 0.24
    readonly property bool blurEnabled: (raw.theme && raw.theme.blur_enabled !== undefined) ? raw.theme.blur_enabled : true

    // Wallpaper
    readonly property string wallpaperDir: expandHome((raw.wallpaper && raw.wallpaper.directory) || "~/Pictures/Wallpapers")
    readonly property string wallpaperCurrent: expandHome((raw.wallpaper && raw.wallpaper.current) || "~/Pictures/Wallpapers/catpuccin.jpg")
    readonly property string wallpaperTransition: (raw.wallpaper && raw.wallpaper.transition) || "radial"
    readonly property int wallpaperTransitionMs: (raw.wallpaper && raw.wallpaper.transition_ms) || 650
    readonly property var wallpaperFavorites: (raw.wallpaper && raw.wallpaper.favorites) || []
    readonly property bool videoPauseOnBattery: (raw.wallpaper && raw.wallpaper.video_pause_on_battery !== undefined) ? raw.wallpaper.video_pause_on_battery : true
    readonly property bool videoPauseOnFullscreen: (raw.wallpaper && raw.wallpaper.video_pause_on_fullscreen !== undefined) ? raw.wallpaper.video_pause_on_fullscreen : true

    // Bar
    readonly property bool barEnabled: (raw.bar && raw.bar.enabled !== undefined) ? raw.bar.enabled : true
    readonly property int barHeight: (raw.bar && raw.bar.height) || 40
    readonly property bool barFloating: (raw.bar && raw.bar.floating !== undefined) ? raw.bar.floating : true
    readonly property int barMargin: (raw.bar && raw.bar.margin !== undefined) ? raw.bar.margin : 6
    readonly property bool barAutohide: (raw.bar && raw.bar.autohide !== undefined) ? raw.bar.autohide : false
    readonly property var barModulesLeft: (raw.bar && raw.bar.modules_left) || ["launcher", "workspaces", "active_window"]
    readonly property var barModulesCenter: (raw.bar && raw.bar.modules_center) || ["dynamic_island"]
    readonly property var barModulesRight: (raw.bar && raw.bar.modules_right) || ["telemetry", "wellbeing", "tray", "audio", "network", "battery", "clock", "control_btn"]
    readonly property var barHiddenModules: (raw.bar && raw.bar.hidden_modules) || []
    readonly property var barModuleAccents: (raw.bar && raw.bar.module_accents) || ({})

    // Dock
    readonly property bool dockEnabled: (raw.dock && raw.dock.enabled !== undefined) ? raw.dock.enabled : true
    readonly property bool dockAutohide: (raw.dock && raw.dock.autohide !== undefined) ? raw.dock.autohide : true
    readonly property int dockHeight: (raw.dock && raw.dock.height) || 56
    readonly property int dockIconSize: (raw.dock && raw.dock.icon_size) || 38
    readonly property real dockMagnification: (raw.dock && raw.dock.magnification) || 1.32
    readonly property var dockPinnedApps: (raw.dock && raw.dock.pinned_apps) || ["kitty", "brave-origin", "vesktop", "antigravity"]

    // Dashboard / Weather
    readonly property string weatherCity: (raw.dashboard && raw.dashboard.weather_city) || "Auto"
    readonly property real weatherLat: (raw.dashboard && raw.dashboard.weather_lat) || 0.0
    readonly property real weatherLon: (raw.dashboard && raw.dashboard.weather_lon) || 0.0

    // Gamma
    readonly property bool gammaEnabled: (raw.gamma && raw.gamma.enabled) || false
    readonly property int gammaTemperature: (raw.gamma && raw.gamma.temperature) || 6500
    readonly property int gammaNightTemperature: (raw.gamma && raw.gamma.night_temperature) || 4000
    readonly property bool gammaAutoSchedule: (raw.gamma && raw.gamma.auto_schedule) || false
    readonly property string gammaSunrise: (raw.gamma && raw.gamma.sunrise) || "07:00"
    readonly property string gammaSunset: (raw.gamma && raw.gamma.sunset) || "20:00"

    // Notifications
    readonly property bool dnd: (raw.notifications && raw.notifications.dnd) || false
    readonly property int notifTimeoutMs: (raw.notifications && raw.notifications.timeout_ms) || 5000
    readonly property int notifMaxToasts: (raw.notifications && raw.notifications.max_toasts) || 4
    readonly property int notifHistoryLimit: (raw.notifications && raw.notifications.history_limit) || 50

    // Wellbeing
    readonly property bool wellbeingEnabled: (raw.wellbeing && raw.wellbeing.enabled !== undefined) ? raw.wellbeing.enabled : true
    readonly property int wellbeingGoalMinutes: (raw.wellbeing && raw.wellbeing.daily_goal_minutes) || 360

    // Lockscreen
    readonly property var lockscreen: raw.lockscreen || ({
        show_clock: true, show_date: true, show_weather: true, show_media: true, show_fprint: true,
        clock_align: "center", clock_y_ratio: 0.26, clock_size: 86, clock_format: "HH:mm", blur_radius: 48
    })

    // Plugins
    readonly property var plugins: raw.plugins || ({
        visualizer: true, screentime: true, weather: true, clipboard: true,
        dock: true, notifications: true, osd: true, touch_gestures: true
    })

    // Modes
    readonly property bool gameMode: (raw.modes && raw.modes.game_mode) || false
    readonly property bool monolithMode: (raw.modes && raw.modes.monolith_mode) || false

    function expandHome(p) {
        if (!p) return "";
        if (p.startsWith("~/")) return homeDir + p.slice(1);
        return p;
    }

    function moduleAccent(modId, fallbackColor) {
        const custom = barModuleAccents && barModuleAccents[modId];
        if (custom && custom.length >= 4) return custom;
        return fallbackColor;
    }

    function isModuleVisible(modId) {
        return !barHiddenModules || barHiddenModules.indexOf(modId) === -1;
    }

    function pluginEnabled(name) {
        return !plugins || plugins[name] !== false;
    }

    function setValue(dottedKey, val) {
        setterProc.exec(["python3", configDir + "/tools/aether-config.py", "set", dottedKey, JSON.stringify(val)]);
    }

    function saveFullObject(obj) {
        const jsonStr = JSON.stringify(obj);
        fullWriterProc.exec(["python3", "-c",
            "import sys,subprocess; p=subprocess.run(['python3','" + configDir + "/tools/aether-config.py','write-json'], input=sys.argv[1], text=True)",
            jsonStr
        ]);
    }

    function parseFile() {
        try {
            const txt = jsonView.text();
            if (txt && txt.trim().length > 0) {
                raw = JSON.parse(txt);
                loaded = true;
            }
        } catch (e) {
            console.warn("[Config] JSON parse warning:", e);
        }
    }

    FileView {
        id: jsonView
        path: root.configJsonPath
        watchChanges: true
        blockLoading: true
        onLoaded: root.parseFile()
        onFileChanged: reload()
    }

    // Watch manual edits to config.toml and auto-sync to config.json!
    FileView {
        id: tomlWatcher
        path: root.configTomlPath
        watchChanges: true
        onFileChanged: syncProc.running = true
    }

    Process {
        id: syncProc
        command: ["python3", root.configDir + "/tools/aether-config.py", "sync"]
    }

    Process { id: setterProc }
    Process { id: fullWriterProc }

    Component.onCompleted: parseFile()
}
