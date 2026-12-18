import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../core"
import "../../components"

// Visual Wallpaper Picker (SUPER+W)
// Grid & Horizontal Gallery views, Search, Favorites, Touch Drag-Scroll,
// Shader Transition Selector, Instant Matugen Expressive & Curated Preset Switcher!
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.activePanel === "wallpaper"
    visible: isOpen && !ShellState.screenLocked
    WlrLayershell.namespace: "aether-wallpaper-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }

    property var allWallpapers: []
    property string searchQuery: ""
    property string viewMode: "grid" // grid | gallery
    property bool favoritesOnly: false

    readonly property var filteredWallpapers: {
        const q = searchQuery.trim().toLowerCase();
        const favs = Config.wallpaperFavorites || [];
        return allWallpapers.filter(w => {
            if (favoritesOnly && favs.indexOf(w.path) === -1) return false;
            if (!q) return true;
            return w.name.toLowerCase().indexOf(q) >= 0 || w.filename.toLowerCase().indexOf(q) >= 0;
        });
    }

    function isFavorite(path) {
        return (Config.wallpaperFavorites || []).indexOf(path) >= 0;
    }

    function toggleFavorite(path) {
        const next = (Config.wallpaperFavorites || []).slice();
        const idx = next.indexOf(path);
        if (idx >= 0) next.splice(idx, 1);
        else next.push(path);
        Config.setValue("wallpaper.favorites", next);
    }

    function selectWallpaper(w) {
        if (!w || !w.path) return;
        Config.setValue("wallpaper.current", w.path);
        Theme.applyTheme("wallpaper", w.path);
        ShellState.showOsd("theme", "Wallpaper: " + w.name, 100);
    }

    function initOpen() {
        wpSearch.text = "";
        searchQuery = "";
        scanProc.exec(["python3", Config.configDir + "/tools/aether-sys.py", "wallpapers", Config.wallpaperDir]);
        wpSearch.forceActiveFocus();
    }

    onIsOpenChanged: if (isOpen) initOpen()
    Component.onCompleted: if (isOpen) initOpen()

    MouseArea { anchors.fill: parent; onClicked: ShellState.closeAll() }

    GlassSurface {
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 1140)
        height: Math.min(parent.height - 96, 680)
        radius: Theme.radiusLg
        surfaceOpacity: 0.93
        accentRim: Theme.alpha(Theme.primary, 0.35)

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Top Header & Controls
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text { text: "󰸉"; font.family: Config.fontIcons; font.pixelSize: 22; color: Theme.primary }
                Text { text: "Wallpaper & Color Studio"; font.family: Config.fontSans; font.pixelSize: 18; font.weight: Font.Bold; color: Theme.fgSurface }
                Text { text: "(" + root.filteredWallpapers.length + ")"; font.family: Config.fontMono; font.pixelSize: 12; color: Theme.fgMuted }

                Item { Layout.fillWidth: true }

                PillButton { icon: "󰕰"; text: "Grid"; compact: true; minTouchHeight: 30; active: root.viewMode === "grid"; onClicked: root.viewMode = "grid" }
                PillButton { icon: "󰋩"; text: "Gallery"; compact: true; minTouchHeight: 30; active: root.viewMode === "gallery"; onClicked: root.viewMode = "gallery" }
                PillButton { icon: "󰓎"; text: "Favorites"; compact: true; minTouchHeight: 30; active: root.favoritesOnly; onClicked: root.favoritesOnly = !root.favoritesOnly }
                PillButton {
                    icon: Theme.isDark ? "󰖔" : "󰖙"; text: Theme.isDark ? "Dark" : "Light"; compact: true; minTouchHeight: 30
                    onClicked: Theme.applyTheme(Theme.isDark ? "light" : "dark")
                }
                PillButton { icon: "󰅖"; compact: true; minTouchHeight: 30; onClicked: ShellState.closeAll() }
            }

            // Search + Shader Transition + Curated Theme Presets Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 280; Layout.preferredHeight: 36; radius: Theme.radiusSm
                    color: Theme.alpha(Theme.surfaceLow, 0.85); border.width: 1; border.color: Theme.glassBorder
                    TextInput {
                        id: wpSearch
                        anchors.fill: parent; anchors.margins: 8
                        color: Theme.fgSurface; font.family: Config.fontSans; font.pixelSize: 13
                        onTextChanged: root.searchQuery = text
                        Keys.onEscapePressed: ShellState.closeAll()
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 10
                        visible: wpSearch.text === ""
                        text: "Filter wallpapers..."
                        font.family: Config.fontSans; font.pixelSize: 12; color: Theme.fgMuted
                    }
                }

                // Transition shader picker
                Text { text: "FX:"; font.family: Config.fontMono; font.pixelSize: 11; color: Theme.fgMuted }
                Repeater {
                    model: ["radial", "wave", "dissolve", "fade"]
                    delegate: PillButton {
                        required property string modelData
                        text: modelData; compact: true; minTouchHeight: 28
                        active: Config.wallpaperTransition === modelData
                        onClicked: Config.setValue("wallpaper.transition", modelData)
                    }
                }

                Item { Layout.fillWidth: true }

                // Curated Static Presets + Dynamic Matugen
                Repeater {
                    model: [
                        { id: "wallpaper", label: "Matugen" },
                        { id: "catppuccin", label: "Catppuccin" },
                        { id: "nord", label: "Nord" },
                        { id: "rose-pine", label: "Rosé Pine" },
                        { id: "monolith", label: "Monolith" }
                    ]
                    delegate: PillButton {
                        required property var modelData
                        text: modelData.label; compact: true; minTouchHeight: 28
                        active: Theme.source === modelData.id
                        onClicked: Theme.applyTheme(modelData.id)
                    }
                }
            }

            // === VIEW 1: TOUCH-SCROLLABLE GRID VIEW ===
            GridView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.viewMode === "grid"
                clip: true
                flickDeceleration: 1800
                maximumFlickVelocity: 3200
                cellWidth: Math.floor(width / 4)
                cellHeight: 174
                model: root.filteredWallpapers

                delegate: Item {
                    id: cardWrap
                    required property var modelData
                    readonly property bool isCurrent: modelData.path === Config.wallpaperCurrent
                    readonly property bool fav: root.isFavorite(modelData.path)
                    width: GridView.view.cellWidth
                    height: 168

                    Rectangle {
                        anchors.fill: parent; anchors.margins: 6
                        radius: Theme.radiusMd; clip: true
                        color: Theme.surfaceLow
                        border.width: cardWrap.isCurrent ? 2.5 : 1
                        border.color: cardWrap.isCurrent ? Theme.primary : Theme.glassBorder

                        Image {
                            anchors.fill: parent
                            source: cardWrap.modelData.thumb ? ("file://" + cardWrap.modelData.thumb) : ""
                            sourceSize: Qt.size(440, 260)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectWallpaper(cardWrap.modelData)
                        }

                        // Video badge
                        Rectangle {
                            visible: cardWrap.modelData.isVideo
                            anchors { top: parent.top; left: parent.left; margins: 8 }
                            implicitWidth: 52; implicitHeight: 20; radius: 6
                            color: Theme.alpha("#000000", 0.7)
                            Text { anchors.centerIn: parent; text: "󰕧 VID"; font.family: Config.fontMono; font.pixelSize: 10; font.weight: Font.Bold; color: Theme.primary }
                        }

                        // Favorite star button
                        Rectangle {
                            anchors { top: parent.top; right: parent.right; margins: 8 }
                            width: 30; height: 30; radius: 15
                            color: Theme.alpha("#000000", 0.55)
                            Text {
                                anchors.centerIn: parent
                                text: cardWrap.fav ? "󰓎" : "󰓒"
                                font.family: Config.fontIcons; font.pixelSize: 15
                                color: cardWrap.fav ? "#f9e2af" : "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleFavorite(cardWrap.modelData.path)
                            }
                        }

                        // Bottom caption scrim
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 30
                            color: Theme.alpha("#000000", 0.62)
                            Text {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                text: (cardWrap.isCurrent ? "● " : "") + cardWrap.modelData.name
                                font.family: Config.fontSans; font.pixelSize: 11; font.weight: cardWrap.isCurrent ? Font.Bold : Font.Medium
                                color: cardWrap.isCurrent ? Theme.primary : "#ffffff"
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // === VIEW 2: HORIZONTAL TOUCH-DRAG GALLERY VIEW ===
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.viewMode === "gallery"

                ListView {
                    id: galleryList
                    anchors.fill: parent
                    orientation: ListView.Horizontal
                    clip: true
                    spacing: 18
                    snapMode: ListView.SnapToItem
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    preferredHighlightBegin: width * 0.22
                    preferredHighlightEnd: width * 0.78
                    model: root.filteredWallpapers

                    delegate: Item {
                        id: gItem
                        required property var modelData
                        required property int index
                        readonly property bool focused: ListView.isCurrentItem
                        width: focused ? 560 : 340
                        height: ListView.view.height - 20
                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                        Behavior on width { enabled: Theme.animate; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: gItem.focused ? 8 : 56
                            anchors.bottomMargin: gItem.focused ? 8 : 56
                            radius: Theme.radiusLg; clip: true
                            color: Theme.surfaceLow
                            border.width: gItem.focused ? 2.5 : 1
                            border.color: gItem.focused ? Theme.primary : Theme.glassBorder
                            Behavior on anchors.topMargin { enabled: Theme.animate; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                            Behavior on anchors.bottomMargin { enabled: Theme.animate; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                            Image {
                                anchors.fill: parent
                                source: gItem.modelData.thumb ? ("file://" + gItem.modelData.thumb) : ""
                                sourceSize: Qt.size(960, 560)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }

                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (galleryList.currentIndex === gItem.index) root.selectWallpaper(gItem.modelData);
                                    else galleryList.currentIndex = gItem.index;
                                }
                            }

                            Rectangle {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 52
                                color: Theme.alpha("#000000", 0.68)
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                                    Text {
                                        Layout.fillWidth: true
                                        text: gItem.modelData.name
                                        font.family: Config.fontSans; font.pixelSize: 14; font.weight: Font.Bold
                                        color: "#ffffff"; elide: Text.ElideRight
                                    }
                                    PillButton {
                                        icon: "󰄬"; text: "Apply"; active: true; compact: true; minTouchHeight: 32
                                        onClicked: root.selectWallpaper(gItem.modelData)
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
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.allWallpapers = JSON.parse(text) || []; } catch (e) {}
            }
        }
    }
}
