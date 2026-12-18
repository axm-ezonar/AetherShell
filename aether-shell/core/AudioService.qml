pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property int volume: (sink && sink.audio) ? Math.round((sink.audio.volume || 0) * 100) : 0
    readonly property bool muted: (sink && sink.audio) ? Boolean(sink.audio.muted) : false
    readonly property int micVolume: (source && source.audio) ? Math.round((source.audio.volume || 0) * 100) : 0
    readonly property bool micMuted: (source && source.audio) ? Boolean(source.audio.muted) : false

    // Detailed PipeWire Engine state (loaded on-demand when Control Center opens!)
    property var sinks: []
    property var sources: []
    property var apps: []
    property string eqPreset: "flat"
    property real balance: 0.0
    property bool mono: false

    function setVolume(pct) {
        if (sink && sink.audio) {
            sink.audio.volume = Math.max(0.0, Math.min(1.5, pct / 100.0));
        }
    }

    function stepVolume(deltaPct) {
        setVolume(Math.max(0, Math.min(150, volume + deltaPct)));
        ShellState.showOsd(muted ? "volume-mute" : "volume", muted ? "Muted" : "Volume", muted ? 0 : Math.max(0, Math.min(150, volume + deltaPct)));
    }

    function toggleMute() {
        if (sink && sink.audio) {
            sink.audio.muted = !sink.audio.muted;
        }
    }

    function toggleMicMute() {
        if (source && source.audio) {
            source.audio.muted = !source.audio.muted;
        }
    }

    function refreshDetails() {
        detailProc.running = true;
    }

    function setDefaultSink(name) {
        actProc.exec(["python3", Config.configDir + "/tools/aether-audio.py", "set-sink", name]);
        refreshDelay.restart();
    }

    function setDefaultSource(name) {
        actProc.exec(["python3", Config.configDir + "/tools/aether-audio.py", "set-source", name]);
        refreshDelay.restart();
    }

    function setAppVolume(id, pct) {
        actProc.exec(["python3", Config.configDir + "/tools/aether-audio.py", "app-vol", String(id), String(Math.round(pct))]);
    }

    function toggleAppMute(id) {
        actProc.exec(["python3", Config.configDir + "/tools/aether-audio.py", "app-mute", String(id)]);
        refreshDelay.restart();
    }

    function setEq(preset) {
        eqPreset = preset;
        actProc.exec(["python3", Config.configDir + "/tools/aether-audio.py", "eq", preset]);
        ShellState.showOsd("mode", "Audio EQ: " + preset.toUpperCase(), 100);
        refreshDelay.restart();
    }

    function setBalance(val) {
        balance = val;
        actProc.exec(["python3", Config.configDir + "/tools/aether-audio.py", "balance", String(val)]);
    }

    function setMono(enabled) {
        mono = enabled;
        actProc.exec(["python3", Config.configDir + "/tools/aether-audio.py", "mono", enabled ? "on" : "off"]);
        ShellState.showOsd("mode", enabled ? "Mono Audio ON" : "Stereo Audio ON", enabled ? 100 : 50);
        refreshDelay.restart();
    }

    Process {
        id: detailProc
        command: ["python3", Config.configDir + "/tools/aether-audio.py", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    root.sinks = d.sinks || [];
                    root.sources = d.sources || [];
                    root.apps = d.apps || [];
                    root.eqPreset = d.eq || "flat";
                    root.balance = d.balance || 0.0;
                    root.mono = Boolean(d.mono);
                } catch (e) {}
            }
        }
    }

    Process { id: actProc }

    Timer {
        id: refreshDelay
        interval: 280
        onTriggered: root.refreshDetails()
    }
}
