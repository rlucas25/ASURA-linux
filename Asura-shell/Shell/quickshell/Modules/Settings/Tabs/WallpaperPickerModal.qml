import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Asura
import qs.Services
import "../Components"

Item {
    id: wallpaperPickerModalRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property string searchQuery: ""

    readonly property var filteredWallpapers: {
        var all = root.availableWallpapers || [];
        var q = (wallpaperPickerModalRoot.searchQuery || "").trim().toLowerCase();
        if (q === "")
            return all;
        return all.filter(function(item) {
            var name = (item && item.name) ? String(item.name).toLowerCase() : "";
            return name.indexOf(q) !== -1;
        });
    }

    function cleanWallpaperName(rawName) {
        if (!rawName)
            return "";
        return String(rawName).replace(/\.[^/.]+$/, "").replace(/[_-]+/g, " ").trim();
    }

    anchors.fill: parent
    visible: opacity > 0
    z: 99992
    opacity: root.showWallpaperPickerModal ? 1 : 0

    onVisibleChanged: {
        if (!visible) {
            wallpaperPickerModalRoot.searchQuery = "";
            if (wpSearchInput)
                wpSearchInput.text = "";
        }
    }

    Behavior on opacity {
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.65)

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeWallpaperPicker()
        }
    }

    Rectangle {
        id: modalCard

        readonly property int modalRadius: Math.min(36, Math.round(Config.effectiveGeneralRadius * 1.2))

        anchors.centerIn: parent
        width: Math.min(920, parent.width - 48)
        height: Math.min(parent.height - 56, 680)
        radius: modalRadius
        color: Colors.m3Surface
        clip: true

        MouseArea {
            anchors.fill: parent
            // Prevent clicks inside card from closing modal
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 16

            // Header Row (left: icon + title/count/path, right: actions pinned to end)
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Rectangle {
                    implicitWidth: 42
                    implicitHeight: 42
                    radius: Config.m3PillRadius(width)
                    color: Colors.m3IconContainer

                    Text {
                        anchors.centerIn: parent
                        text: "wallpaper"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 21
                        color: Colors.cfg.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: qsTr("Wallpaper Selector")
                            font.family: "Google Sans Flex, Google Sans, sans-serif"
                            font.pixelSize: 17
                            font.bold: true
                            color: Colors.cfg.textBright
                        }

                        Rectangle {
                            implicitWidth: countText.implicitWidth + 16
                            implicitHeight: 22
                            radius: Config.m3PillRadius(height)
                            color: Colors.m3SecondaryContainer

                            Text {
                                id: countText
                                anchors.centerIn: parent
                                text: {
                                    var total = root.availableWallpapers ? root.availableWallpapers.length : 0;
                                    var shown = wallpaperPickerModalRoot.filteredWallpapers.length;
                                    if (wallpaperPickerModalRoot.searchQuery.trim() !== "")
                                        return qsTr("%1 / %2").arg(shown).arg(total);
                                    return qsTr("%1 files").arg(total);
                                }
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.bold: true
                                color: Colors.m3OnSecondaryContainer
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Config.cfg.wallpaperFolder
                            ? (Quickshell.env("HOME") + Config.cfg.wallpaperFolder)
                            : (Quickshell.env("HOME") + "/Pictures/Wallpapers")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: Colors.cfg.textSecondary
                        elide: Text.ElideMiddle
                    }
                }

                // Right-aligned actions
                RowLayout {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    spacing: 8

                    SettingButton {
                        text: qsTr("Import Manually")
                        icon: "add_photo_alternate"
                        variant: "primary"
                        compact: true
                        onClicked: {
                            if (root.importWpProc)
                                root.importWpProc.running = true;
                        }
                    }

                    SettingButton {
                        text: qsTr("Refresh")
                        icon: "refresh"
                        variant: "secondary"
                        compact: true
                        onClicked: root.refreshWallpapers()
                    }

                    Rectangle {
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: Config.m3PillRadius(width)
                        color: closeHover.hovered ? Qt.alpha(Colors.cfg.error, 0.18) : Colors.m3SurfaceContainer

                        Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "close"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: closeHover.hovered ? Colors.cfg.error : Colors.cfg.textBright
                        }

                        HoverHandler { id: closeHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeWallpaperPicker()
                        }
                    }
                }
            }

            // Real Pill Search Bar (radius: height / 2, borderless, one surface level above modal)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: height / 2
                color: wpSearchInput.activeFocus ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer

                Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 10

                    Text {
                        text: "search"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                        color: wpSearchInput.activeFocus ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                    }

                    TextInput {
                        id: wpSearchInput

                        Layout.fillWidth: true
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        color: Colors.cfg.textBright
                        clip: true
                        selectByMouse: true
                        text: wallpaperPickerModalRoot.searchQuery
                        onTextChanged: wallpaperPickerModalRoot.searchQuery = text

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: parent.text === "" && !parent.activeFocus
                            text: qsTr("Search wallpapers...")
                            font.family: "Google Sans"
                            font.pixelSize: 13
                            color: Qt.alpha(Colors.cfg.textSecondary, 0.72)
                        }
                    }

                    Rectangle {
                        visible: wallpaperPickerModalRoot.searchQuery !== ""
                        implicitWidth: 22
                        implicitHeight: 22
                        radius: 11
                        color: wpClearMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.cfg.text, 0.12)

                        Text {
                            anchors.centerIn: parent
                            text: "close"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 13
                            color: wpClearMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        MouseArea {
                            id: wpClearMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                wallpaperPickerModalRoot.searchQuery = "";
                                wpSearchInput.text = "";
                            }
                        }
                    }
                }
            }

            // Grid Content Area
            Item {
                id: gridHost
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                // Empty State
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: wallpaperPickerModalRoot.filteredWallpapers.length === 0
                    spacing: 12

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 56
                        implicitHeight: 56
                        radius: Config.m3PillRadius(width)
                        color: Colors.m3SurfaceContainer

                        Text {
                            anchors.centerIn: parent
                            text: wallpaperPickerModalRoot.searchQuery.trim() !== "" ? "search_off" : "image_not_supported"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 28
                            color: Colors.cfg.textSecondary
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: wallpaperPickerModalRoot.searchQuery.trim() !== ""
                            ? qsTr("No wallpapers match \"%1\"").arg(wallpaperPickerModalRoot.searchQuery.trim())
                            : qsTr("No wallpapers found in the current folder")
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        color: Colors.cfg.textSecondary
                    }

                    SettingButton {
                        Layout.alignment: Qt.AlignHCenter
                        visible: wallpaperPickerModalRoot.searchQuery.trim() === ""
                        text: qsTr("Import Manually")
                        icon: "add_photo_alternate"
                        variant: "primary"
                        compact: true
                        onClicked: {
                            if (root.importWpProc)
                                root.importWpProc.running = true;
                        }
                    }
                }

                // Exact 3-column 16:9 GridView filling 100% of available width with zero right gap
                GridView {
                    id: wpGridView

                    readonly property int gridGap: 14
                    readonly property int halfGap: 7

                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: -halfGap
                    anchors.rightMargin: -halfGap
                    anchors.topMargin: -halfGap

                    visible: wallpaperPickerModalRoot.filteredWallpapers.length > 0
                    model: wallpaperPickerModalRoot.filteredWallpapers
                    cellWidth: Math.floor(width / 3)
                    cellHeight: Math.round((cellWidth - gridGap) * 9.0 / 16.0) + gridGap
                    bottomMargin: 28
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: 420

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (event) => {
                            var delta = event.angleDelta.y;
                            if (delta === 0)
                                return;
                            var step = (delta / 120) * 160;
                            var maxY = Math.max(0, wpGridView.contentHeight + wpGridView.bottomMargin - wpGridView.height);
                            wpGridView.contentY = Math.max(0, Math.min(maxY, wpGridView.contentY - step));
                        }
                    }

                    delegate: Item {
                        id: wpCell

                        required property var modelData
                        required property int index

                        width: wpGridView.cellWidth
                        height: wpGridView.cellHeight

                        Item {
                            id: wpItemCard

                            readonly property bool isSelected: Config.wallpaperCleanPath === wpCell.modelData.path
                            readonly property int cardRadius: Config.m3ItemRadius

                            anchors.fill: parent
                            anchors.margins: wpGridView.halfGap

                            // Rounded Image Container with true OpacityMask clipping (no scale/zoom)
                            Item {
                                id: maskedLayer
                                anchors.fill: parent
                                visible: false

                                Rectangle {
                                    anchors.fill: parent
                                    color: Colors.m3SurfaceContainer

                                    Text {
                                        visible: cardImg.status !== Image.Ready
                                        anchors.centerIn: parent
                                        text: "wallpaper"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 30
                                        color: Qt.alpha(Colors.cfg.primary, 0.35)
                                    }
                                }

                                Image {
                                    id: cardImg
                                    anchors.fill: parent
                                    source: Config.toFileUrl(wpCell.modelData.path)
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
                                    asynchronous: true
                                    smooth: true
                                    mipmap: true
                                }

                                // Subtle bottom gradient + clean filename ONLY on hover (120ms OutCubic)
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 44
                                    opacity: cardMouse.containsMouse ? 1.0 : 0.0

                                    Behavior on opacity {
                                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                                    }

                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.72) }
                                    }

                                    Text {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        anchors.bottomMargin: 8
                                        text: wallpaperPickerModalRoot.cleanWallpaperName(wpCell.modelData.name)
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            Rectangle {
                                id: cardMask
                                anchors.fill: parent
                                radius: wpItemCard.cardRadius
                                visible: false
                            }

                            OpacityMask {
                                anchors.fill: parent
                                source: maskedLayer
                                maskSource: cardMask
                            }

                            // Clean selection border (2px primary) & subtle tonal hover outline (1.5px, 120ms)
                            Rectangle {
                                anchors.fill: parent
                                radius: wpItemCard.cardRadius
                                color: "transparent"
                                border.color: wpItemCard.isSelected
                                    ? Colors.cfg.primary
                                    : (cardMouse.containsMouse ? Qt.alpha(Colors.cfg.primary, 0.55) : "transparent")
                                border.width: wpItemCard.isSelected ? 2 : (cardMouse.containsMouse ? 1.5 : 0)

                                Behavior on border.color {
                                    ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                                }
                            }

                            // Selection Checkmark Badge (top-right)
                            Rectangle {
                                visible: wpItemCard.isSelected
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 8
                                width: 24
                                height: 24
                                radius: 12
                                color: Colors.cfg.primary

                                Text {
                                    anchors.centerIn: parent
                                    text: "check"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    font.bold: true
                                    color: Colors.cfg.on_primary
                                }
                            }

                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Config.cfg.wallpaper = wpCell.modelData.path;
                                    Config.save();
                                    if (Config.cfg.colorsAutoGenerate)
                                        Colors.generateDynamicColors(wpCell.modelData.path, Config.cfg.isDarkMode, Config.cfg.scheme);
                                    root.showToast(qsTr("Wallpaper applied: ") + wallpaperPickerModalRoot.cleanWallpaperName(wpCell.modelData.name), "wallpaper");
                                }
                            }
                        }
                    }
                }

                // Soft bottom scroll fade matching modal base surface
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 36
                    z: 5
                    visible: wpGridView.visible && (wpGridView.contentY + wpGridView.height < wpGridView.contentHeight + wpGridView.bottomMargin - 4)

                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Colors.m3Surface }
                    }
                }
            }
        }
    }
}
