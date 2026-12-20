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

        // Left Column (~55%): 16:9-proportioned Wallpaper Preview with concave top-left avatar cutout
        Item {
            id: previewBackground
            Layout.fillWidth: true
            Layout.preferredWidth: 55
            Layout.fillHeight: true

            readonly property real avatarSize: 60
            readonly property real avatarOffset: 2
            readonly property real avatarCenter: avatarOffset + avatarSize * 0.5
            readonly property real cutoutRadius: avatarSize * 0.5 + 9

            // High-precision C1-continuous concave top-left cutout mask
            Canvas {
                id: wallpaperMaskCanvas
                anchors.fill: parent
                visible: false
                antialiasing: true
                renderTarget: Canvas.FramebufferObject

                readonly property real cardRad: Config.m3CardRadius
                onCardRadChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    var w = width;
                    var h = height;
                    if (w <= 0 || h <= 0)
                        return;

                    var R = Math.max(0, Math.min(cardRad, Math.min(w, h) * 0.25));
                    var cx = previewBackground.avatarCenter;
                    var cy = previewBackground.avatarCenter;
                    var rCut = previewBackground.cutoutRadius;
                    var f = Math.max(6, Math.min(18, R > 0 ? R : 8));
                    var dist = rCut + f;

                    var dyT = cy - f;
                    var tx = cx + Math.sqrt(Math.max(0, dist * dist - dyT * dyT));
                    var ty = f;

                    var dxL = cx - f;
                    var lx = f;
                    var ly = cy + Math.sqrt(Math.max(0, dist * dist - dxL * dxL));

                    var angLC = Math.atan2(cy - ly, cx - lx);
                    var angCL = Math.atan2(ly - cy, lx - cx);
                    var angCT = Math.atan2(ty - cy, tx - cx);
                    var angTC = Math.atan2(cy - ty, cx - tx);

                    ctx.fillStyle = "#ffffff";
                    ctx.beginPath();
                    ctx.moveTo(tx, 0);
                    ctx.lineTo(w - R, 0);
                    if (R > 0)
                        ctx.arc(w - R, R, R, -Math.PI / 2, 0, false);
                    ctx.lineTo(w, h - R);
                    if (R > 0)
                        ctx.arc(w - R, h - R, R, 0, Math.PI / 2, false);
                    ctx.lineTo(R, h);
                    if (R > 0)
                        ctx.arc(R, h - R, R, Math.PI / 2, Math.PI, false);
                    ctx.lineTo(0, ly);
                    // Left convex shoulder -> concave avatar scoop -> top convex shoulder
                    ctx.arc(lx, ly, f, Math.PI, angLC, false);
                    ctx.arc(cx, cy, rCut, angCL, angCT, true);
                    ctx.arc(tx, ty, f, angTC, -Math.PI / 2, false);
                    ctx.closePath();
                    ctx.fill();
                }
            }

            // Masked wallpaper surface (fallback + live wallpaper + hover veil)
            Item {
                id: wallpaperSurface
                anchors.fill: parent
                visible: false

                Rectangle {
                    anchors.fill: parent
                    color: Colors.m3SurfaceContainer

                    Text {
                        visible: wallpaperThumbnail.status !== Image.Ready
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
                    sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
                    asynchronous: true
                    smooth: true
                    mipmap: true
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.28)
                    opacity: (previewMouse.containsMouse && !avatarMouse.containsMouse) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }
            }

            OpacityMask {
                anchors.fill: parent
                source: wallpaperSurface
                maskSource: wallpaperMaskCanvas
                cached: false
            }

            // Change Wallpaper pill with dark translucent background for reliable contrast on any wallpaper
            Rectangle {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 12
                z: 5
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

            // Top-left Profile Avatar nestled inside the concave wallpaper cutout
            Item {
                x: previewBackground.avatarOffset
                y: previewBackground.avatarOffset
                width: previewBackground.avatarSize
                height: previewBackground.avatarSize
                z: 10
                scale: avatarMouse.pressed ? 0.94 : (avatarMouse.containsMouse ? 1.05 : 1)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Colors.m3SurfaceContainerHigh
                    border.color: avatarMouse.containsMouse ? root.color1 : Qt.alpha(Colors.cfg.primary, 0.28)
                    border.width: 2
                    clip: true

                    Image {
                        id: avatarImg
                        anchors.fill: parent
                        source: tabRoot.avatarSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        mipmap: true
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
                        font.pixelSize: 28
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
                            font.pixelSize: 18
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
