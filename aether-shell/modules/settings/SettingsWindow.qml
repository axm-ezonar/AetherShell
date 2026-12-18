import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../core"
import "../../components"

// Live GUI Settings App (SUPER+,)
// - Appearance Profiles & Theme/Matugen Studio
// - Drag-to-Reorder Bar & Module Editor + Hex/RGB/HSL Per-Module Accent Picker
// - Visual Lockscreen Layout Editor with Live Scaled Preview
// - Plugins, Dock, Wallpaper & Wellbeing Controls
// - Versioned Preset Snapshots, Export/Import & 1-Click Rollback
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "settings"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    property string activeTab: "appearance" // appearance | bar | lockscreen | plugins | presets
    property string selectedModule: "workspaces"
    property int dragModIdx: -1
    property string dragModSide: ""
    property var snapshots: []

    // Hex/RGB/HSL Picker State for selected bar module
    property int pickR: 146
    property int pickG: 214
    property int pickB: 158
    property int pickH: 130
    property int pickS: 46
    property int pickL: 71
    property string pickHex: ""
    property string colorInputMode: "rgb" // rgb | hsl | hex

    readonly property var moduleLabels: ({
        launcher: "Launcher Crest",
        workspaces: "Workspaces",
        active_window: "Active Window",
        dynamic_island: "Dynamic Island",
        telemetry: "CPU/RAM/Temp",
        wellbeing: "Wellbeing Ring",
        tray: "System Tray",
        audio: "Audio Volume",
        network: "Wi-Fi & BT",
        battery: "Battery",
        clock: "Clock & Date",
        control_btn: "Control Center"
    })

    function loadPickerForModule(modId) {
        selectedModule = modId;
        const cur = (Config.barModuleAccents && Config.barModuleAccents[modId]) || "";
        pickHex = cur;
        const c = cur ? Qt.color(cur) : Theme.primary;
        pickR = Math.round(c.r * 255);
        pickG = Math.round(c.g * 255);
        pickB = Math.round(c.b * 255);
        syncHslFromRgb();
    }

    function toHex2(v) {
        const s = Math.max(0, Math.min(255, Math.round(v))).toString(16);
        return s.length < 2 ? "0" + s : s;
    }

    function syncHslFromRgb() {
        const r = pickR / 255.0, g = pickG / 255.0, b = pickB / 255.0;
        const max = Math.max(r, g, b), min = Math.min(r, g, b);
        let h = 0, s = 0;
        const l = (max + min) / 2.0;
        if (max !== min) {
            const d = max - min;
            s = l > 0.5 ? d / (2.0 - max - min) : d / (max + min);
            if (max === r) h = (g - b) / d + (g < b ? 6 : 0);
            else if (max === g) h = (b - r) / d + 2;
            else h = (r - g) / d + 4;
            h *= 60;
        }
        pickH = Math.round(h);
        pickS = Math.round(s * 100);
        pickL = Math.round(l * 100);
        pickHex = "#" + toHex2(pickR) + toHex2(pickG) + toHex2(pickB);
    }

    function syncRgbFromHsl() {
        const h = pickH / 360.0, s = pickS / 100.0, l = pickL / 100.0;
        function hue2rgb(p, q, t) {
            if (t < 0) t += 1;
            if (t > 1) t -= 1;
            if (t < 1/6) return p + (q - p) * 6 * t;
            if (t < 1/2) return q;
            if (t < 2/3) return p + (q - p) * (2/3 - t) * 6;
            return p;
        }
        let r, g, b;
        if (s === 0) { r = g = b = l; }
        else {
            const q = l < 0.5 ? l * (1 + s) : l + s - l * s;
            const p = 2 * l - q;
            r = hue2rgb(p, q, h + 1/3);
            g = hue2rgb(p, q, h);
            b = hue2rgb(p, q, h - 1/3);
        }
        pickR = Math.round(r * 255);
        pickG = Math.round(g * 255);
        pickB = Math.round(b * 255);
        pickHex = "#" + toHex2(pickR) + toHex2(pickG) + toHex2(pickB);
    }

    function applySelectedAccent(hexStr) {
        pickHex = hexStr;
        Config.setValue("bar.module_accents." + selectedModule, hexStr);
    }

    function moveBarModule(side, fromIdx, toIdx) {
        const key = side === "left" ? "bar.modules_left" : "bar.modules_right";
        const arr = (side === "left" ? Config.barModulesLeft : Config.barModulesRight).slice();
        if (fromIdx < 0 || toIdx < 0 || fromIdx >= arr.length || toIdx >= arr.length || fromIdx === toIdx) return;
        const item = arr.splice(fromIdx, 1)[0];
        arr.splice(toIdx, 0, item);
        Config.setValue(key, arr);
    }

    function toggleModuleVisibility(modId) {
        const arr = (Config.barHiddenModules || []).slice();
        const idx = arr.indexOf(modId);
        if (idx >= 0) arr.splice(idx, 1);
        else arr.push(modId);
        Config.setValue("bar.hidden_modules", arr);
    }

    function refreshSnapshots() {
        snapListProc.running = true;
    }

    onIsOpenChanged: if (isOpen) { loadPickerForModule(selectedModule); refreshSnapshots(); }
    Component.onCompleted: if (isOpen) { loadPickerForModule(selectedModule); refreshSnapshots(); }

    Item {
        anchors.fill: parent
        focus: root.isOpen
        Keys.onEscapePressed: ShellState.closeAll()
        MouseArea { anchors.fill: parent; onClicked: ShellState.closeAll() }
    }

    GlassSurface {
        anchors.centerIn: parent
        width: Math.min(parent.width - 72, 1020)
        height: Math.min(parent.height - 96, 670)
        radius: Theme.radiusLg
        surfaceOpacity: 0.94
        accentRim: Theme.alpha(Theme.primary, 0.38)

        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 16

            // LEFT NAVIGATION SIDEBAR
            GlassSurface {
                Layout.preferredWidth: 204
                Layout.fillHeight: true
                elevated: true
                surfaceOpacity: 0.65

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Text { text: "󰒓"; font.family: Config.fontIcons; font.pixelSize: 22; color: Theme.primary }
                        ColumnLayout {
                            spacing: 0
                            Text { text: "AetherShell"; font.family: Config.fontSans; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.fgSurface }
                            Text { text: "Live Studio"; font.family: Config.fontMono; font.pixelSize: 10; color: Theme.fgMuted }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.glassBorder }

                    PillButton { Layout.fillWidth: true; icon: "󰏘"; text: "Appearance"; active: root.activeTab === "appearance"; onClicked: root.activeTab = "appearance" }
                    PillButton { Layout.fillWidth: true; icon: "󰕮"; text: "Bar Editor"; active: root.activeTab === "bar"; onClicked: root.activeTab = "bar" }
                    PillButton { Layout.fillWidth: true; icon: "󰌾"; text: "Lockscreen"; active: root.activeTab === "lockscreen"; onClicked: root.activeTab = "lockscreen" }
                    PillButton { Layout.fillWidth: true; icon: "󰐱"; text: "Plugins & Dock"; active: root.activeTab === "plugins"; onClicked: root.activeTab = "plugins" }
                    PillButton { Layout.fillWidth: true; icon: "󰁯"; text: "Presets & Backup"; active: root.activeTab === "presets"; onClicked: { root.activeTab = "presets"; root.refreshSnapshots(); } }

                    Item { Layout.fillHeight: true }

                    PillButton { Layout.fillWidth: true; icon: "󰌌"; text: "Keybinds"; compact: true; onClicked: ShellState.openPanel("keybinds") }
                    PillButton { Layout.fillWidth: true; icon: "󰅖"; text: "Close"; compact: true; onClicked: ShellState.closeAll() }
                }
            }

            // RIGHT CONTENT AREA
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // =============================================================
                // TAB 1: APPEARANCE & MATUGEN STUDIO
                // =============================================================
                Flickable {
                    anchors.fill: parent
                    visible: root.activeTab === "appearance"
                    clip: true
                    contentHeight: appCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: appCol
                        width: parent.width - 8
                        spacing: 14

                        Text { text: "Appearance Profiles & Dynamic Theme"; font.family: Config.fontSans; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.fgSurface }

                        // Visual Profiles
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            PillButton { Layout.fillWidth: true; icon: "󰚀"; text: "Liquid Glass"; active: Config.profile === "liquid-glass"; onClicked: Config.setValue("general.profile", "liquid-glass") }
                            PillButton { Layout.fillWidth: true; icon: "󰏘"; text: "Material 3 Expressive"; active: Config.profile === "material3"; onClicked: Config.setValue("general.profile", "material3") }
                            PillButton { Layout.fillWidth: true; icon: "󰨇"; text: "Monolith Minimal"; active: Config.profile === "monolith"; onClicked: Config.setValue("general.profile", "monolith") }
                        }

                        // Dark / Light + Theme Source
                        GlassSurface {
                            Layout.fillWidth: true; implicitHeight: thCol.implicitHeight + 24; elevated: true; surfaceOpacity: 0.62
                            ColumnLayout {
                                id: thCol; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 } spacing: 10
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Color Palette Engine"; font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.fgSurface }
                                    Item { Layout.fillWidth: true }
                                    PillButton { icon: "󰖔"; text: "Dark"; compact: true; minTouchHeight: 28; active: Theme.isDark; onClicked: Theme.applyTheme("dark") }
                                    PillButton { icon: "󰖙"; text: "Light"; compact: true; minTouchHeight: 28; active: !Theme.isDark; onClicked: Theme.applyTheme("light") }
                                }
                                Flow {
                                    Layout.fillWidth: true; spacing: 6
                                    Repeater {
                                        model: [
                                            { id: "wallpaper", label: "Matugen (Wallpaper)" },
                                            { id: "catppuccin", label: "Catppuccin" },
                                            { id: "nord", label: "Nord" },
                                            { id: "rose-pine", label: "Rosé Pine" },
                                            { id: "monolith", label: "Monolith HC" }
                                        ]
                                        delegate: PillButton {
                                            required property var modelData
                                            text: modelData.label; compact: true; minTouchHeight: 30
                                            active: Theme.source === modelData.id
                                            onClicked: Theme.applyTheme(modelData.id)
                                        }
                                    }
                                }
                                Text { text: "Matugen Scheme Algorithm"; font.family: Config.fontSans; font.pixelSize: 11; color: Theme.fgMuted }
                                Flow {
                                    Layout.fillWidth: true; spacing: 6
                                    Repeater {
                                        model: ["scheme-expressive", "scheme-tonal-spot", "scheme-vibrant", "scheme-fidelity", "scheme-content", "scheme-neutral", "scheme-monochrome"]
                                        delegate: PillButton {
                                            required property string modelData
                                            text: modelData.replace("scheme-", ""); compact: true; minTouchHeight: 26
                                            active: Config.matugenScheme === modelData
                                            onClicked: Theme.applyTheme("scheme", modelData)
                                        }
                                    }
                                }
                                // Active Material 3 Token Swatches
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Repeater {
                                        model: [
                                            { n: "Primary", c: Theme.primary },
                                            { n: "Secondary", c: Theme.secondary },
                                            { n: "Tertiary", c: Theme.tertiary },
                                            { n: "Surface", c: Theme.surfaceContainer },
                                            { n: "Error", c: Theme.error }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true; Layout.preferredHeight: 30; radius: Theme.radiusSm
                                            color: modelData.c; border.width: 1; border.color: Theme.glassBorder
                                            Text { anchors.centerIn: parent; text: modelData.n; font.family: Config.fontMono; font.pixelSize: 10; font.weight: Font.Bold; color: Theme.fgPrimary }
                                        }
                                    }
                                }
                            }
                        }

                        // Geometry & Glass Sliders
                        GlassSurface {
                            Layout.fillWidth: true; implicitHeight: geoCol.implicitHeight + 24; elevated: true; surfaceOpacity: 0.62
                            ColumnLayout {
                                id: geoCol; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 } spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    Text { Layout.preferredWidth: 165; text: "Corner Rounding (Hypr Sync)"; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgSurface }
                                    SmoothSlider { Layout.fillWidth: true; from: 0; to: 24; value: Config.rounding; liveUpdate: false; onReleasedValue: v => Config.setValue("general.rounding", Math.round(v)) }
                                    Text { Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight; text: Config.rounding + "px"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.primary }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    Text { Layout.preferredWidth: 165; text: "Liquid Glass Opacity"; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgSurface }
                                    SmoothSlider { Layout.fillWidth: true; from: 0.35; to: 0.98; value: Config.glassOpacity; liveUpdate: false; onReleasedValue: v => Config.setValue("theme.glass_opacity", Math.round(v * 100) / 100) }
                                    Text { Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight; text: Math.round(Config.glassOpacity * 100) + "%"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.primary }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    Text { Layout.preferredWidth: 165; text: "Luminous Border Intensity"; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgSurface }
                                    SmoothSlider { Layout.fillWidth: true; from: 0.05; to: 0.60; value: Config.borderOpacity; liveUpdate: false; onReleasedValue: v => Config.setValue("theme.border_opacity", Math.round(v * 100) / 100) }
                                    Text { Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight; text: Math.round(Config.borderOpacity * 100) + "%"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.primary }
                                }

                                Flow {
                                    Layout.fillWidth: true; spacing: 8
                                    PillButton { text: "Floating Bar"; active: Config.barFloating; compact: true; onClicked: Config.setValue("bar.floating", !Config.barFloating) }
                                    PillButton { text: "Bar Auto-Hide"; active: Config.barAutohide; compact: true; onClicked: Config.setValue("bar.autohide", !Config.barAutohide) }
                                    PillButton { text: "Animations"; active: Config.animationsEnabled; compact: true; onClicked: Config.setValue("general.animations_enabled", !Config.animationsEnabled) }
                                    PillButton { text: "Touch Ergonomics"; active: Config.touchMode; compact: true; onClicked: Config.setValue("general.touch_mode", !Config.touchMode) }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // TAB 2: DRAG-TO-REORDER BAR EDITOR + HEX/RGB/HSL ACCENT PICKER
                // =============================================================
                Flickable {
                    anchors.fill: parent
                    visible: root.activeTab === "bar"
                    clip: true
                    contentHeight: barCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: barCol
                        width: parent.width - 8
                        spacing: 14

                        Text { text: "Bar Module Layout & Per-Module Accent Studio"; font.family: Config.fontSans; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.fgSurface }
                        Text { text: "Drag chips onto each other (or tap ◀ ▶) to reorder live. Tap any module to edit its custom Hex / RGB / HSL accent color or toggle visibility."; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgMuted; wrapMode: Text.WordWrap; Layout.fillWidth: true }

                        // LEFT ZONE EDITOR
                        GlassSurface {
                            Layout.fillWidth: true; implicitHeight: leftZoneCol.implicitHeight + 22; elevated: true; surfaceOpacity: 0.62
                            ColumnLayout {
                                id: leftZoneCol; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 11 } spacing: 8
                                Text { text: "Left Bar Modules"; font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.primary }
                                Flow {
                                    Layout.fillWidth: true; spacing: 8
                                    Repeater {
                                        model: Config.barModulesLeft
                                        delegate: Rectangle {
                                            id: lChip
                                            required property string modelData
                                            required property int index
                                            readonly property bool shown: Config.isModuleVisible(modelData)
                                            readonly property bool sel: root.selectedModule === modelData
                                            implicitHeight: 38; implicitWidth: lRow.implicitWidth + 18; radius: Theme.radiusPill
                                            color: sel ? Theme.alpha(Theme.primary, 0.25) : Theme.alpha(Theme.surfaceLow, 0.8)
                                            border.width: sel ? 2 : 1
                                            border.color: sel ? Theme.primary : (lDrop.containsDrag ? Theme.tertiary : Theme.glassBorder)
                                            opacity: shown ? 1.0 : 0.48

                                            Drag.active: lDrag.drag.active
                                            Drag.keys: ["bar-left"]
                                            DropArea {
                                                id: lDrop; anchors.fill: parent; keys: ["bar-left"]
                                                onDropped: { if (root.dragModSide === "left") root.moveBarModule("left", root.dragModIdx, lChip.index); }
                                            }
                                            MouseArea {
                                                id: lDrag; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                drag.target: lGhost
                                                onPressed: { root.dragModSide = "left"; root.dragModIdx = lChip.index; }
                                                onClicked: root.loadPickerForModule(lChip.modelData)
                                            }
                                            Item { id: lGhost; width: 1; height: 1 }

                                            RowLayout {
                                                id: lRow; anchors.centerIn: parent; spacing: 6
                                                Rectangle { Layout.preferredWidth: 10; Layout.preferredHeight: 10; radius: 5; color: Config.moduleAccent(lChip.modelData, Theme.primary) }
                                                Text { text: root.moduleLabels[lChip.modelData] || lChip.modelData; font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.fgSurface }
                                                Text {
                                                    text: "◀"; font.pixelSize: 10; color: Theme.fgMuted
                                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.moveBarModule("left", lChip.index, lChip.index - 1) }
                                                }
                                                Text {
                                                    text: "▶"; font.pixelSize: 10; color: Theme.fgMuted
                                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.moveBarModule("left", lChip.index, lChip.index + 1) }
                                                }
                                                Text {
                                                    text: lChip.shown ? "󰈈" : "󰈉"; font.family: Config.fontIcons; font.pixelSize: 13; color: lChip.shown ? Theme.primary : Theme.error
                                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleModuleVisibility(lChip.modelData) }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // RIGHT ZONE EDITOR
                        GlassSurface {
                            Layout.fillWidth: true; implicitHeight: rightZoneCol.implicitHeight + 22; elevated: true; surfaceOpacity: 0.62
                            ColumnLayout {
                                id: rightZoneCol; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 11 } spacing: 8
                                Text { text: "Right Bar Modules"; font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.secondary }
                                Flow {
                                    Layout.fillWidth: true; spacing: 8
                                    Repeater {
                                        model: Config.barModulesRight
                                        delegate: Rectangle {
                                            id: rChip
                                            required property string modelData
                                            required property int index
                                            readonly property bool shown: Config.isModuleVisible(modelData)
                                            readonly property bool sel: root.selectedModule === modelData
                                            implicitHeight: 38; implicitWidth: rRow.implicitWidth + 18; radius: Theme.radiusPill
                                            color: sel ? Theme.alpha(Theme.primary, 0.25) : Theme.alpha(Theme.surfaceLow, 0.8)
                                            border.width: sel ? 2 : 1
                                            border.color: sel ? Theme.primary : (rDrop.containsDrag ? Theme.tertiary : Theme.glassBorder)
                                            opacity: shown ? 1.0 : 0.48

                                            Drag.active: rDrag.drag.active
                                            Drag.keys: ["bar-right"]
                                            DropArea {
                                                id: rDrop; anchors.fill: parent; keys: ["bar-right"]
                                                onDropped: { if (root.dragModSide === "right") root.moveBarModule("right", root.dragModIdx, rChip.index); }
                                            }
                                            MouseArea {
                                                id: rDrag; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                drag.target: rGhost
                                                onPressed: { root.dragModSide = "right"; root.dragModIdx = rChip.index; }
                                                onClicked: root.loadPickerForModule(rChip.modelData)
                                            }
                                            Item { id: rGhost; width: 1; height: 1 }

                                            RowLayout {
                                                id: rRow; anchors.centerIn: parent; spacing: 6
                                                Rectangle { Layout.preferredWidth: 10; Layout.preferredHeight: 10; radius: 5; color: Config.moduleAccent(rChip.modelData, Theme.primary) }
                                                Text { text: root.moduleLabels[rChip.modelData] || rChip.modelData; font.family: Config.fontSans; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.fgSurface }
                                                Text {
                                                    text: "◀"; font.pixelSize: 10; color: Theme.fgMuted
                                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.moveBarModule("right", rChip.index, rChip.index - 1) }
                                                }
                                                Text {
                                                    text: "▶"; font.pixelSize: 10; color: Theme.fgMuted
                                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.moveBarModule("right", rChip.index, rChip.index + 1) }
                                                }
                                                Text {
                                                    text: rChip.shown ? "󰈈" : "󰈉"; font.family: Config.fontIcons; font.pixelSize: 13; color: rChip.shown ? Theme.primary : Theme.error
                                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleModuleVisibility(rChip.modelData) }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // CENTER DYNAMIC ISLAND SHORTCUT + HEX/RGB/HSL ACCENT PICKER
                        GlassSurface {
                            Layout.fillWidth: true; implicitHeight: pickCol.implicitHeight + 24; elevated: true; surfaceOpacity: 0.65
                            ColumnLayout {
                                id: pickCol; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 } spacing: 10

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    Rectangle {
                                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 13
                                        color: root.pickHex || Theme.primary
                                        border.width: 2; border.color: "#ffffff"
                                    }
                                    Text {
                                        text: "Accent for: " + (root.moduleLabels[root.selectedModule] || root.selectedModule)
                                        font.family: Config.fontSans; font.pixelSize: 14; font.weight: Font.Bold; color: Theme.fgSurface
                                    }
                                    Item { Layout.fillWidth: true }
                                    PillButton { text: "Dynamic Island"; compact: true; minTouchHeight: 26; active: root.selectedModule === "dynamic_island"; onClicked: root.loadPickerForModule("dynamic_island") }
                                    PillButton { text: "RGB"; compact: true; minTouchHeight: 26; active: root.colorInputMode === "rgb"; onClicked: root.colorInputMode = "rgb" }
                                    PillButton { text: "HSL"; compact: true; minTouchHeight: 26; active: root.colorInputMode === "hsl"; onClicked: root.colorInputMode = "hsl" }
                                    PillButton { text: "Hex"; compact: true; minTouchHeight: 26; active: root.colorInputMode === "hex"; onClicked: root.colorInputMode = "hex" }
                                    PillButton { text: "Reset"; compact: true; minTouchHeight: 26; accent: Theme.error; onClicked: root.applySelectedAccent("") }
                                }

                                // RGB Sliders
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 6; visible: root.colorInputMode === "rgb"
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { Layout.preferredWidth: 32; text: "R"; font.family: Config.fontMono; color: "#f38ba8" }
                                        SmoothSlider { Layout.fillWidth: true; from: 0; to: 255; value: root.pickR; accent: "#f38ba8"; onMoved: v => { root.pickR = Math.round(v); root.syncHslFromRgb(); } onReleasedValue: root.applySelectedAccent(root.pickHex) }
                                        Text { Layout.preferredWidth: 36; text: String(root.pickR); font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { Layout.preferredWidth: 32; text: "G"; font.family: Config.fontMono; color: "#a6e3a1" }
                                        SmoothSlider { Layout.fillWidth: true; from: 0; to: 255; value: root.pickG; accent: "#a6e3a1"; onMoved: v => { root.pickG = Math.round(v); root.syncHslFromRgb(); } onReleasedValue: root.applySelectedAccent(root.pickHex) }
                                        Text { Layout.preferredWidth: 36; text: String(root.pickG); font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { Layout.preferredWidth: 32; text: "B"; font.family: Config.fontMono; color: "#89b4fa" }
                                        SmoothSlider { Layout.fillWidth: true; from: 0; to: 255; value: root.pickB; accent: "#89b4fa"; onMoved: v => { root.pickB = Math.round(v); root.syncHslFromRgb(); } onReleasedValue: root.applySelectedAccent(root.pickHex) }
                                        Text { Layout.preferredWidth: 36; text: String(root.pickB); font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface }
                                    }
                                }

                                // HSL Sliders
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 6; visible: root.colorInputMode === "hsl"
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { Layout.preferredWidth: 32; text: "H"; font.family: Config.fontMono; color: Theme.primary }
                                        SmoothSlider { Layout.fillWidth: true; from: 0; to: 360; value: root.pickH; onMoved: v => { root.pickH = Math.round(v); root.syncRgbFromHsl(); } onReleasedValue: root.applySelectedAccent(root.pickHex) }
                                        Text { Layout.preferredWidth: 36; text: root.pickH + "°"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { Layout.preferredWidth: 32; text: "S"; font.family: Config.fontMono; color: Theme.secondary }
                                        SmoothSlider { Layout.fillWidth: true; from: 0; to: 100; value: root.pickS; onMoved: v => { root.pickS = Math.round(v); root.syncRgbFromHsl(); } onReleasedValue: root.applySelectedAccent(root.pickHex) }
                                        Text { Layout.preferredWidth: 36; text: root.pickS + "%"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { Layout.preferredWidth: 32; text: "L"; font.family: Config.fontMono; color: Theme.tertiary }
                                        SmoothSlider { Layout.fillWidth: true; from: 10; to: 92; value: root.pickL; onMoved: v => { root.pickL = Math.round(v); root.syncRgbFromHsl(); } onReleasedValue: root.applySelectedAccent(root.pickHex) }
                                        Text { Layout.preferredWidth: 36; text: root.pickL + "%"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgSurface }
                                    }
                                }

                                // Direct Hex Input
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8; visible: root.colorInputMode === "hex"
                                    Rectangle {
                                        Layout.preferredWidth: 160; Layout.preferredHeight: 36; radius: Theme.radiusSm
                                        color: Theme.surfaceLow; border.width: 1; border.color: Theme.primary
                                        TextInput {
                                            id: hexField; anchors.fill: parent; anchors.margins: 8
                                            text: root.pickHex || "#92d69e"
                                            color: Theme.fgSurface; font.family: Config.fontMono; font.pixelSize: 13
                                            onAccepted: {
                                                if (/^#[0-9a-fA-F]{6}$/.test(text.trim())) root.applySelectedAccent(text.trim());
                                            }
                                        }
                                    }
                                    PillButton {
                                        text: "Apply Hex"; active: true; compact: true
                                        onClicked: {
                                            if (/^#[0-9a-fA-F]{6}$/.test(hexField.text.trim())) root.applySelectedAccent(hexField.text.trim());
                                        }
                                    }
                                    Text { text: "Active: " + (root.pickHex || "Theme Default"); font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgMuted }
                                }

                                // Curated Swatches
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 8
                                    Repeater {
                                        model: ["#92d69e", "#89b4fa", "#cba6f7", "#f5c2e7", "#f9e2af", "#fab387", "#f38ba8", "#94e2d5", "#ebbcba", "#88c0d0"]
                                        delegate: Rectangle {
                                            required property string modelData
                                            Layout.preferredWidth: 26; Layout.preferredHeight: 26; radius: 13
                                            color: modelData
                                            border.width: root.pickHex.toLowerCase() === modelData ? 2.5 : 1
                                            border.color: "#ffffff"
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.applySelectedAccent(modelData);
                                                    root.loadPickerForModule(root.selectedModule);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // TAB 3: VISUAL LOCKSCREEN LAYOUT EDITOR (LIVE SCALED PREVIEW!)
                // =============================================================
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.activeTab === "lockscreen"
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Visual Lockscreen Layout Editor"; font.family: Config.fontSans; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.fgSurface }
                        Item { Layout.fillWidth: true }
                        PillButton { icon: "󰌾"; text: "Test Lock Now"; compact: true; onClicked: { ShellState.closeAll(); ShellState.screenLocked = true; } }
                    }

                    // Live Scaled 16:9 Lockscreen Preview Stage
                    Rectangle {
                        id: previewStage
                        Layout.fillWidth: true
                        Layout.preferredHeight: 290
                        radius: Theme.radiusMd; clip: true
                        color: Theme.surfaceLowest
                        border.width: 1.5; border.color: Theme.primary

                        Image {
                            anchors.fill: parent
                            source: Config.wallpaperCurrent ? ("file://" + Config.wallpaperCurrent) : ""
                            fillMode: Image.PreserveAspectCrop
                            opacity: Math.max(0.28, 1.0 - (Config.lockscreen.blur_radius || 48) / 96.0)
                        }
                        Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.42) }

                        // Preview Clock/Date/Weather Block (mirrors LockScreen.qml live!)
                        ColumnLayout {
                            readonly property string al: Config.lockscreen.clock_align || "center"
                            y: Math.round(parent.height * (Config.lockscreen.clock_y_ratio !== undefined ? Config.lockscreen.clock_y_ratio : 0.26))
                            x: al === "left" ? 24 : (al === "right" ? parent.width - width - 24 : Math.round((parent.width - width) / 2))
                            spacing: 2

                            Text {
                                visible: Config.lockscreen.show_clock !== false
                                Layout.alignment: parent.al === "left" ? Qt.AlignLeft : (parent.al === "right" ? Qt.AlignRight : Qt.AlignHCenter)
                                text: Qt.formatTime(new Date(), Config.lockscreen.clock_format || "HH:mm")
                                font.family: Config.fontSans
                                font.pixelSize: Math.round((Config.lockscreen.clock_size || 86) * 0.44)
                                font.weight: Font.Bold; color: "#ffffff"
                            }
                            Text {
                                visible: Config.lockscreen.show_date !== false
                                Layout.alignment: parent.al === "left" ? Qt.AlignLeft : (parent.al === "right" ? Qt.AlignRight : Qt.AlignHCenter)
                                text: SystemService.fullDateStr
                                font.family: Config.fontSans; font.pixelSize: 10; color: Qt.rgba(1, 1, 1, 0.85)
                            }
                            Rectangle {
                                visible: Config.lockscreen.show_weather !== false
                                Layout.alignment: parent.al === "left" ? Qt.AlignLeft : (parent.al === "right" ? Qt.AlignRight : Qt.AlignHCenter)
                                Layout.topMargin: 4
                                implicitWidth: 120; implicitHeight: 18; radius: 9
                                color: Qt.rgba(0, 0, 0, 0.45)
                                Text { anchors.centerIn: parent; text: (SystemService.weather.icon || "󰖕") + " " + (SystemService.weather.temp || 20) + "°C Weather"; font.family: Config.fontSans; font.pixelSize: 9; color: "#ffffff" }
                            }
                        }

                        // Preview Media + Auth Card
                        ColumnLayout {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                            spacing: 6
                            Rectangle {
                                visible: Config.lockscreen.show_media !== false
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 160; Layout.preferredHeight: 24; radius: 8
                                color: Qt.rgba(0, 0, 0, 0.55); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2)
                                Text { anchors.centerIn: parent; text: "󰝚  Media Controls"; font.family: Config.fontSans; font.pixelSize: 9; color: "#ffffff" }
                            }
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 170; Layout.preferredHeight: 30; radius: 15
                                color: Qt.rgba(0, 0, 0, 0.65); border.width: 1; border.color: Theme.primary
                                Text {
                                    anchors.centerIn: parent
                                    text: (Config.lockscreen.show_fprint !== false ? "󰈷  " : "") + "••••••••"
                                    font.family: Config.fontIcons; font.pixelSize: 11; color: "#ffffff"
                                }
                            }
                        }
                    }

                    // Lockscreen Layout Controls
                    GlassSurface {
                        Layout.fillWidth: true; Layout.fillHeight: true; elevated: true; surfaceOpacity: 0.62
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 10

                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Text { text: "Clock Alignment:"; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgSurface }
                                PillButton { text: "Left"; compact: true; minTouchHeight: 28; active: Config.lockscreen.clock_align === "left"; onClicked: Config.setValue("lockscreen.clock_align", "left") }
                                PillButton { text: "Center"; compact: true; minTouchHeight: 28; active: Config.lockscreen.clock_align === "center"; onClicked: Config.setValue("lockscreen.clock_align", "center") }
                                PillButton { text: "Right"; compact: true; minTouchHeight: 28; active: Config.lockscreen.clock_align === "right"; onClicked: Config.setValue("lockscreen.clock_align", "right") }
                                Item { Layout.fillWidth: true }
                                PillButton { text: "24h"; compact: true; minTouchHeight: 28; active: Config.lockscreen.clock_format === "HH:mm"; onClicked: Config.setValue("lockscreen.clock_format", "HH:mm") }
                                PillButton { text: "12h"; compact: true; minTouchHeight: 28; active: Config.lockscreen.clock_format === "hh:mm AP"; onClicked: Config.setValue("lockscreen.clock_format", "hh:mm AP") }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Text { Layout.preferredWidth: 130; text: "Vertical Position"; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgSurface }
                                SmoothSlider { Layout.fillWidth: true; from: 0.08; to: 0.48; value: Config.lockscreen.clock_y_ratio || 0.26; liveUpdate: false; onReleasedValue: v => Config.setValue("lockscreen.clock_y_ratio", Math.round(v * 100) / 100) }
                                Text { Layout.preferredWidth: 38; text: Math.round((Config.lockscreen.clock_y_ratio || 0.26) * 100) + "%"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.primary }
                            }

                            RowLayout {
                                Layout.fillWidth: true; spacing: 10
                                Text { Layout.preferredWidth: 130; text: "Clock Size / Blur"; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgSurface }
                                SmoothSlider { Layout.fillWidth: true; from: 48; to: 124; value: Config.lockscreen.clock_size || 86; liveUpdate: false; onReleasedValue: v => Config.setValue("lockscreen.clock_size", Math.round(v)) }
                                SmoothSlider { Layout.fillWidth: true; from: 0; to: 64; value: Config.lockscreen.blur_radius || 48; accent: Theme.secondary; liveUpdate: false; onReleasedValue: v => Config.setValue("lockscreen.blur_radius", Math.round(v)) }
                            }

                            Flow {
                                Layout.fillWidth: true; spacing: 8
                                PillButton { text: "Clock"; active: Config.lockscreen.show_clock !== false; compact: true; onClicked: Config.setValue("lockscreen.show_clock", !(Config.lockscreen.show_clock !== false)) }
                                PillButton { text: "Date"; active: Config.lockscreen.show_date !== false; compact: true; onClicked: Config.setValue("lockscreen.show_date", !(Config.lockscreen.show_date !== false)) }
                                PillButton { text: "Weather"; active: Config.lockscreen.show_weather !== false; compact: true; onClicked: Config.setValue("lockscreen.show_weather", !(Config.lockscreen.show_weather !== false)) }
                                PillButton { text: "Media"; active: Config.lockscreen.show_media !== false; compact: true; onClicked: Config.setValue("lockscreen.show_media", !(Config.lockscreen.show_media !== false)) }
                                PillButton { text: "Fingerprint (fprintd)"; active: Config.lockscreen.show_fprint !== false; compact: true; onClicked: Config.setValue("lockscreen.show_fprint", !(Config.lockscreen.show_fprint !== false)) }
                            }
                        }
                    }
                }

                // =============================================================
                // TAB 4: PLUGINS, DOCK & HARDWARE OPTIMIZATION
                // =============================================================
                Flickable {
                    anchors.fill: parent
                    visible: root.activeTab === "plugins"
                    clip: true
                    contentHeight: plCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: plCol
                        width: parent.width - 8
                        spacing: 14

                        Text { text: "Modular Plugins, Floating Dock & Power Hygiene"; font.family: Config.fontSans; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.fgSurface }

                        GlassSurface {
                            Layout.fillWidth: true; implicitHeight: plGrid.implicitHeight + 28; elevated: true; surfaceOpacity: 0.62
                            GridLayout {
                                id: plGrid; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                                columns: 2; columnSpacing: 10; rowSpacing: 8
                                Repeater {
                                    model: [
                                        { id: "visualizer", label: "PipeWire Audio Visualizer" },
                                        { id: "screentime", label: "Wellbeing Screen-Time Ring" },
                                        { id: "weather", label: "Open-Meteo Weather" },
                                        { id: "clipboard", label: "Rich Clipboard History" },
                                        { id: "dock", label: "Floating Auto-Hide Dock" },
                                        { id: "notifications", label: "Notification Toasts" },
                                        { id: "osd", label: "Animated OSD Pills" },
                                        { id: "touch_gestures", label: "Touch Edge Swipe Gestures" }
                                    ]
                                    delegate: PillButton {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        icon: Config.pluginEnabled(modelData.id) ? "󰄬" : "󰅖"
                                        text: modelData.label
                                        active: Config.pluginEnabled(modelData.id)
                                        compact: true
                                        onClicked: Config.setValue("plugins." + modelData.id, !Config.pluginEnabled(modelData.id))
                                    }
                                }
                            }
                        }

                        GlassSurface {
                            Layout.fillWidth: true; implicitHeight: dkCol.implicitHeight + 24; elevated: true; surfaceOpacity: 0.62
                            ColumnLayout {
                                id: dkCol; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 } spacing: 10
                                Text { text: "Floating Dock & Video Wallpaper Power Rules"; font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.fgSurface }
                                Flow {
                                    Layout.fillWidth: true; spacing: 8
                                    PillButton { text: "Dock Auto-Hide"; active: Config.dockAutohide; compact: true; onClicked: Config.setValue("dock.autohide", !Config.dockAutohide) }
                                    PillButton { text: "Pause Video on Battery"; active: Config.videoPauseOnBattery; compact: true; onClicked: Config.setValue("wallpaper.video_pause_on_battery", !Config.videoPauseOnBattery) }
                                    PillButton { text: "Pause Video on Fullscreen"; active: Config.videoPauseOnFullscreen; compact: true; onClicked: Config.setValue("wallpaper.video_pause_on_fullscreen", !Config.videoPauseOnFullscreen) }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    Text { Layout.preferredWidth: 165; text: "Dock Hover Magnification"; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgSurface }
                                    SmoothSlider { Layout.fillWidth: true; from: 1.0; to: 1.6; value: Config.dockMagnification; liveUpdate: false; onReleasedValue: v => Config.setValue("dock.magnification", Math.round(v * 100) / 100) }
                                    Text { Layout.preferredWidth: 40; text: Config.dockMagnification.toFixed(2) + "x"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.primary }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 10
                                    Text { Layout.preferredWidth: 165; text: "Daily Screen-Time Goal"; font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgSurface }
                                    SmoothSlider { Layout.fillWidth: true; from: 60; to: 720; value: Config.wellbeingGoalMinutes; liveUpdate: false; onReleasedValue: v => Config.setValue("wellbeing.daily_goal_minutes", Math.round(v / 30) * 30) }
                                    Text { Layout.preferredWidth: 40; text: Math.round(Config.wellbeingGoalMinutes / 60) + "h"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.tertiary }
                                }
                            }
                        }
                    }
                }

                // =============================================================
                // TAB 5: VERSIONED PRESET SNAPSHOTS, EXPORT / IMPORT & ROLLBACK
                // =============================================================
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.activeTab === "presets"
                    spacing: 12

                    Text { text: "Versioned Config Snapshots & 1-Click Rollback"; font.family: Config.fontSans; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.fgSurface }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 38; radius: Theme.radiusSm
                            color: Theme.alpha(Theme.surfaceLow, 0.85); border.width: 1; border.color: Theme.glassBorder
                            TextInput {
                                id: snapLabelInput
                                anchors.fill: parent; anchors.margins: 9
                                color: Theme.fgSurface; font.family: Config.fontSans; font.pixelSize: 13
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                                visible: snapLabelInput.text === ""
                                text: "Snapshot label (e.g. coding-glass, minimal-focus)..."
                                font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgMuted
                            }
                        }
                        PillButton {
                            icon: "󰆓"; text: "Save Snapshot"; active: true; compact: true
                            onClicked: {
                                snapActProc.exec(["python3", Config.configDir + "/tools/aether-config.py", "snapshot", snapLabelInput.text || "custom"]);
                                snapLabelInput.text = "";
                                snapRefreshDelay.restart();
                            }
                        }
                        PillButton {
                            icon: "󰈇"; text: "Export"; compact: true
                            onClicked: {
                                snapActProc.exec(["python3", Config.configDir + "/tools/aether-config.py", "export", "~/Documents/aether-preset.toml"]);
                                ShellState.showOsd("mode", "Exported ~/Documents/aether-preset.toml", 100);
                            }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true; clip: true; spacing: 6
                        model: root.snapshots
                        delegate: GlassSurface {
                            required property var modelData
                            width: ListView.view.width
                            height: 48
                            elevated: true; radius: Theme.radiusSm; surfaceOpacity: 0.68

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                Text { text: "󰁯"; font.family: Config.fontIcons; font.pixelSize: 16; color: Theme.primary }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: Config.fontMono; font.pixelSize: 12; color: Theme.fgSurface; elide: Text.ElideRight
                                }
                                PillButton {
                                    icon: "󰕌"; text: "Rollback"; compact: true; minTouchHeight: 30
                                    onClicked: {
                                        rollbackProc.exec(["aether", "rollback", modelData.name]);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Process {
        id: snapListProc
        command: ["python3", Config.configDir + "/tools/aether-config.py", "snapshots"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.snapshots = JSON.parse(text) || []; } catch (e) {}
            }
        }
    }
    Process { id: snapActProc }
    Process { id: rollbackProc }
    Timer { id: snapRefreshDelay; interval: 200; onTriggered: root.refreshSnapshots() }
}
