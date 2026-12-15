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
    spacing: 22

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

    SettingSectionHeader {
        icon: "palette"
        title: qsTr("Appearance")
        description: qsTr("Wallpaper, color mode, themes, bar, launcher, and window styling")
    }

    // Inline Light Mode / Dark Mode selector — M3 Expressive Segmented
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 68
        spacing: 3

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            topLeftRadius: Config.m3ClampedCardRadius(height)
            bottomLeftRadius: Config.m3ClampedCardRadius(height)
            topRightRadius: Config.m3SegmentHorizontalInnerRadius
            bottomRightRadius: Config.m3SegmentHorizontalInnerRadius
            color: !Config.cfg.isDarkMode
                ? Colors.m3SecondaryContainer
                : (lightModeH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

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

            RowLayout {
                anchors.centerIn: parent
                spacing: 10

                Text {
                    text: "light_mode"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 22
                    color: !Config.cfg.isDarkMode ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }

                Text {
                    text: qsTr("Light Mode")
                    font.family: "Google Sans"
                    font.pixelSize: 14
                    font.bold: true
                    color: !Config.cfg.isDarkMode ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            topLeftRadius: Config.m3SegmentHorizontalInnerRadius
            bottomLeftRadius: Config.m3SegmentHorizontalInnerRadius
            topRightRadius: Config.m3ClampedCardRadius(height)
            bottomRightRadius: Config.m3ClampedCardRadius(height)
            color: Config.cfg.isDarkMode
                ? Colors.m3SecondaryContainer
                : (darkModeH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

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

            RowLayout {
                anchors.centerIn: parent
                spacing: 10

                Text {
                    text: "dark_mode"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 22
                    color: Config.cfg.isDarkMode ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }

                Text {
                    text: qsTr("Dark Mode")
                    font.family: "Google Sans"
                    font.pixelSize: 14
                    font.bold: true
                    color: Config.cfg.isDarkMode ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                }
            }
        }
    }

    // Inline Wallpaper Preview + Profile Avatar Card
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 184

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
                    font.pixelSize: 42
                    color: Qt.alpha(root.color1, 0.4)
                }
            }

            Image {
                id: wallpaperThumbnail
                anchors.fill: parent
                source: Config.wallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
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
                color: Qt.rgba(0, 0, 0, 0.36)
                opacity: previewMouse.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 12
                implicitHeight: 30
                implicitWidth: changeWpRow.implicitWidth + 20
                radius: 15
                color: Qt.alpha(root.color1, 0.92)
                opacity: (previewMouse.containsMouse && !avatarMouse.containsMouse) ? 1 : 0.9

                RowLayout {
                    id: changeWpRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: "wallpaper"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: root.foreground
                    }

                    Text {
                        text: qsTr("Change Wallpaper")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.bold: true
                        color: root.foreground
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 12
                implicitHeight: 28
                implicitWidth: Math.min(parent.width - 24, currentWpLabel.implicitWidth + 44)
                radius: 14
                color: Qt.alpha("#000000", 0.65)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6

                    Text {
                        text: "wallpaper"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        color: root.color1
                    }

                    Text {
                        id: currentWpLabel
                        Layout.fillWidth: true
                        text: Config.wallpaperCleanPath ? Config.wallpaperCleanPath.split('/').pop() : qsTr("No wallpaper selected")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.bold: true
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

            Item {
                anchors.centerIn: parent
                width: 78
                height: 78
                z: 10
                scale: avatarMouse.pressed ? 0.94 : (avatarMouse.containsMouse ? 1.05 : 1)
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Colors.cfg.surfaceContainer
                    border.color: avatarMouse.containsMouse ? root.color1 : root.surface
                    border.width: 3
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
                        font.pixelSize: 38
                        color: root.color1
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Qt.rgba(0, 0, 0, 0.48)
                        opacity: avatarMouse.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: "photo_camera"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 22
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

    // Inline Wallpaper Folder & Transition Controls
    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "folder"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 20
                color: root.color1
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: qsTr("Wallpaper Folder")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: root.textBright
                }

                Text {
                    text: (Config.cfg && Config.cfg.wallpaperFolder) ? Config.cfg.wallpaperFolder : "/Pictures/Wallpapers"
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    color: root.textMuted
                    elide: Text.ElideMiddle
                    Layout.fillWidth: true
                }
            }

            SettingButton {
                icon: "folder_open"
                text: qsTr("Browse")
                variant: "secondary"
                compact: true
                onClicked: root.selectFolderProc.running = true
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

        SettingDivider {}

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: qsTr("Wallpaper Transition")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.bold: true
                color: root.textBright
                Layout.fillWidth: true
            }

            Text {
                text: ((Config.cfg && Config.cfg.wallpaperAnimation) ? Config.cfg.wallpaperAnimation : "wave").toUpperCase()
                font.family: "Google Sans"
                font.pixelSize: 10
                font.bold: true
                color: root.color1
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: ["fade", "wipe", "wave", "grow", "center", "outer", "left", "right", "top", "bottom", "simple", "random"]

                delegate: Rectangle {
                    required property string modelData
                    readonly property bool isSelected: ((Config.cfg && Config.cfg.wallpaperAnimation) ? Config.cfg.wallpaperAnimation : "wave") === modelData

                    implicitHeight: 30
                    implicitWidth: animLbl.implicitWidth + 22
                    radius: Config.m3PillRadius(height)
                    color: isSelected
                        ? Colors.m3SecondaryContainer
                        : (animHover.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.08) : Colors.m3SurfaceContainerHigh)

                    Behavior on color { ColorAnimation { duration: 150 } }

                    Text {
                        id: animLbl
                        anchors.centerIn: parent
                        text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.bold: isSelected
                        color: isSelected ? Colors.m3OnSecondaryContainer : Colors.cfg.text
                    }

                    HoverHandler { id: animHover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Config.cfg.wallpaperAnimation = modelData;
                            Config.save();
                        }
                    }
                }
            }
        }

        SettingSlider {
            title: qsTr("Transition Duration")
            from: 0.5
            to: 5
            stepSize: 0.25
            value: (Config.cfg && Config.cfg.wallpaperAnimationDuration !== undefined) ? Config.cfg.wallpaperAnimationDuration : 1
            customValueText: (((Config.cfg && Config.cfg.wallpaperAnimationDuration !== undefined) ? Config.cfg.wallpaperAnimationDuration : 1)).toFixed(2) + "s"
            showReset: true
            resetValue: 1
            onValueModified: (val) => {
                Config.cfg.wallpaperAnimationDuration = Math.round(val * 100) / 100;
                Config.saveDebounced(100);
            }
            onValueCommitted: (val) => {
                Config.cfg.wallpaperAnimationDuration = Math.round(val * 100) / 100;
                Config.save();
            }
        }
    }

    // Drill-down subpages group
    SettingNavGroup {
        SettingNavItem {
            icon: "color_lens"
            title: qsTr("Colors")
            description: qsTr("Dynamic Material You auto-theme, base16 palettes, and accents")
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
            icon: "space_bar"
            title: qsTr("Bar")
            description: qsTr("Layout, position, widgets, capsules, and melt effects")
            statusText: Config.barPosition ? Config.barPosition.charAt(0).toUpperCase() + Config.barPosition.slice(1) : ""
            onClicked: root.pushSubpage("bar", qsTr("Bar"), "space_bar")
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
            description: qsTr("Hyprland gaps, borders, shadows, and tiling layout")
            onClicked: root.pushSubpage("windows", qsTr("Windows"), "space_dashboard")
        }

        SettingNavItem {
            icon: "tune"
            title: qsTr("Advanced")
            description: qsTr("Interface opacity, blur glassmorphism, corner curvature, and GTK style")
            showDivider: false
            onClicked: root.pushSubpage("appearance_advanced", qsTr("Advanced"), "tune")
        }
    }
}

