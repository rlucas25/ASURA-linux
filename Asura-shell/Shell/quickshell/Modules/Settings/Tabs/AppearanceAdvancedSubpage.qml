import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Components
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    Layout.fillWidth: true
    spacing: 22

    SettingSectionHeader {
        icon: "animation"
        title: qsTr("Wallpaper Transition")
        description: qsTr("Transition animation style and duration when switching wallpapers")
    }

    SettingCard {
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: qsTr("Transition Style")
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

        SettingDivider {}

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

    SettingSectionHeader {
        icon: "rounded_corner"
        title: qsTr("Shapes & Curvature Geometry")
        description: qsTr("Corner roundness for all shell menus, launchers, notifications, and floating windows")
    }

    SettingCard {
        SettingSlider {
            title: qsTr("General Corner Curvature")
            value: Config.effectiveGeneralRadius
            from: 0
            to: 36
            stepSize: 1
            unit: "px"
            showReset: true
            resetValue: 20
            onValueModified: (val) => {
                Config.cfg.generalRadius = Math.round(val);
                Config.saveDebounced(80);
            }
            onValueCommitted: (val) => {
                Config.cfg.generalRadius = Math.round(val);
                Config.save();
            }
        }

        SettingPills {
            currentValue: Config.effectiveGeneralRadius
            model: [
                { "label": qsTr("Sharp"), "val": 0 },
                { "label": qsTr("Subtle"), "val": 10 },
                { "label": qsTr("Modern"), "val": 20 },
                { "label": qsTr("Smooth"), "val": 28 },
                { "label": qsTr("Pill"), "val": 36 }
            ]
            onSelected: (val) => {
                Config.cfg.generalRadius = val;
                Config.save();
            }
        }
    }

    Component.onCompleted: {
        GtkThemeService.refresh();
    }

    SettingSectionHeader {
        icon: "palette"
        title: qsTr("System Styling")
        description: qsTr("Application styles, icon packs, mouse cursors, and system fonts")
    }

    SettingNavGroup {
        SettingNavItem {
            icon: "style"
            title: qsTr("App Style")
            description: qsTr("Application theme, toolbars, and control icons")
            statusText: GtkThemeService.gtkTheme || ""
            isFirstInGroup: true
            isLastInGroup: false
            onClicked: root.pushSubpage("advanced_app_style", qsTr("App Style"), "style")
        }

        SettingNavItem {
            icon: "apps"
            title: qsTr("Icon Theme")
            description: qsTr("Desktop and application icon packs")
            statusText: GtkThemeService.iconTheme || ""
            isFirstInGroup: false
            isLastInGroup: false
            onClicked: root.pushSubpage("advanced_icon_theme", qsTr("Icon Theme"), "apps")
        }

        SettingNavItem {
            icon: "mouse"
            title: qsTr("Mouse Cursor")
            description: qsTr("Pointer theme and cursor size")
            statusText: (GtkThemeService.cursorTheme || "Bibata-Modern-Ice") + " • " + GtkThemeService.cursorSize + " px"
            isFirstInGroup: false
            isLastInGroup: false
            onClicked: root.pushSubpage("advanced_mouse_cursor", qsTr("Mouse Cursor"), "mouse")
        }

        SettingNavItem {
            icon: "font_download"
            title: qsTr("System Font")
            description: qsTr("Interface typeface, scaling, and rendering")
            statusText: (GtkThemeService.fontFamily || "Roboto Flex") + " • " + GtkThemeService.fontSize + " pt"
            isFirstInGroup: false
            isLastInGroup: true
            onClicked: root.pushSubpage("advanced_system_font", qsTr("System Font"), "font_download")
        }
    }
}

