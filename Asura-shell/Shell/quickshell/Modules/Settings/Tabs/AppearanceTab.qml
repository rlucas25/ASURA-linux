import "../Components"
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Components
import qs.Services

ColumnLayout {
    id: tabRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property int avatarVersion: 0
    readonly property string avatarSource: {
        var v = tabRoot.avatarVersion;
        var home = Quickshell.env("HOME") || "";
        return "file://" + home + "/.face.icon?v=" + v;
    }

    Layout.fillWidth: true
    Layout.rightMargin: 10
    spacing: 18

    Process {
        id: selectAvatarProc
        command: ["bash", "-c", "img=$(zenity --file-selection --title='Select Profile Picture' --file-filter='Images | *.png *.jpg *.jpeg *.webp *.svg' 2>/dev/null); if [ -n \"$img\" ] && [ -f \"$img\" ]; then cp \"$img\" \"$HOME/.face.icon\" && echo OK; fi"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text && this.text.trim() === "OK") {
                    tabRoot.avatarVersion++;
                    root.showToast(qsTr("Profile picture updated"), "account_circle");
                }
            }
        }
    }

    // Main Page Header (reserved exclusively for page title)
    SettingSectionHeader {
        icon: "palette"
        title: qsTr("Appearance")
        description: qsTr("Wallpaper, color mode, themes, bar, launcher, and window styling")
    }

    // Unified 2-Column Hero Section (~55% Wallpaper Preview | ~45% Color Mode + Wallpaper Folder)
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 204
        spacing: 12

        // Left Column (~55%): 16:9-proportioned Wallpaper Preview + Avatar
        Item {
            Layout.fillWidth: true
            Layout.preferredWidth: 55
            Layout.fillHeight: true

            Rectangle {
                id: previewBackground
                anchors.fill: parent
                radius: Config.m3CardRadius
                color: Colors.m3SurfaceContainer
                clip: true

                Rectangle {
                    anchors.fill: parent
                    radius: Config.m3CardRadius
                    color: Colors.m3SurfaceContainer
                    visible: wallpaperThumbnail.status !== Image.Ready

                    Text {
                        anchors.centerIn: parent
                        text: "wallpaper"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 40
                        color: Qt.alpha(root.color1, 0.4)
                    }
                }

                Image {
                    id: wallpaperThumbnail
                    anchors.fill: parent
                    source: Config.wallpaperUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    visible: false
                }

                OpacityMask {
                    anchors.fill: wallpaperThumbnail
                    source: wallpaperThumbnail
                    maskSource: Rectangle {
                        width: previewBackground.width
                        height: previewBackground.height
                        radius: Config.m3CardRadius
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Config.m3CardRadius
                    color: Qt.rgba(0, 0, 0, 0.28)
                    opacity: previewMouse.containsMouse ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                // Change Wallpaper pill with dark translucent background for reliable contrast on any wallpaper
                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 12
                    implicitHeight: 30
                    implicitWidth: changeWpRow.implicitWidth + 22
                    radius: Config.m3PillRadius(implicitHeight)
                    color: (previewMouse.containsMouse && !avatarMouse.containsMouse)
                        ? Qt.alpha("#111318", 0.92)
                        : Qt.alpha("#111318", 0.80)

                    Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                    RowLayout {
                        id: changeWpRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "wallpaper"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            color: "#ffffff"
                        }

                        Text {
                            text: qsTr("Change Wallpaper")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: "#ffffff"
                        }
                    }
                }

                // Bottom-left discrete filename pill
                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 12
                    implicitHeight: 28
                    implicitWidth: Math.min(parent.width - 24, currentWpLabel.implicitWidth + 46)
                    radius: Config.m3PillRadius(implicitHeight)
                    color: Qt.alpha("#111318", 0.80)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 6

                        Text {
                            text: "image"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: Qt.alpha("#ffffff", 0.88)
                        }

                        Text {
                            id: currentWpLabel
                            Layout.fillWidth: true
                            text: Config.wallpaperCleanPath ? Config.wallpaperCleanPath.split('/').pop() : qsTr("No wallpaper selected")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: "#ffffff"
                            elide: Text.ElideMiddle
                        }
                    }
                }

                MouseArea {
                    id: previewMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root && typeof root.openWallpaperPicker === "function")
                            root.openWallpaperPicker();
                    }
                }

                // Centered Profile Avatar
                Item {
                    anchors.centerIn: parent
                    width: 68
                    height: 68
                    z: 10
                    scale: avatarMouse.pressed ? 0.94 : (avatarMouse.containsMouse ? 1.04 : 1)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Colors.m3SurfaceContainer
                        border.color: avatarMouse.containsMouse ? root.color1 : Qt.alpha("#111318", 0.75)
                        border.width: 2
                        clip: true

                        Image {
                            id: avatarImg
                            anchors.fill: parent
                            source: tabRoot.avatarSource
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            visible: false
                            onStatusChanged: {
                                if (status === Image.Error && source.toString().indexOf(".face.icon") !== -1) {
                                    if (typeof Quickshell.shellPath === "function")
                                        source = Quickshell.shellPath("Assets/default_user.png");
                                }
                            }
                        }

                        Rectangle {
                            id: avatarMask
                            anchors.fill: parent
                            radius: width / 2
                            visible: false
                        }

                        OpacityMask {
                            anchors.fill: avatarImg
                            source: avatarImg
                            maskSource: avatarMask
                            visible: avatarImg.status === Image.Ready
                        }

                        Text {
                            visible: avatarImg.status !== Image.Ready
                            anchors.centerIn: parent
                            text: "person"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 32
                            color: root.color1
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: Qt.rgba(0, 0, 0, 0.48)
                            opacity: avatarMouse.containsMouse ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: "photo_camera"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 20
                                color: "#ffffff"
                            }
                        }
                    }

                    MouseArea {
                        id: avatarMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            selectAvatarProc.running = false;
                            selectAvatarProc.running = true;
                        }
                    }
                }
            }
        }

        // Right Column (~45%): Compact Light/Dark Mode Selector (top) + Wallpaper Folder (bottom)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 45
            Layout.fillHeight: true
            spacing: 10

            // Top: Light / Dark Mode Segmented Selector (symmetric 50/50 split, dynamic M3 curvature)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    topLeftRadius: Config.m3CardRadius
                    bottomLeftRadius: Config.m3CardRadius
                    topRightRadius: Config.m3SegmentHorizontalInnerRadius
                    bottomRightRadius: Config.m3SegmentHorizontalInnerRadius
                    color: !Config.cfg.isDarkMode
                        ? Colors.m3SecondaryContainer
                        : (lightModeH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    HoverHandler { id: lightModeH }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (Config.cfg.isDarkMode) {
                                Config.cfg.isDarkMode = false;
                                Config.save();
                                if (Config.cfg.colorsAutoGenerate && Config.cfg.wallpaper)
                                    Colors.generateDynamicColors(Config.cfg.wallpaper, false, Config.cfg.scheme);
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "light_mode"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 22
                            color: !Config.cfg.isDarkMode ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: qsTr("Light Mode")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: !Config.cfg.isDarkMode ? Font.DemiBold : Font.Medium
                            color: !Config.cfg.isDarkMode ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    topLeftRadius: Config.m3SegmentHorizontalInnerRadius
                    bottomLeftRadius: Config.m3SegmentHorizontalInnerRadius
                    topRightRadius: Config.m3CardRadius
                    bottomRightRadius: Config.m3CardRadius
                    color: Config.cfg.isDarkMode
                        ? Colors.m3SecondaryContainer
                        : (darkModeH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    HoverHandler { id: darkModeH }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!Config.cfg.isDarkMode) {
                                Config.cfg.isDarkMode = true;
                                Config.save();
                                if (Config.cfg.colorsAutoGenerate && Config.cfg.wallpaper)
                                    Colors.generateDynamicColors(Config.cfg.wallpaper, true, Config.cfg.scheme);
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "dark_mode"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 22
                            color: Config.cfg.isDarkMode ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: qsTr("Dark Mode")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Config.cfg.isDarkMode ? Font.DemiBold : Font.Medium
                            color: Config.cfg.isDarkMode ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }
                    }
                }
            }

            // Bottom: Compact Wallpaper Folder Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                radius: Config.m3CardRadius
                color: Colors.m3SurfaceContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 10

                    Rectangle {
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: 17
                        color: Colors.m3IconContainer

                        Text {
                            anchors.centerIn: parent
                            text: "folder"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: root.color1
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: qsTr("Wallpaper Folder")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: root.textBright
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (Config.cfg && Config.cfg.wallpaperFolder) ? Config.cfg.wallpaperFolder : "/Pictures/Wallpapers"
                            font.family: "Google Sans"
                            font.pixelSize: 10
                            color: root.textMuted
                            elide: Text.ElideMiddle
                        }
                    }

                    Rectangle {
                        id: browseFolderBtn
                        implicitWidth: browseBtnRow.implicitWidth + 22
                        implicitHeight: 32
                        radius: Config.m3PillRadius(implicitHeight)
                        color: browseBtnH.hovered ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                        Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                        HoverHandler { id: browseBtnH }

                        RowLayout {
                            id: browseBtnRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "folder_open"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 15
                                color: browseBtnH.hovered ? Colors.m3OnSecondaryContainer : root.textColor
                            }

                            Text {
                                text: qsTr("Browse")
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: browseBtnH.hovered ? Colors.m3OnSecondaryContainer : root.textBright
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectFolderProc.running = true
                        }
                    }

                    SettingButton {
                        visible: Config.cfg && Config.cfg.wallpaperFolder && Config.cfg.wallpaperFolder !== "/Pictures/Wallpapers"
                        icon: "restart_alt"
                        variant: "secondary"
                        compact: true
                        onClicked: {
                            Config.cfg.wallpaperFolder = "/Pictures/Wallpapers";
                            Config.save();
                            root.refreshWallpapers();
                        }
                    }
                }
            }
        }
    }

    // Priority Drill-down Submenus (accessible right below Hero section)
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            text: qsTr("Customization")
            font.family: "Google Sans"
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: root.textMuted
            Layout.leftMargin: 4
        }

        SettingNavGroup {
            SettingNavItem {
                icon: "color_lens"
                title: qsTr("Colors")
                description: qsTr("Adaptive wallpaper colors, color palettes, and accent tones")
                statusText: (Config.cfg && Config.cfg.colorsAutoGenerate) ? qsTr("Dynamic") : (Config.cfg && Config.cfg.theme ? Config.cfg.theme : "")
                onClicked: root.pushSubpage("colors", qsTr("Colors"), "color_lens")
            }

            SettingNavItem {
                icon: "format_paint"
                title: qsTr("App auto theming")
                description: qsTr("Template color sync for terminal, editors, and desktop apps")
                statusText: qsTr("%1 active").arg(root.activeTemplatesCount)
                onClicked: root.pushSubpage("apptheming", qsTr("App auto theming"), "format_paint")
            }

            SettingNavItem {
                icon: "toolbar"
                title: qsTr("Bar")
                description: qsTr("Layout, position, applets, capsules, and melt effects")
                statusText: Config.barPosition ? Config.barPosition.charAt(0).toUpperCase() + Config.barPosition.slice(1) : ""
                onClicked: root.pushSubpage("bar", qsTr("Bar"), "toolbar")
            }

            SettingNavItem {
                icon: "dock_to_bottom"
                title: qsTr("Dock")
                description: qsTr("Floating application dock, edge position, auto-hide, and pinned apps")
                statusText: Config.dockEnabled
                    ? (Config.dockPosition.charAt(0).toUpperCase() + Config.dockPosition.slice(1))
                    : qsTr("Off")
                onClicked: root.pushSubpage("dock", qsTr("Dock"), "dock_to_bottom")
            }

            SettingNavItem {
                icon: "rocket_launch"
                title: qsTr("App Launcher")
                description: qsTr("Launcher style, position, calculator, and command prefixes")
                onClicked: root.pushSubpage("launcher", qsTr("App Launcher"), "rocket_launch")
            }

            SettingNavItem {
                icon: "space_dashboard"
                title: qsTr("Windows")
                description: qsTr("Window spacing, borders, shadows, and tiling layout")
                onClicked: root.pushSubpage("windows", qsTr("Windows"), "space_dashboard")
            }

            SettingNavItem {
                icon: "tune"
                title: qsTr("Advanced")
                description: qsTr("Wallpaper transitions, corner curvature, and app style")
                showDivider: false
                onClicked: root.pushSubpage("appearance_advanced", qsTr("Advanced"), "tune")
            }
        }
    }

    // Glassmorphism & Translucency (discrete section label + M3 card)
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            text: qsTr("Glassmorphism & Translucency")
            font.family: "Google Sans"
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: root.textMuted
            Layout.leftMargin: 4
        }

        SettingCard {
            SettingSlider {
                title: qsTr("General Interface Opacity")
                description: qsTr("Adjust window transparency across the interface")
                value: Config.effectiveGeneralOpacity
                from: 0.3
                to: 1
                stepSize: 0.01
                showReset: true
                resetValue: 0.85
                customValueText: Math.round(Config.effectiveGeneralOpacity * 100) + "%"
                onValueModified: (val) => {
                    Config.cfg.generalOpacity = val;
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.generalOpacity = val;
                    Config.save();
                }
            }

            SettingDivider {}

            SettingToggle {
                title: qsTr("Interface Blur (Glassmorphism)")
                description: qsTr("Soften backgrounds behind menus and panels")
                checked: (Config.cfg && Config.cfg.blurEnabled !== undefined) ? Config.cfg.blurEnabled : true
                onToggled: (newState) => {
                    Config.cfg.blurEnabled = newState;
                    Config.save();
                    BlurService.applyBlur(newState, Config.effectiveBlurStrength);
                }
            }

            SettingSlider {
                id: blurStrengthSlider

                readonly property int minBlur: 2
                readonly property int maxBlur: 24
                readonly property int currentBlurSize: {
                    var st = Config.effectiveBlurStrength;
                    if (st === "light") return 4;
                    if (st === "balanced") return 10;
                    if (st === "strong") return 16;
                    if (st === "maximum") return 22;
                    var num = parseInt(st);
                    return (!isNaN(num) && num > 0) ? Math.max(minBlur, Math.min(maxBlur, num)) : 3;
                }

                visible: Config.cfg && (Config.cfg.blurEnabled === undefined || Config.cfg.blurEnabled)
                title: qsTr("Blur Intensity")
                value: currentBlurSize
                from: minBlur
                to: maxBlur
                stepSize: 1
                unit: "px"
                showReset: true
                resetValue: 3
                onValueModified: (val) => {
                    Config.cfg.blurStrength = String(Math.round(val));
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.blurStrength = String(Math.round(val));
                    Config.save();
                    BlurService.applyBlur(true, String(Math.round(val)));
                }
            }
        }
    }
}
