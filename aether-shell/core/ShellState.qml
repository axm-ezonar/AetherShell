pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    // Active overlay panel (mutually exclusive popups keep UHD 620 fill-rate minimal)
    // Values: "", "dashboard", "controlCenter", "launcher", "clipboard", "wallpaper", "keybinds", "settings", "procmon", "notifications"
    property string activePanel: ""
    property bool islandExpanded: false
    property bool screenLocked: false
    property bool regionSelectorOpen: false
    property string regionSelectorMode: "screenshot" // screenshot | screenshot-edit | record

    // Power & Focus Modes
    property bool gameMode: Config.gameMode
    property bool monolithMode: Config.monolithMode
    property bool caffeineActive: false

    // Screen Recording State
    property bool isRecording: false
    property int recordingStartEpoch: 0
    property int recordingSeconds: 0

    // Event-driven Fullscreen Occlusion Detector (Strict Shader Culling!)
    readonly property bool isFullscreen: {
        const ws = Hyprland.focusedWorkspace;
        return ws ? Boolean(ws.hasFullscreen) : false;
    }

    // Master Shader & Heavy-Animation Culling Flag
    readonly property bool cullEffects: isFullscreen || gameMode || monolithMode
    readonly property bool anyPopupOpen: activePanel !== "" || islandExpanded || regionSelectorOpen

    // OSD State
    property bool osdVisible: false
    property string osdKind: "volume" // volume | volume-mute | mic | brightness | capslock | mode | zoom | theme
    property string osdLabel: ""
    property int osdValue: 0

    // Brief Notification Pulse in Dynamic Island
    property string islandNoticeTitle: ""
    property string islandNoticeBody: ""
    property bool islandNoticeActive: false

    function togglePanel(name) {
        if (activePanel === name) {
            activePanel = "";
        } else {
            islandExpanded = false;
            activePanel = name;
        }
    }

    function openPanel(name) {
        islandExpanded = false;
        activePanel = name;
    }

    function closeAll() {
        activePanel = "";
        islandExpanded = false;
        regionSelectorOpen = false;
    }

    function showOsd(kind, label, value) {
        if (!Config.pluginEnabled("osd")) return;
        osdKind = kind;
        osdLabel = label;
        osdValue = Math.max(0, Math.min(150, Number(value) || 0));
        osdVisible = true;
        osdTimer.restart();
    }

    function pulseIslandNotice(title, body) {
        if (Config.dnd || gameMode) return;
        islandNoticeTitle = title;
        islandNoticeBody = body;
        islandNoticeActive = true;
        islandNoticeTimer.restart();
    }

    Timer {
        id: osdTimer
        interval: 2100
        onTriggered: root.osdVisible = false
    }

    Timer {
        id: islandNoticeTimer
        interval: 3400
        onTriggered: root.islandNoticeActive = false
    }

    // Only runs when wf-recorder is actively recording!
    Timer {
        interval: 1000
        repeat: true
        running: root.isRecording
        onTriggered: {
            if (root.recordingStartEpoch > 0) {
                root.recordingSeconds = Math.max(0, Math.floor(Date.now() / 1000) - root.recordingStartEpoch);
            } else {
                root.recordingSeconds += 1;
            }
        }
    }
}
