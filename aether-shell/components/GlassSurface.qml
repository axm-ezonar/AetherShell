import QtQuick
import "../core"

Rectangle {
    id: root

    property real surfaceOpacity: Theme.effectiveGlassOpacity
    property color tintColor: Theme.surface
    property color accentRim: "transparent"
    property bool elevated: false
    property bool interactive: false
    property bool hovered: false

    radius: Theme.radiusMd
    color: {
        const base = elevated ? Theme.surfaceHigh : tintColor;
        const op = hovered && interactive ? Math.min(0.96, surfaceOpacity + 0.08) : surfaceOpacity;
        return Theme.alpha(base, op);
    }
    border.width: 1
    border.color: accentRim.a > 0.01 ? accentRim : Theme.glassBorder

    Behavior on color { enabled: Theme.animate; ColorAnimation { duration: Theme.animFast } }
    Behavior on border.color { enabled: Theme.animate; ColorAnimation { duration: Theme.animFast } }

    // Subtle Liquid Glass specular inner highlight (strictly culled when hidden / fullscreen / monolith / gamemode!)
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        visible: Theme.isLiquidGlass && !ShellState.cullEffects
        color: "transparent"
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.glassHighlightTop }
            GradientStop { position: 0.28; color: Theme.glassTint }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}
