import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../core"
import "../../components"

// Unified Spotlight Launcher (SUPER+SPACE)
// Fuzzy frequency-ranked Apps, Inline Math Calculator, `>` Shell Runner,
// Emoji Picker, Web Search Shortcuts (g/gh/aw/yt/ddg), and Inline Wallpaper Tab!
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "launcher"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    property string modeTab: "apps" // apps | emoji | wallpapers
    property string query: ""
    property int selectedIndex: 0
    property var freqMap: ({})
    property var wallpapers: []

    readonly property var emojis: [
        { e: "🚀", k: "rocket launch ship fast" }, { e: "🔥", k: "fire flame hot lit" },
        { e: "✨", k: "sparkles magic shine star" }, { e: "⚡", k: "zap bolt lightning fast" },
        { e: "❤️", k: "heart love red" }, { e: "👍", k: "thumbsup ok yes good" },
        { e: "🎉", k: "tada party celebrate" }, { e: "😂", k: "joy laugh funny lol" },
        { e: "😎", k: "cool sunglasses" }, { e: "🤔", k: "thinking hmm wonder" },
        { e: "👀", k: "eyes look watch" }, { e: "💻", k: "laptop code dev computer" },
        { e: "🐧", k: "penguin linux arch" }, { e: "🧠", k: "brain smart ai think" },
        { e: "🎨", k: "art palette theme color" }, { e: "🎵", k: "music note audio song" },
        { e: "🎧", k: "headphones audio sound" }, { e: "📸", k: "camera screenshot photo" },
        { e: "🔒", k: "lock security key" }, { e: "🌙", k: "moon night dark" },
        { e: "☀️", k: "sun light day bright" }, { e: "🌈", k: "rainbow colors" },
        { e: "☕", k: "coffee caffeine drink" }, { e: "🎮", k: "game controller play" },
        { e: "📦", k: "package box ship" }, { e: "🔧", k: "wrench tool fix config" },
        { e: "✅", k: "check done yes pass" }, { e: "❌", k: "cross no error fail" },
        { e: "⚠️", k: "warning alert caution" }, { e: "💡", k: "bulb idea tip" },
        { e: "📁", k: "folder dir files" }, { e: "🔍", k: "search find magnifying" },
        { e: "🌍", k: "earth globe web world" }, { e: "💬", k: "speech chat message" },
        { e: "📌", k: "pin tack mark" }, { e: "💎", k: "gem diamond flagship" }
    ]

    readonly property var webPrefixes: ({
        "g ": { name: "Google Search", url: "https://www.google.com/search?q=", icon: "󰊭" },
        "gh ": { name: "GitHub Search", url: "https://github.com/search?q=", icon: "󰊤" },
        "aw ": { name: "Arch Wiki", url: "https://wiki.archlinux.org/index.php?search=", icon: "󰣇" },
        "yt ": { name: "YouTube Search", url: "https://www.youtube.com/results?search_query=", icon: "󰗃" },
        "ddg ": { name: "DuckDuckGo", url: "https://duckduckgo.com/?q=", icon: "󰇥" }
    })

    function fuzzyScore(text, needle) {
        if (!needle) return 1;
        const t = text.toLowerCase();
        const n = needle.toLowerCase();
        if (t === n) return 1000;
        if (t.startsWith(n)) return 600;
        const idx = t.indexOf(n);
        if (idx >= 0) return 350 - idx;
        let qi = 0, score = 0;
        for (let i = 0; i < t.length && qi < n.length; i++) {
            if (t[i] === n[qi]) { qi++; score += 15; }
        }
        return qi === n.length ? score : -1;
    }

    function tryEvalMath(raw) {
        const s = raw.startsWith("=") ? raw.slice(1).trim() : raw.trim();
        if (!s || !/^[0-9+\-*/().%\s^]+$/.test(s) || !/[+\-*/%^]/.test(s)) return null;
        try {
            const expr = s.replace(/\^/g, "**");
            const val = Function('"use strict"; return (' + expr + ')')();
            if (typeof val === "number" && isFinite(val)) {
                return Number.isInteger(val) ? String(val) : String(Math.round(val * 100000) / 100000);
            }
        } catch (e) {}
        return null;
    }

    readonly property var results: {
        const q = query.trim();
        const out = [];

        if (modeTab === "emoji" || q.startsWith(":")) {
            const eq = q.startsWith(":") ? q.slice(1).trim().toLowerCase() : q.toLowerCase();
            for (const item of emojis) {
                if (!eq || item.k.indexOf(eq) >= 0) {
                    out.push({ kind: "emoji", title: item.e + "  " + item.k.split(" ")[0], subtitle: "Press Enter to copy " + item.e, emoji: item.e });
                }
            }
            return out;
        }

        if (modeTab === "wallpapers") return [];

        // 1. Shell runner (`>command`)
        if (q.startsWith(">")) {
            const cmd = q.slice(1).trim();
            out.push({ kind: "shell", title: cmd || "Run shell command...", subtitle: "Execute via Hyprland", cmd: cmd, icon: "󰆍" });
            return out;
        }

        // 2. Web search shortcuts
        for (const pfx in webPrefixes) {
            if (query.toLowerCase().startsWith(pfx)) {
                const rest = query.slice(pfx.length).trim();
                const cfg = webPrefixes[pfx];
                out.push({ kind: "web", title: cfg.name + ": " + (rest || "..."), subtitle: cfg.url + rest, url: cfg.url + encodeURIComponent(rest), icon: cfg.icon });
            }
        }

        // 3. Inline Math Calculator
        const calc = tryEvalMath(q);
        if (calc !== null) {
            out.push({ kind: "calc", title: "= " + calc, subtitle: "Press Enter to copy result to clipboard", value: calc, icon: "󰪚" });
        }

        // 4. Fuzzy Frequency-Ranked Desktop Applications
        const apps = DesktopEntries.applications.values || [];
        const scored = [];
        for (let i = 0; i < apps.length; i++) {
            const app = apps[i];
            if (!app || app.noDisplay) continue;
            const name = app.name || "";
            const desc = app.genericName || app.comment || "";
            const s1 = fuzzyScore(name, q);
            const s2 = q ? fuzzyScore(desc + " " + (app.id || ""), q) * 0.5 : 0;
            const best = Math.max(s1, s2);
            if (best < 0) continue;
            const freqBoost = (freqMap[app.id] || 0) * 45;
            scored.push({
                kind: "app",
                score: best + freqBoost,
                title: name,
                subtitle: desc || app.id,
                app: app,
                appId: app.id,
                iconName: app.icon || ""
            });
        }
        scored.sort((a, b) => b.score - a.score);
        return out.concat(scored.slice(0, 32));
    }

    function activateItem(item) {
        if (!item) return;
        if (item.kind === "app" && item.app) {
            const nextMap = Object.assign({}, freqMap);
            nextMap[item.appId] = (nextMap[item.appId] || 0) + 1;
            freqMap = nextMap;
            saveFreqProc.exec(["python3", "-c",
                "import pathlib,sys; p=pathlib.Path.home()/'.cache/aether-shell/app-freq.json'; p.parent.mkdir(parents=True,exist_ok=True); p.write_text(sys.argv[1])",
                JSON.stringify(nextMap)]);
            item.app.execute();
        } else if (item.kind === "calc") {
            copyProc.exec(["wl-copy", item.value]);
            ShellState.showOsd("mode", "Copied: " + item.value, 100);
        } else if (item.kind === "emoji") {
            copyProc.exec(["wl-copy", item.emoji]);
            ShellState.showOsd("mode", "Copied " + item.emoji, 100);
        } else if (item.kind === "shell" && item.cmd) {
            runProc.exec(["setsid", "-f", "bash", "-lc", item.cmd]);
        } else if (item.kind === "web" && item.url) {
            runProc.exec(["setsid", "-f", "xdg-open", item.url]);
        }
        ShellState.closeAll();
    }

    function initOpen() {
        query = "";
        searchInput.text = "";
        selectedIndex = 0;
        modeTab = "apps";
        loadFreqProc.running = true;
        searchInput.forceActiveFocus();
    }

    onIsOpenChanged: if (isOpen) initOpen()
    Component.onCompleted: if (isOpen) initOpen()

    onModeTabChanged: {
        selectedIndex = 0;
        if (modeTab === "wallpapers" && wallpapers.length === 0) {
            wpProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "wallpapers", Config.wallpaperDir]);
        }
    }

    MouseArea { anchors.fill: parent; onClicked: ShellState.closeAll() }

    GlassSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.isOpen ? 104 : 60
        width: 680
        height: 510
        radius: Theme.radiusLg
        surfaceOpacity: 0.93
        accentRim: Theme.alpha(Theme.primary, 0.40)

        opacity: root.isOpen ? 1 : 0
        Behavior on y { enabled: Theme.animate; NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 0.5 } }
        Behavior on opacity { enabled: Theme.animate; NumberAnimation { duration: 160 } }

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Search Input Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                radius: Theme.radiusMd
                color: Theme.alpha(Theme.surfaceLow, 0.85)
                border.width: 1.5; border.color: Theme.primary

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 12; spacing: 10
                    Text { text: "󰍉"; font.family: Config.fontIcons; font.pixelSize: 18; color: Theme.primary }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.fgSurface
                        font.family: Config.fontSans; font.pixelSize: 16; font.weight: Font.Medium
                        selectionColor: Theme.primary; selectedTextColor: Theme.fgPrimary
                        onTextChanged: { root.query = text; root.selectedIndex = 0; }
                        Keys.onEscapePressed: ShellState.closeAll()
                        Keys.onDownPressed: root.selectedIndex = Math.min(Math.max(0, root.results.length - 1), root.selectedIndex + 1)
                        Keys.onUpPressed: root.selectedIndex = Math.max(0, root.selectedIndex - 1)
                        Keys.onReturnPressed: root.activateItem(root.results[root.selectedIndex])
                        Keys.onTabPressed: {
                            root.modeTab = root.modeTab === "apps" ? "emoji" : (root.modeTab === "emoji" ? "wallpapers" : "apps");
                        }
                    }

                    Text {
                        visible: searchInput.text !== ""
                        text: "󰅖"; font.family: Config.fontIcons; font.pixelSize: 15; color: Theme.fgMuted
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: searchInput.text = "" }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 42
                    visible: searchInput.text === ""
                    text: "Search apps, math (=2*3.14), >cmd, :emoji, g/gh/aw web..."
                    font.family: Config.fontSans; font.pixelSize: 14; color: Theme.fgMuted
                }
            }

            // Mode Tabs
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                PillButton { icon: "󰀻"; text: "Apps & Calc"; compact: true; minTouchHeight: 30; active: root.modeTab === "apps"; onClicked: root.modeTab = "apps" }
                PillButton { icon: "󰞅"; text: "Emoji"; compact: true; minTouchHeight: 30; active: root.modeTab === "emoji"; onClicked: root.modeTab = "emoji" }
                PillButton { icon: "󰸉"; text: "Wallpapers"; compact: true; minTouchHeight: 30; active: root.modeTab === "wallpapers"; onClicked: root.modeTab = "wallpapers" }
                Item { Layout.fillWidth: true }
                Text { text: "Tab to switch · Esc to close"; font.family: Config.fontMono; font.pixelSize: 10; color: Theme.fgMuted }
            }

            // Results List (Apps / Calc / Shell / Web / Emoji)
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.modeTab !== "wallpapers"
                clip: true
                spacing: 4
                model: root.results
                currentIndex: root.selectedIndex

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 52
                    radius: Theme.radiusSm
                    readonly property bool selected: index === root.selectedIndex
                    color: selected ? Theme.alpha(Theme.primary, 0.22) : (rm.containsMouse ? Theme.alpha(Theme.surfaceHigh, 0.65) : "transparent")
                    border.width: selected ? 1 : 0
                    border.color: Theme.alpha(Theme.primary, 0.65)

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 12

                        Loader {
                            sourceComponent: modelData.kind === "app" ? appIconComp : glyphComp
                            property var itemData: modelData
                        }

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text {
                                Layout.fillWidth: true; text: modelData.title
                                font.family: Config.fontSans; font.pixelSize: 14; font.weight: Font.DemiBold
                                color: Theme.fgSurface; elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true; text: modelData.subtitle
                                font.family: Config.fontSans; font.pixelSize: 11
                                color: Theme.fgMuted; elide: Text.ElideRight
                            }
                        }

                        Text {
                            visible: selected
                            text: "↵"; font.family: Config.fontMono; font.pixelSize: 14; font.weight: Font.Bold; color: Theme.primary
                        }
                    }

                    MouseArea {
                        id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = index
                        onClicked: root.activateItem(modelData)
                    }
                }
            }

            // Inline Wallpaper Switcher Grid Tab
            GridView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.modeTab === "wallpapers"
                clip: true
                cellWidth: 158; cellHeight: 108
                model: {
                    const q = root.query.trim().toLowerCase();
                    if (!q) return root.wallpapers.slice(0, 60);
                    return root.wallpapers.filter(w => w.name.toLowerCase().indexOf(q) >= 0).slice(0, 60);
                }
                delegate: Item {
                    required property var modelData
                    width: 152; height: 102
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 3; radius: Theme.radiusSm; clip: true
                        color: Theme.surfaceLow; border.width: modelData.path === Config.wallpaperCurrent ? 2 : 1
                        border.color: modelData.path === Config.wallpaperCurrent ? Theme.primary : Theme.glassBorder
                        Image {
                            anchors.fill: parent
                            source: modelData.thumb ? ("file://" + modelData.thumb) : ""
                            sourceSize: Qt.size(300, 200)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 22; color: Theme.alpha("#000000", 0.55)
                            Text {
                                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                verticalAlignment: Text.AlignVCenter
                                text: modelData.name; font.family: Config.fontSans; font.pixelSize: 10; color: "#ffffff"; elide: Text.ElideRight
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Theme.applyTheme("wallpaper", modelData.path);
                                ShellState.closeAll();
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: appIconComp
        AppIcon { size: 30; appId: itemData.appId; iconName: itemData.iconName }
    }
    Component {
        id: glyphComp
        Rectangle {
            width: 30; height: 30; radius: Theme.radiusSm; color: Theme.primaryContainer
            Text {
                anchors.centerIn: parent
                text: itemData.emoji || itemData.icon || "󰍉"
                font.family: itemData.emoji ? Config.fontSans : Config.fontIcons
                font.pixelSize: 16; color: Theme.fgPrimaryContainer
            }
        }
    }

    Process {
        id: loadFreqProc
        command: ["sh", "-c", "cat ~/.cache/aether-shell/app-freq.json 2>/dev/null || echo '{}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.freqMap = JSON.parse(text) || {}; } catch (e) {}
            }
        }
    }
    Process { id: saveFreqProc }
    Process { id: copyProc }
    Process { id: runProc }
    Process {
        id: wpProc
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.wallpapers = JSON.parse(text) || []; } catch (e) {}
            }
        }
    }
}
