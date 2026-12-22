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

    Layout.fillWidth: true
    spacing: 22

    // Bar Layout & Positioning
    SettingSectionHeader {
        id: sec1Header

        icon: "space_bar"
        title: qsTr("Bar Layout & Positioning")
        description: qsTr("Edge anchor, display mode, thickness, and desktop space")
        collapsible: true
        hint: qsTr("Position the bar on your display edge, adjust thickness, and configure desktop space reservations")
        targetContent: sec1Content
    }

    ColumnLayout {
        id: sec1Content

        Layout.fillWidth: true
        spacing: 12

        SettingCard {
            SettingPills {
                icon: "desktop_windows"
                title: qsTr("Screen Edge Position")
                hint: qsTr("Anchors the bar to top, bottom, left or right edge of your monitor")
                currentValue: Config.barPosition
                model: [{
                    "id": "top",
                    "label": qsTr("Top (Default)"),
                    "icon": "arrow_upward"
                }, {
                    "id": "bottom",
                    "label": qsTr("Bottom"),
                    "icon": "arrow_downward"
                }, {
                    "id": "left",
                    "label": qsTr("Left"),
                    "icon": "arrow_back"
                }, {
                    "id": "right",
                    "label": qsTr("Right"),
                    "icon": "arrow_forward"
                }]
                onSelected: (val) => {
                    Config.cfg.barPosition = val;
                    Config.save();
                }
            }

            SettingDivider {
            }

            SettingPills {
                icon: "dock"
                title: qsTr("Bar Display Style")
                hint: qsTr("Switch between single continuous bar, floating island or individual applet capsules")
                currentValue: Config.cfg ? Config.cfg.barMode : 1
                model: [{
                    "id": 1,
                    "label": qsTr("Full Screen"),
                    "icon": "fullscreen"
                }, {
                    "id": 0,
                    "label": qsTr("Island"),
                    "icon": "crop_landscape"
                }, {
                    "id": 2,
                    "label": qsTr("Capsules"),
                    "icon": "view_column"
                }]
                onSelected: (val) => {
                    Config.cfg.barMode = val;
                    Config.save();
                }
            }

            SettingDivider {
            }

            SettingSlider {
                title: qsTr("Bar Thickness")
                hint: qsTr("Controls overall bar thickness in pixels")
                from: 24
                to: 54
                stepSize: 2
                value: Config.effectiveBarThickness
                unit: "px"
                showReset: true
                resetValue: 36
                onValueModified: (val) => {
                    Config.cfg.barThickness = Math.round(val);
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.barThickness = Math.round(val);
                    Config.save();
                }
            }

            SettingDivider {
            }

            SettingSlider {
                title: qsTr("Bar Icon Scale")
                hint: qsTr("Scales applet glyphs and icons without altering the bar outer dimensions")
                from: 0.7
                to: 1.4
                stepSize: 0.05
                value: Config.effectiveBarIconScale
                customValueText: Math.round(Config.effectiveBarIconScale * 100) + "%"
                showReset: true
                resetValue: 1
                onValueModified: (val) => {
                    Config.cfg.barIconScale = Math.round(val * 100) / 100;
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.barIconScale = Math.round(val * 100) / 100;
                    Config.save();
                }
            }

            SettingDivider {
                visible: Config.cfg && Config.cfg.barMode === 0
            }

            SettingSlider {
                visible: Config.cfg && Config.cfg.barMode === 0
                title: qsTr("Island Width Proportion")
                hint: qsTr("Proportion of screen width occupied by the floating island")
                from: 0.4
                to: 1
                stepSize: 0.01
                value: (Config.cfg && Config.cfg.widthS !== undefined) ? Config.cfg.widthS : 0.85
                customValueText: Math.round(((Config.cfg && Config.cfg.widthS !== undefined) ? Config.cfg.widthS : 0.85) * 100) + "%"
                showReset: true
                resetValue: 0.85
                onValueModified: (val) => {
                    Config.cfg.widthS = Math.round(val * 100) / 100;
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.widthS = Math.round(val * 100) / 100;
                    Config.save();
                }
            }

        }

        SettingRow {
            SettingCard {
                Layout.fillWidth: true

                SettingToggle {
                    icon: "desktop_windows"
                    title: qsTr("Exclusive Mode")
                    hint: qsTr("When enabled, windows will not cover the bar when maximized or tiled")
                    checked: Config.cfg ? Config.cfg.exclusiveMode : false
                    onToggled: (val) => {
                        Config.cfg.exclusiveMode = val;
                        Config.save();
                    }
                }

            }

            SettingCard {
                Layout.fillWidth: true

                SettingToggle {
                    icon: "visibility_off"
                    title: qsTr("Auto-Hide Bar")
                    hint: qsTr("Bar hides until you move your cursor to the anchored screen edge")
                    checked: Config.cfg ? Config.cfg.autoHide : false
                    onToggled: (val) => {
                        Config.cfg.autoHide = val;
                        Config.save();
                    }
                }

            }

        }

    }

    // Bar Applets & Capsules
    SettingSectionHeader {
        id: sec4Header

        icon: "widgets"
        title: qsTr("Bar Applets & Capsules")
        description: qsTr("Capsule arrangement, zone placement, and applet catalog")
        collapsible: true
        hint: qsTr("Add, configure, and reorder applets across the left, center, and right capsules")
        targetContent: sec4Content
    }

    ColumnLayout {
        id: sec4Content

        Layout.fillWidth: true
        spacing: 12

        SettingRow {
            SettingCard {
                Layout.fillWidth: true

                SettingToggle {
                    icon: "label"
                    title: qsTr("Hover Labels & Values")
                    hint: qsTr("Reveals descriptive names and numeric stats when mouse hovers over bar items")
                    checked: Config.barWidgetHoverTextEnabled
                    onToggled: (val) => {
                        Config.cfg.barWidgetHoverTextEnabled = val;
                        Config.save();
                    }
                }

            }

            SettingCard {
                Layout.fillWidth: true

                SettingToggle {
                    icon: "touch_app"
                    title: qsTr("Open Menus on Hover")
                    hint: qsTr("Opens Control Panel, Launcher, or applet popups simply by hovering them without clicking")
                    checked: Config.barHoverMenusEnabled
                    onToggled: (val) => {
                        Config.cfg.barHoverMenusEnabled = val;
                        Config.save();
                    }
                }

            }

        }

        Rectangle {
            Layout.fillWidth: true
            radius: Config.m3ContainerRadius
            color: Colors.m3SurfaceContainerLow
            implicitHeight: appletManagerCol.implicitHeight + 36

            ColumnLayout {
                id: appletManagerCol

                anchors.fill: parent
                anchors.margins: 18
                spacing: 16

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: qsTr("Bar Applets Management")
                            font.family: "Google Sans"
                            font.pixelSize: 15
                            font.bold: true
                            color: Colors.cfg.textBright
                        }

                        Text {
                            text: qsTr("Drag to reorder or move between capsules, and use + on any capsule to add applets")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            color: Colors.cfg.textSecondary
                        }

                    }

                    SettingButton {
                        text: qsTr("Reset Defaults")
                        icon: "restart_alt"
                        variant: "ghost"
                        compact: true
                        onClicked: {
                            BarAppletService.resetToDefaults();
                        }
                    }

                }

                Rectangle {
                    visible: root.showAddAppletModal
                    Layout.fillWidth: true
                    radius: Config.m3CardRadius
                    color: Colors.m3SurfaceContainer
                    implicitHeight: addPanelContent.implicitHeight + 32

                    ColumnLayout {
                        id: addPanelContent

                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: qsTr("Select Applet to Add")
                                font.family: "Google Sans"
                                font.pixelSize: 13
                                font.bold: true
                                color: Colors.cfg.textBright
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Text {
                                text: qsTr("Target Zone:")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.bold: true
                                color: Colors.cfg.textSecondary
                            }

                            SettingPills {
                                Layout.fillWidth: false
                                currentValue: root.selectedAddZone
                                model: [{
                                    "id": "left",
                                    "label": qsTr("Left"),
                                    "icon": "\uf7e5"
                                }, {
                                    "id": "center",
                                    "label": qsTr("Center"),
                                    "icon": "\ue00f"
                                }, {
                                    "id": "right",
                                    "label": qsTr("Right"),
                                    "icon": "\uf7e4"
                                }]
                                onSelected: (val) => {
                                    return root.selectedAddZone = val;
                                }
                            }

                            Rectangle {
                                implicitWidth: 30
                                implicitHeight: 30
                                radius: 15
                                color: closeAddH.hovered ? Colors.m3SurfaceContainerHigh : "transparent"

                                Behavior on color { ColorAnimation { duration: 140 } }

                                HoverHandler { id: closeAddH }

                                Text {
                                    anchors.centerIn: parent
                                    text: "close"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    color: closeAddH.hovered ? Colors.cfg.textBright : Colors.cfg.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.showAddAppletModal = false
                                }
                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                spacing: 6

                                Text {
                                    text: "view_column"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: Colors.cfg.primary
                                }

                                Text {
                                    text: qsTr("Status Capsule Applets")
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Colors.cfg.textBright
                                }

                                Text {
                                    text: qsTr("(Groupable into pill capsules)")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.textSecondary
                                }

                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: BarAppletService.availableApplets.filter((w) => {
                                        return w.category === "status_capsule";
                                    })

                                    delegate: Rectangle {
                                        implicitWidth: 164
                                        implicitHeight: 44
                                        radius: Config.m3ItemRadius
                                        color: addStatusH.hovered ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        HoverHandler {
                                            id: addStatusH
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Text {
                                                text: modelData.icon
                                                font.family: "Material Symbols Rounded"
                                                font.pixelSize: 18
                                                color: addStatusH.hovered ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    text: modelData.name
                                                    font.family: "Google Sans"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                    color: addStatusH.hovered ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                Text {
                                                    text: qsTr("Add applet")
                                                    font.family: "Google Sans"
                                                    font.pixelSize: 10
                                                    color: addStatusH.hovered ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                                                }

                                            }

                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                BarAppletService.addApplet(root.selectedAddZone, modelData.type, "status_capsule");
                                            }
                                        }

                                    }

                                }

                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                spacing: 6

                                Text {
                                    text: "widgets"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: Colors.cfg.secondary
                                }

                                Text {
                                    text: qsTr("General Icons")
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Colors.cfg.textBright
                                }

                                Text {
                                    text: qsTr("(Standard bar controls)")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.textSecondary
                                }

                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: BarAppletService.availableApplets.filter((w) => {
                                        return w.category === "general_icons";
                                    })

                                    delegate: Rectangle {
                                        implicitWidth: 164
                                        implicitHeight: 44
                                        radius: Config.m3ItemRadius
                                        color: addGenH.hovered ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        HoverHandler {
                                            id: addGenH
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Text {
                                                text: modelData.icon
                                                font.family: "Material Symbols Rounded"
                                                font.pixelSize: 18
                                                color: addGenH.hovered ? Colors.m3OnSecondaryContainer : Colors.cfg.secondary
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    text: modelData.name
                                                    font.family: "Google Sans"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                    color: addGenH.hovered ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                Text {
                                                    text: qsTr("Add applet")
                                                    font.family: "Google Sans"
                                                    font.pixelSize: 10
                                                    color: addGenH.hovered ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                                                }

                                            }

                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                BarAppletService.addApplet(root.selectedAddZone, modelData.type, "general_icons");
                                            }
                                        }

                                    }

                                }

                            }

                        }

                    }

                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    ZoneAppletsColumn {
                        id: leftZoneCol

                        settingsRoot: tabRoot.settingsRoot
                        zoneName: "left"
                        zoneTitle: qsTr("Left Capsule")
                        zoneIcon: "\uf7e5"
                        appletsList: BarAppletService.leftApplets
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                    }

                    ZoneAppletsColumn {
                        id: centerZoneCol

                        settingsRoot: tabRoot.settingsRoot
                        zoneName: "center"
                        zoneTitle: qsTr("Center Capsule")
                        zoneIcon: "\ue00f"
                        appletsList: BarAppletService.centerApplets
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                    }

                    ZoneAppletsColumn {
                        id: rightZoneCol

                        settingsRoot: tabRoot.settingsRoot
                        zoneName: "right"
                        zoneTitle: qsTr("Right Capsule")
                        zoneIcon: "\uf7e4"
                        appletsList: BarAppletService.rightApplets
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                    }

                }

            }

        }

    }

    // Geometry & Spacing
    SettingSectionHeader {
        id: sec2Header

        icon: "rounded_corner"
        title: qsTr("Geometry & Spacing")
        description: qsTr("Corner curvature, outer margins, paddings, and applet gaps")
        collapsible: true
        hint: qsTr("Configure capsule corner rounding, screen edge gaps, and applet spacing")
        targetContent: sec2Content
    }

    ColumnLayout {
        id: sec2Content

        Layout.fillWidth: true
        spacing: 12

        SettingCard {
            SettingToggle {
                title: qsTr("Sync Bar Curvature with General Setting")
                checked: (Config.cfg && Config.cfg.barFollowsGeneralRadius !== undefined) ? Config.cfg.barFollowsGeneralRadius : true
                onToggled: (val) => {
                    Config.cfg.barFollowsGeneralRadius = val;
                    Config.save();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: Config.cfg && Config.cfg.barFollowsGeneralRadius !== undefined && !Config.cfg.barFollowsGeneralRadius

                SettingDivider {
                }

                SettingSlider {
                    title: qsTr("Bar Outer Corner Radius")
                    from: 0
                    to: 24
                    stepSize: 1
                    value: (Config.cfg && Config.cfg.barCapsuleRadius !== undefined) ? Config.cfg.barCapsuleRadius : 24
                    unit: "px"
                    showReset: true
                    resetValue: 24
                    onValueModified: (val) => {
                        Config.cfg.barCapsuleRadius = Math.round(val);
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.barCapsuleRadius = Math.round(val);
                        Config.save();
                    }
                }

                SettingPills {
                    currentValue: (Config.cfg && Config.cfg.barCapsuleRadius !== undefined) ? Config.cfg.barCapsuleRadius : 24
                    model: [{
                        "label": qsTr("Square"),
                        "val": 0
                    }, {
                        "label": qsTr("Subtle"),
                        "val": 6
                    }, {
                        "label": qsTr("Standard"),
                        "val": 15
                    }, {
                        "label": qsTr("Pill"),
                        "val": 24
                    }]
                    onSelected: (val) => {
                        Config.cfg.barCapsuleRadius = val;
                        Config.save();
                    }
                }

            }

            SettingDivider {
            }

            SettingToggle {
                title: qsTr("Sync Applet Capsules with Bar Curvature")
                checked: (Config.cfg && Config.cfg.barWidgetCapsuleFollowsBarRadius !== undefined) ? Config.cfg.barWidgetCapsuleFollowsBarRadius : true
                onToggled: (val) => {
                    Config.cfg.barWidgetCapsuleFollowsBarRadius = val;
                    Config.save();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: Config.cfg && Config.cfg.barWidgetCapsuleFollowsBarRadius !== undefined && !Config.cfg.barWidgetCapsuleFollowsBarRadius

                SettingDivider {
                }

                SettingSlider {
                    title: qsTr("Applet Capsule Corner Radius")
                    from: 0
                    to: 24
                    stepSize: 1
                    value: (Config.cfg && Config.cfg.barWidgetCapsuleRadius !== undefined) ? Config.cfg.barWidgetCapsuleRadius : 24
                    unit: "px"
                    showReset: true
                    resetValue: 24
                    onValueModified: (val) => {
                        Config.cfg.barWidgetCapsuleRadius = Math.round(val);
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.barWidgetCapsuleRadius = Math.round(val);
                        Config.save();
                    }
                }

                SettingPills {
                    currentValue: (Config.cfg && Config.cfg.barWidgetCapsuleRadius !== undefined) ? Config.cfg.barWidgetCapsuleRadius : 24
                    model: [{
                        "label": qsTr("Square"),
                        "val": 0
                    }, {
                        "label": qsTr("Subtle"),
                        "val": 6
                    }, {
                        "label": qsTr("Standard"),
                        "val": 15
                    }, {
                        "label": qsTr("Pill"),
                        "val": 24
                    }]
                    onSelected: (val) => {
                        Config.cfg.barWidgetCapsuleRadius = val;
                        Config.save();
                    }
                }

            }

        }

        SettingCard {
            SettingSlider {
                title: qsTr("Bar Edge Spacing")
                from: 0
                to: 32
                stepSize: 1
                value: Config.effectiveBarEdgeSpacing
                unit: "px"
                showReset: true
                resetValue: 16
                onValueModified: (val) => {
                    Config.cfg.barEdgeSpacing = Math.round(val);
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.barEdgeSpacing = Math.round(val);
                    Config.save();
                }
            }

            SettingPills {
                currentValue: Config.effectiveBarEdgeSpacing
                model: [{
                    "label": qsTr("Flush"),
                    "val": 0
                }, {
                    "label": qsTr("Compact"),
                    "val": 6
                }, {
                    "label": qsTr("Standard"),
                    "val": 10
                }, {
                    "label": qsTr("Spacious"),
                    "val": 16
                }, {
                    "label": qsTr("Wide"),
                    "val": 24
                }]
                onSelected: (val) => {
                    Config.cfg.barEdgeSpacing = val;
                    Config.save();
                }
            }

            SettingDivider {
            }

            SettingSlider {
                title: qsTr("Capsule Corner Padding")
                from: 0
                to: 20
                stepSize: 1
                value: Config.effectiveBarCapsulePadding
                unit: "px"
                showReset: true
                resetValue: 6
                onValueModified: (val) => {
                    Config.cfg.barCapsulePadding = Math.round(val);
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.barCapsulePadding = Math.round(val);
                    Config.save();
                }
            }

            SettingPills {
                currentValue: Config.effectiveBarCapsulePadding
                model: [{
                    "label": qsTr("Flush"),
                    "val": 0
                }, {
                    "label": qsTr("Snug"),
                    "val": 4
                }, {
                    "label": qsTr("Standard"),
                    "val": 6
                }, {
                    "label": qsTr("Relaxed"),
                    "val": 10
                }, {
                    "label": qsTr("Padded"),
                    "val": 14
                }]
                onSelected: (val) => {
                    Config.cfg.barCapsulePadding = val;
                    Config.save();
                }
            }

            SettingDivider {
            }

            SettingSlider {
                title: qsTr("Bar Applet Spacing")
                from: 0
                to: 24
                stepSize: 1
                value: Config.effectiveBarWidgetSpacing
                unit: "px"
                showReset: true
                resetValue: 8
                onValueModified: (val) => {
                    Config.cfg.barWidgetSpacing = Math.round(val);
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.barWidgetSpacing = Math.round(val);
                    Config.save();
                }
            }

            SettingPills {
                currentValue: Config.effectiveBarWidgetSpacing
                model: [{
                    "label": qsTr("Flush"),
                    "val": 0
                }, {
                    "label": qsTr("Compact"),
                    "val": 2
                }, {
                    "label": qsTr("Standard"),
                    "val": 4
                }, {
                    "label": qsTr("Comfortable"),
                    "val": 8
                }, {
                    "label": qsTr("Spacious"),
                    "val": 12
                }, {
                    "label": qsTr("Wide"),
                    "val": 16
                }]
                onSelected: (val) => {
                    Config.cfg.barWidgetSpacing = val;
                    Config.save();
                }
            }

            SettingDivider {
            }

            SettingSlider {
                title: qsTr("Capsule Applet Spacing")
                from: 0
                to: 16
                stepSize: 1
                value: Config.effectiveBarCapsuleWidgetSpacing
                unit: "px"
                showReset: true
                resetValue: 4
                onValueModified: (val) => {
                    Config.cfg.barCapsuleWidgetSpacing = Math.round(val);
                    Config.saveDebounced(80);
                }
                onValueCommitted: (val) => {
                    Config.cfg.barCapsuleWidgetSpacing = Math.round(val);
                    Config.save();
                }
            }

            SettingPills {
                currentValue: Config.effectiveBarCapsuleWidgetSpacing
                model: [{
                    "label": qsTr("Flush"),
                    "val": 0
                }, {
                    "label": qsTr("Tight"),
                    "val": 2
                }, {
                    "label": qsTr("Standard"),
                    "val": 4
                }, {
                    "label": qsTr("Relaxed"),
                    "val": 6
                }, {
                    "label": qsTr("Spacious"),
                    "val": 8
                }]
                onSelected: (val) => {
                    Config.cfg.barCapsuleWidgetSpacing = val;
                    Config.save();
                }
            }

        }

    }

    // Appearence & Visual Effects
    SettingSectionHeader {
        id: sec3Header

        icon: "opacity"
        title: qsTr("Appearance & Visual Effects")
        description: qsTr("Translucency and organic edge fillets")
        collapsible: true
        hint: qsTr("Tune translucency, blur effects, and organic corner fillets")
        targetContent: sec3Content
    }

    ColumnLayout {
        id: sec3Content

        Layout.fillWidth: true
        spacing: 12

        SettingCard {
            SettingToggle {
                title: qsTr("Sync Bar with General Opacity")
                checked: (Config.cfg && Config.cfg.barFollowsGeneralOpacity !== undefined) ? Config.cfg.barFollowsGeneralOpacity : true
                onToggled: (val) => {
                    Config.cfg.barFollowsGeneralOpacity = val;
                    Config.save();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: Config.cfg && Config.cfg.barFollowsGeneralOpacity !== undefined && !Config.cfg.barFollowsGeneralOpacity

                SettingDivider {
                }

                SettingSlider {
                    title: qsTr("Bar Background Opacity")
                    from: 0.1
                    to: 1
                    stepSize: 0.01
                    value: (Config.cfg && Config.cfg.opacity !== undefined) ? Config.cfg.opacity : 1
                    customValueText: Math.round(((Config.cfg && Config.cfg.opacity !== undefined) ? Config.cfg.opacity : 1) * 100) + "%"
                    showReset: true
                    resetValue: 1
                    onValueModified: (val) => {
                        Config.cfg.opacity = Math.round(val * 100) / 100;
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.opacity = Math.round(val * 100) / 100;
                        Config.save();
                    }
                }

            }

        }

        SettingCard {
            SettingToggle {
                title: qsTr("Bar Edge Melt (Organic Fillet)")
                checked: (Config.cfg && Config.cfg.barMeltEnabled !== undefined) ? Config.cfg.barMeltEnabled : true
                onToggled: (val) => {
                    Config.cfg.barMeltEnabled = val;
                    Config.save();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: Config.cfg && (Config.cfg.barMeltEnabled === undefined || Config.cfg.barMeltEnabled)

                SettingDivider {
                }

                SettingSlider {
                    title: qsTr("Melt Fillet Radius")
                    from: 8
                    to: 48
                    stepSize: 1
                    value: Config.effectiveBarMeltRadius
                    unit: "px"
                    showReset: true
                    resetValue: 16
                    onValueModified: (val) => {
                        Config.cfg.barMeltRadius = Math.round(val);
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.barMeltRadius = Math.round(val);
                        Config.save();
                    }
                }

                SettingDivider {
                }

                SettingPills {
                    title: qsTr("Melt Curve Profile")
                    currentValue: Config.effectiveBarMeltStyle
                    model: [{
                        "id": "organic",
                        "label": qsTr("Organic (Liquid SDF)")
                    }, {
                        "id": "circular",
                        "label": qsTr("Circular (True Arc)")
                    }]
                    onSelected: (val) => {
                        Config.cfg.barMeltStyle = val;
                        Config.save();
                    }
                }

                SettingDivider {
                }

                SettingToggle {
                    title: qsTr("Organic Silhouette Outline")
                    description: qsTr("Draws a subtle 1px rim tracing the continuous bar, concave fillets, and open menus")
                    checked: Config.effectiveBarOrganicOutlineEnabled
                    onToggled: (val) => {
                        Config.cfg.barOrganicOutlineEnabled = val;
                        Config.save();
                    }
                }

            }

            SettingDivider {
            }

            SettingToggle {
                title: qsTr("Liquid Spring Physics (Deform Inertia)")
                description: qsTr("Adds subtle velocity-driven squash & stretch as menus open and glide along the bar")
                checked: Config.effectiveBarLiquidPhysicsEnabled
                onToggled: (val) => {
                    Config.cfg.barLiquidPhysicsEnabled = val;
                    Config.save();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: Config.effectiveBarLiquidPhysicsEnabled && !Config.effectiveReduceMotion

                SettingDivider {
                }

                SettingSlider {
                    title: qsTr("Liquid Deform Intensity")
                    from: 0
                    to: 15
                    stepSize: 1
                    value: Math.round(Config.effectiveBarLiquidIntensity * 100)
                    unit: "%"
                    showReset: true
                    resetValue: 6
                    onValueModified: (val) => {
                        Config.cfg.barLiquidIntensity = Math.round(val) / 100.0;
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.barLiquidIntensity = Math.round(val) / 100.0;
                        Config.save();
                    }
                }

            }

            SettingDivider {
            }

            SettingToggle {
                title: qsTr("Reduce Motion")
                description: qsTr("Disables spring physics and collapses bar/menu transitions to instant cuts")
                checked: Config.effectiveReduceMotion
                onToggled: (val) => {
                    Config.cfg.reduceMotion = val;
                    Config.save();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: !Config.effectiveReduceMotion

                SettingDivider {
                }

                SettingSlider {
                    title: qsTr("Animation Speed")
                    from: 0.5
                    to: 1.8
                    stepSize: 0.05
                    value: Config.effectiveMotionSpeed
                    unit: "x"
                    showReset: true
                    resetValue: 1.0
                    onValueModified: (val) => {
                        Config.cfg.motionSpeed = Math.round(val * 100) / 100.0;
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.motionSpeed = Math.round(val * 100) / 100.0;
                        Config.save();
                    }
                }

            }

        }

    }

    // Bar Audio Visualizer
    SettingSectionHeader {
        id: visualizerHeader

        icon: "graphic_eq"
        title: qsTr("Bar Audio Visualizer (in test)")
        description: qsTr("Paints real-time audio spectrum across the bar background when music plays")
        collapsible: true
        hint: qsTr("Configure Cava audio visualizer styles, height, opacity, and band density")
        targetContent: visualizerContent
    }

    ColumnLayout {
        id: visualizerContent

        Layout.fillWidth: true
        spacing: 12

        SettingCard {
            SettingToggle {
                icon: "graphic_eq"
                title: qsTr("Bar Audio Visualizer (in test)")
                description: qsTr("Paints real-time audio spectrum across the bar background when music plays")
                checked: Config.cfg ? Config.cfg.barVisualizerEnabled : false
                onToggled: (val) => {
                    Config.cfg.barVisualizerEnabled = val;
                    Config.save();
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: Config.cfg && Config.cfg.barVisualizerEnabled

                SettingDivider {
                }

                SettingPills {
                    title: qsTr("Visualizer Style")
                    currentValue: Config.cfg ? Config.cfg.barVisualizerType : "bars"
                    model: [{
                        "id": "bars",
                        "label": qsTr("Bars (Dynamic bands)")
                    }, {
                        "id": "wave",
                        "label": qsTr("Wave (Spline wave)")
                    }]
                    onSelected: (val) => {
                        Config.cfg.barVisualizerType = val;
                        Config.save();
                    }
                }

                SettingPills {
                    title: qsTr("Spectrum Origin & Alignment")
                    currentValue: Config.cfg ? Config.cfg.barVisualizerBarsOrigin : "bottom"
                    model: [{
                        "id": "bottom",
                        "label": qsTr("Bottom")
                    }, {
                        "id": "center",
                        "label": qsTr("Center")
                    }, {
                        "id": "mirror",
                        "label": qsTr("Mirrored")
                    }, {
                        "id": "top",
                        "label": qsTr("Top")
                    }]
                    onSelected: (val) => {
                        Config.cfg.barVisualizerBarsOrigin = val;
                        Config.save();
                    }
                }

                SettingSlider {
                    title: qsTr("Visualizer Height")
                    from: 0.1
                    to: 1
                    stepSize: 0.05
                    value: Config.cfg ? Config.cfg.barVisualizerHeight : 0.6
                    customValueText: Math.round((Config.cfg ? Config.cfg.barVisualizerHeight : 0.6) * 100) + "%"
                    onValueModified: (val) => {
                        Config.cfg.barVisualizerHeight = Math.round(val * 100) / 100;
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.barVisualizerHeight = Math.round(val * 100) / 100;
                        Config.save();
                    }
                }

                SettingSlider {
                    title: qsTr("Visualizer Opacity")
                    from: 0.05
                    to: 1
                    stepSize: 0.05
                    value: Config.cfg ? Config.cfg.barVisualizerOpacity : 0.8
                    customValueText: Math.round((Config.cfg ? Config.cfg.barVisualizerOpacity : 0.8) * 100) + "%"
                    onValueModified: (val) => {
                        Config.cfg.barVisualizerOpacity = Math.round(val * 100) / 100;
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.barVisualizerOpacity = Math.round(val * 100) / 100;
                        Config.save();
                    }
                }

                SettingSlider {
                    title: qsTr("Band Density / Step")
                    from: 4
                    to: 28
                    stepSize: 1
                    value: Config.cfg ? Config.cfg.barVisualizerDensity : 12
                    unit: "px"
                    onValueModified: (val) => {
                        Config.cfg.barVisualizerDensity = Math.round(val);
                        Config.saveDebounced(80);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.barVisualizerDensity = Math.round(val);
                        Config.save();
                    }
                }

            }

        }

    }

}
