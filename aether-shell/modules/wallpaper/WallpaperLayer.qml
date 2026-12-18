import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import "../../core"

// Flagship Culled Wallpaper Engine (WlrLayer.Background)
// - Custom Qt6 GLSL ShaderEffect transitions (ONLY active during 650ms transition -> 0% idle GPU draw!)
// - Looping Video Wallpaper support (QtMultimedia) with auto-pause on Battery / Fullscreen / Game Mode!
PanelWindow {
    id: root

    visible: true
    WlrLayershell.namespace: "aether-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    exclusionMode: ExclusionMode.Ignore
    color: Theme.background

    anchors { top: true; bottom: true; left: true; right: true }

    property string currentPath: Config.wallpaperCurrent
    property string prevPath: ""
    property bool transitioning: false
    property real transitionProgress: 1.0

    function isVideoPath(p) {
        if (!p) return false;
        const l = p.toLowerCase();
        return l.endsWith(".mp4") || l.endsWith(".webm") || l.endsWith(".mkv") || l.endsWith(".mov") || l.endsWith(".m4v");
    }

    readonly property bool isVideo: isVideoPath(currentPath)
    readonly property bool shouldPauseVideo: !isVideo
        || ShellState.gameMode
        || ShellState.monolithMode
        || (Config.videoPauseOnBattery && SystemService.onBattery)
        || (Config.videoPauseOnFullscreen && ShellState.isFullscreen)

    readonly property real shaderMode: {
        switch (Config.wallpaperTransition) {
            case "wave": return 1.0;
            case "dissolve": return 2.0;
            case "fade": return 3.0;
            default: return 0.0; // radial
        }
    }

    Connections {
        target: Config
        function onWallpaperCurrentChanged() {
            const next = Config.wallpaperCurrent;
            if (!next || next === root.currentPath) return;
            if (root.isVideoPath(next) || root.isVideoPath(root.currentPath) || ShellState.cullEffects || !Config.animationsEnabled) {
                root.prevPath = "";
                root.currentPath = next;
                root.transitioning = false;
                root.transitionProgress = 1.0;
            } else {
                root.prevPath = root.currentPath;
                root.currentPath = next;
                root.transitionProgress = 0.0;
                root.transitioning = true;
                transAnim.restart();
            }
        }
    }

    NumberAnimation {
        id: transAnim
        target: root
        property: "transitionProgress"
        from: 0.0
        to: 1.0
        duration: Config.wallpaperTransitionMs
        easing.type: Easing.InOutCubic
        onFinished: {
            root.transitioning = false;
            root.prevPath = "";
        }
    }

    // Primary Static Image Surface (0% shader cost when idle!)
    Image {
        id: newImg
        anchors.fill: parent
        visible: !root.isVideo && !shaderEffect.visible
        source: (!root.isVideo && root.currentPath) ? ("file://" + root.currentPath) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        smooth: true
        cache: true
        layer.enabled: root.transitioning
    }

    // Offscreen Old Image (ONLY populated during active transition!)
    Image {
        id: oldImg
        anchors.fill: parent
        visible: false
        source: (root.transitioning && root.prevPath) ? ("file://" + root.prevPath) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        smooth: true
        layer.enabled: root.transitioning
    }

    // Compiled Qt6 GLSL Fragment Shader (STRICTLY CULLED once transition completes!)
    ShaderEffect {
        id: shaderEffect
        anchors.fill: parent
        visible: root.transitioning && !root.isVideo && !ShellState.cullEffects && oldImg.status === Image.Ready && newImg.status === Image.Ready
        property variant oldTex: oldImg
        property variant newTex: newImg
        property real progress: root.transitionProgress
        property real mode: root.shaderMode
        property real aspect: width / Math.max(1, height)
        fragmentShader: "file://" + Config.configDir + "/shaders/wallpaper_transition.frag.qsb"
    }

    // Lazy-Loaded Video Wallpaper Player (0 MB FFmpeg/VDPAU overhead on static wallpapers!)
    // Automatically pauses on Battery, Fullscreen, Game Mode, or Monolith Mode.
    Loader {
        anchors.fill: parent
        active: root.isVideo
        sourceComponent: Item {
            anchors.fill: parent
            MediaPlayer {
                id: vidPlayer
                source: "file://" + root.currentPath
                loops: MediaPlayer.Infinite
                videoOutput: vidOut
                audioOutput: AudioOutput { muted: true; volume: 0.0 }
                Component.onCompleted: {
                    if (!root.shouldPauseVideo) play();
                }
            }
            Connections {
                target: root
                function onShouldPauseVideoChanged() {
                    if (root.shouldPauseVideo) vidPlayer.pause();
                    else vidPlayer.play();
                }
            }
            VideoOutput {
                id: vidOut
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectCrop
            }
        }
    }

    // Subtle Monolith Dark Dim Overlay for deep focus readability
    Rectangle {
        anchors.fill: parent
        visible: ShellState.monolithMode
        color: Theme.alpha(Theme.background, 0.72)
    }
}
