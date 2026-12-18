import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../core"
import "../../components"

// Native Quickshell Interactive Region / Window Screenshot & Screen Recording Selector
// Replaces external slurp dependency with a flagship glass HUD + grim + satty + wf-recorder!
PanelWindow {
    id: root

    visible: ShellState.regionSelectorOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-region"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    property bool dragging: false
    property real startX: 0
    property real startY: 0
    property real curX: 0
    property real curY: 0
    property bool editAfter: ShellState.regionSelectorMode === "screenshot-edit"
    property bool recordMode: ShellState.regionSelectorMode === "record"

    readonly property int selX: Math.round(Math.min(startX, curX))
    readonly property int selY: Math.round(Math.min(startY, curY))
    readonly property int selW: Math.round(Math.abs(curX - startX))
    readonly property int selH: Math.round(Math.abs(curY - startY))

    function initOpen() {
        dragging = false;
        editAfter = ShellState.regionSelectorMode === "screenshot-edit" || ShellState.regionSelectorMode === "--edit";
        recordMode = ShellState.regionSelectorMode === "record";
        keyCatcher.forceActiveFocus();
    }

    onVisibleChanged: if (visible) initOpen()
    Component.onCompleted: if (visible) initOpen()

    function capture(kind, geom) {
        ShellState.regionSelectorOpen = false;
        captureDelay.capKind = kind;
        captureDelay.capGeom = geom || "";
        captureDelay.start();
    }

    Timer {
        id: captureDelay
        interval: 160 // wait 1 frame so overlay vanishes cleanly before grim snaps!
        property string capKind: "full"
        property string capGeom: ""
        onTriggered: {
            if (root.recordMode) {
                const args = ["python3", Config.configDir + "/tools/aether-screenshot.py", "record", "toggle"];
                if (capGeom) args.push("--geom", capGeom);
                capProc.exec(args);
            } else {
                const args = ["python3", Config.configDir + "/tools/aether-screenshot.py", capKind];
                if (capGeom) args.push("--geom", capGeom);
                if (root.editAfter) args.push("--edit");
                capProc.exec(args);
            }
        }
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: ShellState.regionSelectorOpen = false
    }

    // Dimmed veil with transparent live cutout over selection
    Rectangle {
        visible: !root.dragging
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.36)
    }

    // 4-slice dimmed mask around active selection box (zero shader overhead!)
    Rectangle { visible: root.dragging; x: 0; y: 0; width: parent.width; height: root.selY; color: Qt.rgba(0, 0, 0, 0.45) }
    Rectangle { visible: root.dragging; x: 0; y: root.selY + root.selH; width: parent.width; height: parent.height - (root.selY + root.selH); color: Qt.rgba(0, 0, 0, 0.45) }
    Rectangle { visible: root.dragging; x: 0; y: root.selY; width: root.selX; height: root.selH; color: Qt.rgba(0, 0, 0, 0.45) }
    Rectangle { visible: root.dragging; x: root.selX + root.selW; y: root.selY; width: parent.width - (root.selX + root.selW); height: root.selH; color: Qt.rgba(0, 0, 0, 0.45) }

    // Selection border + dimensions HUD
    Rectangle {
        visible: root.dragging && root.selW > 4 && root.selH > 4
        x: root.selX; y: root.selY; width: root.selW; height: root.selH
        color: "transparent"
        border.width: 2
        border.color: root.recordMode ? Theme.error : Theme.primary

        Rectangle {
            anchors.bottom: parent.top; anchors.bottomMargin: 6
            anchors.left: parent.left
            implicitWidth: dimTxt.implicitWidth + 14; implicitHeight: 24; radius: 6
            color: Theme.alpha(Theme.surfaceLowest, 0.9)
            border.width: 1; border.color: Theme.primary
            Text {
                id: dimTxt; anchors.centerIn: parent
                text: root.selW + " × " + root.selH
                font.family: Config.fontMono; font.pixelSize: 11; font.weight: Font.Bold; color: Theme.fgSurface
            }
        }
    }

    // Drag canvas
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.CrossCursor
        onPressed: ev => {
            root.startX = ev.x; root.startY = ev.y;
            root.curX = ev.x; root.curY = ev.y;
            root.dragging = true;
        }
        onPositionChanged: ev => {
            if (root.dragging) { root.curX = ev.x; root.curY = ev.y; }
        }
        onReleased: {
            if (root.dragging && root.selW > 8 && root.selH > 8) {
                const geom = root.selX + "," + root.selY + " " + root.selW + "x" + root.selH;
                root.capture("region", geom);
            }
            root.dragging = false;
        }
    }

    // Floating Top Capture Toolbar
    GlassSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 28
        implicitWidth: barRow.implicitWidth + 24
        implicitHeight: 50
        radius: Theme.radiusPill
        surfaceOpacity: 0.92

        RowLayout {
            id: barRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                text: root.recordMode ? "Drag region to Record" : "Drag region to Capture"
                font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold
                color: Theme.fgSurface
            }

            PillButton {
                icon: "󰹑"; text: "Full Screen"; compact: true; minTouchHeight: 32
                onClicked: root.capture("full", "")
            }
            PillButton {
                icon: "󰖯"; text: "Active Window"; compact: true; minTouchHeight: 32
                visible: !root.recordMode
                onClicked: root.capture("window", "")
            }
            PillButton {
                icon: "󰏫"; text: "Annotate"; compact: true; minTouchHeight: 32
                visible: !root.recordMode
                active: root.editAfter
                onClicked: root.editAfter = !root.editAfter
            }
            PillButton {
                icon: "󰻃"; text: "Record"; compact: true; minTouchHeight: 32
                active: root.recordMode; accent: Theme.error
                onClicked: root.recordMode = !root.recordMode
            }
            PillButton {
                icon: "󰅖"; compact: true; minTouchHeight: 32
                onClicked: ShellState.regionSelectorOpen = false
            }
        }
    }

    Process {
        id: capProc
        onExited: SystemService.syncRecordingStatus()
    }
}
