import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pam
import "../../core"
import "../../components"

// Native Quickshell WlSessionLock Screen (SUPER+L / `aether ipc lock`)
// - Blurred active wallpaper backdrop
// - Customizable clock/date/media/weather layout (edited live from Settings!)
// - PAM password authentication + fprintd fingerprint prompt support
// - SAFETY: Never auto-triggered during development/reloads (locked starts false!)
Scope {
    id: root

    property string statusMsg: ""
    property bool authError: false
    property bool fprintChecking: false
    property string passwordBuffer: ""

    WlSessionLock {
        id: sessionLock
        locked: ShellState.screenLocked

        onLockStateChanged: {
            if (locked) {
                root.statusMsg = "";
                root.authError = false;
                root.passwordBuffer = "";
                if (Config.lockscreen.show_fprint !== false) {
                    fprintProc.running = true;
                }
            } else {
                fprintProc.running = false;
                if (pam.active) pam.abort();
            }
        }

        WlSessionLockSurface {
            id: surface
            color: Theme.background

            readonly property var ls: Config.lockscreen || ({})
            readonly property string alignMode: ls.clock_align || "center"
            readonly property real yRatio: ls.clock_y_ratio !== undefined ? ls.clock_y_ratio : 0.24
            readonly property int clockPx: ls.clock_size || 86

            // Blurred Wallpaper Backdrop
            Image {
                id: wpBg
                anchors.fill: parent
                source: Config.wallpaperCurrent ? ("file://" + Config.wallpaperCurrent) : ""
                fillMode: Image.PreserveAspectCrop
                visible: !blurFx.visible
            }

            MultiEffect {
                id: blurFx
                anchors.fill: parent
                source: wpBg
                visible: wpBg.status === Image.Ready && (surface.ls.blur_radius || 48) > 0
                blurEnabled: true
                blur: 1.0
                blurMax: Math.max(8, Math.min(64, surface.ls.blur_radius || 48))
                autoPaddingEnabled: false
            }

            // Frosted atmospheric scrim
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.34) }
                    GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.44) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.62) }
                }
            }

            // Customizable Clock / Date / Weather Block
            ColumnLayout {
                id: clockBlock
                y: Math.round(parent.height * surface.yRatio)
                x: {
                    if (surface.alignMode === "left") return 72;
                    if (surface.alignMode === "right") return parent.width - width - 72;
                    return Math.round((parent.width - width) / 2);
                }
                spacing: 6

                Text {
                    visible: surface.ls.show_clock !== false
                    Layout.alignment: surface.alignMode === "left" ? Qt.AlignLeft : (surface.alignMode === "right" ? Qt.AlignRight : Qt.AlignHCenter)
                    text: Qt.formatTime(new Date(), surface.ls.clock_format || "HH:mm")
                    font.family: Config.fontSans
                    font.pixelSize: surface.clockPx
                    font.weight: Font.Bold
                    color: "#ffffff"
                }

                Text {
                    visible: surface.ls.show_date !== false
                    Layout.alignment: surface.alignMode === "left" ? Qt.AlignLeft : (surface.alignMode === "right" ? Qt.AlignRight : Qt.AlignHCenter)
                    text: SystemService.fullDateStr
                    font.family: Config.fontSans
                    font.pixelSize: 20
                    font.weight: Font.Medium
                    color: Qt.rgba(1, 1, 1, 0.86)
                }

                GlassSurface {
                    visible: surface.ls.show_weather !== false && SystemService.weather.ok
                    Layout.alignment: surface.alignMode === "left" ? Qt.AlignLeft : (surface.alignMode === "right" ? Qt.AlignRight : Qt.AlignHCenter)
                    Layout.topMargin: 8
                    implicitWidth: wRow.implicitWidth + 28
                    implicitHeight: 38
                    radius: Theme.radiusPill
                    surfaceOpacity: 0.55

                    RowLayout {
                        id: wRow; anchors.centerIn: parent; spacing: 8
                        Text { text: SystemService.weather.icon || "󰖕"; font.family: Config.fontIcons; font.pixelSize: 18; color: Theme.primary }
                        Text {
                            text: SystemService.weather.temp + "°C · " + SystemService.weather.description + " · " + SystemService.weather.city
                            font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Medium; color: "#ffffff"
                        }
                    }
                }
            }

            // Optional Now-Playing Media Pill on Lockscreen
            GlassSurface {
                visible: surface.ls.show_media !== false && MediaService.hasPlayer
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: authCard.top
                anchors.bottomMargin: 20
                width: 340; height: 68
                radius: Theme.radiusLg
                surfaceOpacity: 0.65

                RowLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 46; Layout.preferredHeight: 46; radius: Theme.radiusSm; clip: true
                        color: Theme.primaryContainer
                        Image { anchors.fill: parent; source: MediaService.artUrl; fillMode: Image.PreserveAspectCrop; visible: MediaService.artUrl !== "" }
                        Text { anchors.centerIn: parent; visible: MediaService.artUrl === ""; text: "󰝚"; font.family: Config.fontIcons; font.pixelSize: 20; color: Theme.fgPrimaryContainer }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 2
                        Text { Layout.fillWidth: true; text: MediaService.title; font.family: Config.fontSans; font.pixelSize: 13; font.weight: Font.Bold; color: "#ffffff"; elide: Text.ElideRight }
                        Text { Layout.fillWidth: true; text: MediaService.artist; font.family: Config.fontSans; font.pixelSize: 11; color: Qt.rgba(1, 1, 1, 0.72); elide: Text.ElideRight }
                    }
                    PillButton { icon: "󰒮"; compact: true; minTouchHeight: 30; onClicked: MediaService.previous() }
                    PillButton { icon: MediaService.isPlaying ? "󰏤" : "󰐊"; active: true; compact: true; minTouchHeight: 30; onClicked: MediaService.togglePlay() }
                    PillButton { icon: "󰒭"; compact: true; minTouchHeight: 30; onClicked: MediaService.next() }
                }
            }

            // Center-Bottom Unlock Card (PAM + Fingerprint)
            GlassSurface {
                id: authCard
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 76
                width: 340
                implicitHeight: authCol.implicitHeight + 28
                radius: Theme.radiusLg
                surfaceOpacity: 0.76
                accentRim: root.authError ? Theme.error : Theme.alpha(Theme.primary, 0.5)

                transform: Translate { id: shakeTx; x: 0 }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: shakeTx; property: "x"; to: -12; duration: 45 }
                    NumberAnimation { target: shakeTx; property: "x"; to: 12; duration: 55 }
                    NumberAnimation { target: shakeTx; property: "x"; to: -8; duration: 45 }
                    NumberAnimation { target: shakeTx; property: "x"; to: 8; duration: 45 }
                    NumberAnimation { target: shakeTx; property: "x"; to: 0; duration: 45 }
                }

                ColumnLayout {
                    id: authCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true; spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 18
                            color: Theme.primary
                            Text {
                                anchors.centerIn: parent
                                text: (Quickshell.env("USER") || "U")[0].toUpperCase()
                                font.family: Config.fontSans; font.pixelSize: 16; font.weight: Font.Bold; color: Theme.fgPrimary
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 1
                            Text { text: Quickshell.env("USER") || "veyrik"; font.family: Config.fontSans; font.pixelSize: 14; font.weight: Font.Bold; color: "#ffffff" }
                            Text {
                                text: root.statusMsg || (root.fprintChecking ? "Touch fingerprint sensor or enter password" : "Enter password to unlock")
                                font.family: Config.fontSans; font.pixelSize: 11
                                color: root.authError ? Theme.error : Qt.rgba(1, 1, 1, 0.72)
                            }
                        }
                        Text {
                            visible: surface.ls.show_fprint !== false
                            text: "󰈷"; font.family: Config.fontIcons; font.pixelSize: 22
                            color: root.fprintChecking ? Theme.primary : Qt.rgba(1, 1, 1, 0.45)
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 42; radius: Theme.radiusPill
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.width: 1.5; border.color: root.authError ? Theme.error : Theme.primary

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 8; spacing: 8
                            TextInput {
                                id: passInput
                                Layout.fillWidth: true
                                focus: true
                                echoMode: TextInput.Password
                                color: "#ffffff"
                                font.family: Config.fontSans; font.pixelSize: 15
                                onAccepted: {
                                    if (!text) return;
                                    root.passwordBuffer = text;
                                    text = "";
                                    root.authError = false;
                                    root.statusMsg = "Verifying...";
                                    pam.start();
                                }
                            }
                            PillButton {
                                icon: "󰁔"; active: true; compact: true; minTouchHeight: 30
                                onClicked: passInput.accepted()
                            }
                        }
                    }
                }
            }

            Connections {
                target: root
                function onAuthErrorChanged() {
                    if (root.authError) shakeAnim.restart();
                }
            }
        }
    }

    // Native PAM Authentication Context
    PamContext {
        id: pam
        user: Quickshell.env("USER") || "veyrik"
        config: "login"

        onResponseRequiredChanged: {
            if (responseRequired) {
                respond(root.passwordBuffer);
                root.passwordBuffer = "";
            }
        }

        onCompleted: result => {
            if (result === PamResult.Success) {
                root.statusMsg = "Unlocked";
                ShellState.screenLocked = false;
            } else {
                root.authError = true;
                root.statusMsg = "Incorrect password — try again";
            }
        }
    }

    // Optional Fingerprint Verification (`fprintd-verify`, auto-exits cleanly if no fingers enrolled!)
    Process {
        id: fprintProc
        command: ["fprintd-verify"]
        onStarted: root.fprintChecking = true
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("verify-match") >= 0) {
                    ShellState.screenLocked = false;
                } else if (line.indexOf("verify-no-match") >= 0) {
                    root.authError = true;
                    root.statusMsg = "Fingerprint not recognized";
                }
            }
        }
        onExited: root.fprintChecking = false
    }
}
