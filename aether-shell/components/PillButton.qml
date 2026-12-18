import QtQuick
import QtQuick.Layouts
import "../core"

Rectangle {
    id: root

    property string icon: ""
    property string text: ""
    property bool active: false
    property color accent: Theme.primary
    property bool compact: false
    property int minTouchHeight: Config.touchMode ? 36 : 30

    signal clicked()
    signal rightClicked()

    implicitHeight: Math.max(minTouchHeight, row.implicitHeight + (compact ? 8 : 12))
    implicitWidth: row.implicitWidth + (compact ? 18 : 24)
    radius: Theme.radiusPill

    color: {
        if (active) return mouse.containsMouse ? Qt.lighter(accent, 1.08) : accent;
        if (mouse.pressed) return Theme.alpha(accent, 0.26);
        if (mouse.containsMouse) return Theme.alpha(Theme.fgSurface, 0.12);
        return Theme.alpha(Theme.surfaceHigh, 0.62);
    }
    border.width: 1
    border.color: active ? Theme.alpha(accent, 0.9) : Theme.glassBorder

    scale: mouse.pressed ? 0.96 : 1.0
    Behavior on scale { enabled: Theme.animate; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    Behavior on color { enabled: Theme.animate; ColorAnimation { duration: Theme.animFast } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: (root.icon !== "" && root.text !== "") ? 7 : 0

        Text {
            visible: root.icon !== ""
            text: root.icon
            font.family: Config.fontIcons
            font.pixelSize: root.compact ? 14 : 15
            color: root.active ? Theme.fgPrimary : root.accent
        }

        Text {
            visible: root.text !== ""
            text: root.text
            font.family: Config.fontSans
            font.pixelSize: root.compact ? 12 : 13
            font.weight: root.active ? Font.DemiBold : Font.Medium
            color: root.active ? Theme.fgPrimary : Theme.fgSurface
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: ev => {
            if (ev.button === Qt.RightButton) root.rightClicked();
            else root.clicked();
        }
    }
}
