import QtQuick
import "../core"

Item {
    id: root

    property real value: 0.5
    property real from: 0.0
    property real to: 1.0
    property color accent: Theme.primary
    property bool liveUpdate: true

    signal moved(real newValue)
    signal releasedValue(real newValue)

    implicitHeight: Config.touchMode ? 32 : 24
    implicitWidth: 180

    readonly property real norm: {
        const span = to - from;
        if (span <= 0) return 0;
        return Math.max(0, Math.min(1, (value - from) / span));
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: dragArea.pressed || dragArea.containsMouse ? 10 : 7
        radius: height / 2
        color: Theme.alpha(Theme.fgSurface, 0.16)
        Behavior on height { enabled: Theme.animate; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Rectangle {
            width: Math.max(height, parent.width * root.norm)
            height: parent.height
            radius: parent.radius
            color: root.accent
            Behavior on width { enabled: !dragArea.pressed && Theme.animate; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
    }

    Rectangle {
        id: thumb
        width: dragArea.pressed ? 20 : (dragArea.containsMouse ? 18 : 15)
        height: width
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(root.width - width, root.norm * root.width - width / 2))
        color: Theme.fgPrimary
        border.width: 2.5
        border.color: root.accent

        Behavior on width { enabled: Theme.animate; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on x { enabled: !dragArea.pressed && Theme.animate; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }

    function updateFromX(px) {
        const r = Math.max(0, Math.min(1, px / Math.max(1, width)));
        const nv = from + r * (to - from);
        value = nv;
        if (liveUpdate) moved(nv);
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: ev => root.updateFromX(ev.x)
        onPositionChanged: ev => { if (pressed) root.updateFromX(ev.x); }
        onReleased: root.releasedValue(root.value)
        onWheel: ev => {
            const step = (root.to - root.from) * 0.04;
            const nv = Math.max(root.from, Math.min(root.to, root.value + (ev.angleDelta.y > 0 ? step : -step)));
            root.value = nv;
            root.moved(nv);
            root.releasedValue(nv);
        }
    }
}
