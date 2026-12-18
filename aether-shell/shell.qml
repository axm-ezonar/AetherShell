//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "./core"
import "./components"
import "./modules/wallpaper"
import "./modules/bar"
import "./modules/notifications"
import "./modules/osd"
import "./modules/lockscreen"

ShellRoot {
    id: shellRoot

    // Zero-Restart IPC Router (`aether ipc ...`)
    IpcHandler {
        target: "aether"

        function togglePanel(name: string) {
            ShellState.togglePanel(name);
        }

        function openPanel(name: string) {
            ShellState.openPanel(name);
        }

        function closeAll() {
            ShellState.closeAll();
        }

        function showOsd(kind: string, label: string, value: string) {
            ShellState.showOsd(kind, label, parseInt(value, 10) || 0);
        }

        function setGameMode(enabled: bool) {
            ShellState.gameMode = enabled;
            ShellState.showOsd("mode", enabled ? "GAME MODE ON" : "GAME MODE OFF", enabled ? 100 : 0);
        }

        function setMonolithMode(enabled: bool) {
            ShellState.monolithMode = enabled;
            ShellState.showOsd("mode", enabled ? "MONOLITH FOCUS ON" : "MONOLITH FOCUS OFF", enabled ? 100 : 0);
        }

        function openRegionSelector(mode: string) {
            ShellState.regionSelectorMode = mode || "screenshot";
            ShellState.regionSelectorOpen = true;
        }

        function syncRecording() {
            SystemService.syncRecordingStatus();
        }

        function lockScreen() {
            ShellState.closeAll();
            ShellState.screenLocked = true;
        }
    }

    // Idle Inhibitor (Caffeine toggle or active Game Mode)
    IdleInhibitor {
        enabled: ShellState.caffeineActive || ShellState.gameMode
    }

    // Always-Ready Core Surfaces (Ultra-Lean GPU/RAM Footprint on Intel UHD 620)
    WallpaperLayer {}
    TopBar {}
    DynamicIsland {}
    FloatingDock {}
    NotificationToasts {}
    OsdOverlay {}
    TouchEdgeGesture {}
    LockScreen {}

    // On-Demand Lazy-Loaded Overlays (0 MB GPU texture / thumbnail RAM when closed!)
    LazyLoader { active: ShellState.activePanel === "notifications"; source: Qt.resolvedUrl("./modules/notifications/NotificationDrawer.qml") }
    LazyLoader { active: ShellState.activePanel === "dashboard"; source: Qt.resolvedUrl("./modules/dashboard/Dashboard.qml") }
    LazyLoader { active: ShellState.activePanel === "controlCenter"; source: Qt.resolvedUrl("./modules/controlcenter/ControlCenter.qml") }
    LazyLoader { active: ShellState.activePanel === "procmon"; source: Qt.resolvedUrl("./modules/bar/ProcessMonitorPopup.qml") }
    LazyLoader { active: ShellState.activePanel === "launcher"; source: Qt.resolvedUrl("./modules/launcher/SpotlightLauncher.qml") }
    LazyLoader { active: ShellState.activePanel === "clipboard"; source: Qt.resolvedUrl("./modules/clipboard/ClipboardPopup.qml") }
    LazyLoader { active: ShellState.activePanel === "keybinds"; source: Qt.resolvedUrl("./modules/keybinds/KeybindOverlay.qml") }
    LazyLoader { active: ShellState.activePanel === "wallpaper"; source: Qt.resolvedUrl("./modules/wallpaper/WallpaperPicker.qml") }
    LazyLoader { active: ShellState.activePanel === "settings"; source: Qt.resolvedUrl("./modules/settings/SettingsWindow.qml") }
    LazyLoader { active: ShellState.regionSelectorOpen; source: Qt.resolvedUrl("./modules/screenshot/RegionSelector.qml") }
}
