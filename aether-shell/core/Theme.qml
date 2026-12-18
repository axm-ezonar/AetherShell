pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string themeJsonPath: Config.configDir + "/theme.json"
    property var raw: ({})
    property var c: raw.colors || ({})

    readonly property string mode: raw.mode || Config.themeMode || "dark"
    readonly property string source: raw.source || Config.themeSource || "wallpaper"
    readonly property bool isDark: mode !== "light"
    readonly property bool isMonolith: Config.profile === "monolith" || Config.monolithMode
    readonly property bool isLiquidGlass: Config.profile === "liquid-glass" && !isMonolith

    // Core Material 3 Expressive Color Tokens
    readonly property color background: c.background || "#181825"
    readonly property color surface: c.surface || "#1e1e2e"
    readonly property color surfaceDim: c.surface_dim || "#11111b"
    readonly property color surfaceLowest: c.surface_container_lowest || "#11111b"
    readonly property color surfaceLow: c.surface_container_low || "#181825"
    readonly property color surfaceContainer: c.surface_container || "#242436"
    readonly property color surfaceHigh: c.surface_container_high || "#313244"
    readonly property color surfaceHighest: c.surface_container_highest || "#45475a"

    readonly property color primary: c.primary || "#92d69e"
    readonly property color fgPrimary: c.on_primary || "#11111b"
    readonly property color primaryContainer: c.primary_container || "#274d33"
    readonly property color fgPrimaryContainer: c.on_primary_container || "#d7f8dd"

    readonly property color secondary: c.secondary || "#89b4fa"
    readonly property color fgSecondary: c.on_secondary || "#11111b"
    readonly property color secondaryContainer: c.secondary_container || "#253a5a"
    readonly property color fgSecondaryContainer: c.on_secondary_container || "#dbe9ff"

    readonly property color tertiary: c.tertiary || "#c9c0f8"
    readonly property color fgTertiary: c.on_tertiary || "#11111b"
    readonly property color tertiaryContainer: c.tertiary_container || "#3f3863"
    readonly property color fgTertiaryContainer: c.on_tertiary_container || "#eeeaff"

    readonly property color error: c.error || "#f38ba8"
    readonly property color fgError: c.on_error || "#11111b"
    readonly property color errorContainer: c.error_container || "#5b2434"
    readonly property color fgErrorContainer: c.on_error_container || "#ffd9e2"

    readonly property color fgSurface: c.on_surface || "#e6e8f0"
    readonly property color fgMuted: c.on_surface_variant || "#a6adc8"
    readonly property color outline: c.outline || "#6c7086"
    readonly property color outlineVariant: c.outline_variant || "#45475a"
    readonly property color shadow: c.shadow || "#000000"

    // Liquid Glass Computed Surfaces (automatically flattens in Monolith / Game Mode!)
    readonly property real effectiveGlassOpacity: {
        if (isMonolith) return 0.96;
        if (ShellState.gameMode) return 0.92;
        if (!isLiquidGlass) return 0.90;
        return Config.glassOpacity;
    }

    readonly property color glassSurface: alpha(surface, effectiveGlassOpacity)
    readonly property color glassSurfaceHigh: alpha(surfaceHigh, Math.min(0.95, effectiveGlassOpacity + 0.10))
    readonly property color glassSurfaceLow: alpha(surfaceLow, effectiveGlassOpacity)
    readonly property color glassBorder: isMonolith
        ? alpha(outline, 0.55)
        : alpha(isDark ? "#ffffff" : "#000000", isLiquidGlass ? Config.borderOpacity * 0.72 : Config.borderOpacity * 0.45)
    readonly property color glassHighlightTop: alpha(isDark ? "#ffffff" : "#ffffff", isLiquidGlass ? 0.22 : 0.08)
    readonly property color glassTint: alpha(primary, isLiquidGlass ? 0.08 : 0.03)

    // Geometry synced to Hyprland decoration:rounding
    readonly property int radiusLg: isMonolith ? 2 : Math.max(4, Config.rounding + 4)
    readonly property int radiusMd: isMonolith ? 2 : Math.max(2, Config.rounding)
    readonly property int radiusSm: isMonolith ? 2 : Math.max(2, Math.round(Config.rounding * 0.65))
    readonly property int radiusPill: isMonolith ? 3 : 999

    // Fluid Motion Timing Tokens (zero duration in Game Mode / disabled animations)
    readonly property bool animate: Config.animationsEnabled && !ShellState.gameMode
    readonly property int animFast: animate ? 150 : 0
    readonly property int animNormal: animate ? 260 : 0
    readonly property int animSlow: animate ? 380 : 0

    function alpha(col, a) {
        const qc = Qt.color(col);
        return Qt.rgba(qc.r, qc.g, qc.b, Math.max(0.0, Math.min(1.0, a)));
    }

    function applyTheme(arg, extra) {
        const cmd = ["python3", Config.configDir + "/tools/aether-theme.py", arg];
        if (extra) cmd.push(extra);
        themeProc.exec(cmd);
    }

    function parseTheme() {
        try {
            const txt = themeFile.text();
            if (txt && txt.trim().length > 0) {
                raw = JSON.parse(txt);
            }
        } catch (e) {
            console.warn("[Theme] parse warning:", e);
        }
    }

    FileView {
        id: themeFile
        path: root.themeJsonPath
        watchChanges: true
        blockLoading: true
        onLoaded: root.parseTheme()
        onFileChanged: reload()
    }

    Process { id: themeProc }

    Component.onCompleted: parseTheme()
}
