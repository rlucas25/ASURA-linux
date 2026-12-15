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
                hint: qsTr("Switch between single continuous bar, floating island or individual widget capsules")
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
                hint: qsTr("Scales widget glyphs and icons without altering the bar outer dimensions")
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

    // Bar Widgets & Capsules
    SettingSectionHeader {
        id: sec4Header

        icon: "widgets"
        title: qsTr("Bar Widgets & Capsules")
        description: qsTr("Capsule arrangement, zone placement, and widget catalog")
        collapsible: true
        hint: qsTr("Add, configure, and reorder widgets across the left, center, and right capsules")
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
                    hint: qsTr("Opens Control Panel, Launcher, or widget popups simply by hovering them without clicking")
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
            implicitHeight: widgetManagerCol.implicitHeight + 36

            ColumnLayout {
                id: widgetManagerCol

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
                            text: qsTr("Bar Widgets Management")
                            font.family: "Google Sans"
                            font.pixelSize: 15
                            font.bold: true
                            color: Colors.cfg.textBright
                        }

                        Text {
                            text: qsTr("Drag to reorder or move between capsules, and use + on any capsule to add widgets")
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
                            BarWidgetService.resetToDefaults();
                        }
                    }

                }

                Rectangle {
                    visible: root.showAddWidgetModal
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
                                text: qsTr("Select Widget to Add")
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
                                    onClicked: root.showAddWidgetModal = false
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
                                    text: qsTr("Status Capsule Widgets")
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
                                    model: BarWidgetService.availableWidgets.filter((w) => {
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
                                                    text: qsTr("Add widget")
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
                                                BarWidgetService.addWidget(root.selectedAddZone, modelData.type, "status_capsule");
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
                                    model: BarWidgetService.availableWidgets.filter((w) => {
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
                                                    text: qsTr("Add widget")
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
                                                BarWidgetService.addWidget(root.selectedAddZone, modelData.type, "general_icons");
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

                    ZoneWidgetsColumn {
                        id: leftZoneCol

                        zoneName: "left"
                        zoneTitle: qsTr("Left Capsule")
                        zoneIcon: "\uf7e5"
                        widgetsList: BarWidgetService.leftWidgets
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                    }

                    ZoneWidgetsColumn {
                        id: centerZoneCol

                        zoneName: "center"
                        zoneTitle: qsTr("Center Capsule")
                        zoneIcon: "\ue00f"
                        widgetsList: BarWidgetService.centerWidgets
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                    }

                    ZoneWidgetsColumn {
                        id: rightZoneCol

                        zoneName: "right"
                        zoneTitle: qsTr("Right Capsule")
                        zoneIcon: "\uf7e4"
                        widgetsList: BarWidgetService.rightWidgets
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                    }

                }

            }

        }

        component ZoneWidgetsColumn: Rectangle {
            id: zwc

            required property string zoneName
            required property string zoneTitle
            required property string zoneIcon
            required property var widgetsList
            readonly property bool isDropTarget: root.isDraggingWidget && root.widgetDragHoverZone === zwc.zoneName

            function calculateInsertIndex(localY) {
                if (!widgetsList || widgetsList.length === 0)
                    return 0;

                var listY = localY - 56;
                if (listY <= 0)
                    return 0;

                var rowPitch = 56;
                var idx = Math.floor((listY + rowPitch / 2) / rowPitch);
                return Math.max(0, Math.min(idx, widgetsList.length));
            }

            radius: Config.m3CardRadius
            color: isDropTarget ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer
            implicitHeight: Math.max(columnLayout.implicitHeight + 32, 220)

            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Component.onCompleted: {
                root.registerZoneCol(zwc.zoneName, zwc);
            }
            Component.onDestruction: {
                if (root && typeof root.registerZoneCol === "function")
                    root.registerZoneCol(zwc.zoneName, null);

            }

            ColumnLayout {
                id: columnLayout

                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 4
                    spacing: 8

                    Text {
                        text: zwc.zoneIcon
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: zwc.isDropTarget ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                    }

                    Text {
                        text: zwc.zoneTitle
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.bold: true
                        color: zwc.isDropTarget ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }

                    Rectangle {
                        implicitWidth: countBadge.implicitWidth + 12
                        implicitHeight: 20
                        radius: 10
                        color: Colors.m3IconContainer

                        Text {
                            id: countBadge

                            anchors.centerIn: parent
                            text: (zwc.widgetsList ? zwc.widgetsList.length : 0).toString()
                            font.family: "Google Sans"
                            font.pixelSize: 10
                            font.bold: true
                            color: Colors.cfg.primary
                        }

                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: Config.m3PillRadius(width)
                        color: (root.showAddWidgetModal && root.selectedAddZone === zwc.zoneName)
                            ? Colors.m3SecondaryContainer
                            : (addZoneBtnH.hovered ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh)

                        Behavior on color { ColorAnimation { duration: 140 } }

                        HoverHandler {
                            id: addZoneBtnH
                        }

                        Text {
                            anchors.centerIn: parent
                            text: (root.showAddWidgetModal && root.selectedAddZone === zwc.zoneName) ? "close" : "add"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            color: (addZoneBtnH.hovered || (root.showAddWidgetModal && root.selectedAddZone === zwc.zoneName))
                                ? Colors.m3OnSecondaryContainer
                                : Colors.cfg.primary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.showAddWidgetModal && root.selectedAddZone === zwc.zoneName) {
                                    root.showAddWidgetModal = false;
                                } else {
                                    root.selectedAddZone = zwc.zoneName;
                                    root.showAddWidgetModal = true;
                                }
                            }
                        }

                    }

                }

                Repeater {
                    model: zwc.widgetsList

                    delegate: ColumnLayout {
                        id: itemRowWrap

                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        spacing: 4

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 3
                            radius: 1.5
                            color: Colors.cfg.primary
                            visible: root.isDraggingWidget && root.widgetDragHoverZone === zwc.zoneName && root.widgetDragHoverIndex === index
                        }

                        Rectangle {
                            id: itemCard

                            readonly property bool isHidden: modelData.visible === false
                            readonly property bool isDraggingThis: root.isDraggingWidget && root.widgetDragData && root.widgetDragData.id === modelData.id

                            Layout.fillWidth: true
                            implicitHeight: 48
                            radius: Config.m3ItemRadius
                            color: cardDragMa.pressed
                                ? Colors.m3SecondaryContainer
                                : (itemCardH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.07) : Colors.m3SurfaceContainerHigh)
                            opacity: isDraggingThis ? 0.35 : (isHidden ? 0.45 : 1.0)

                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 160 } }

                            HoverHandler {
                                id: itemCardH
                            }

                            MouseArea {
                                id: cardDragMa

                                anchors.fill: parent
                                z: 0
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                preventStealing: true
                                onPressed: (mouse) => {
                                    var glob = cardDragMa.mapToItem(root.windowRootItem, mouse.x, mouse.y);
                                    var hasBg = BarWidgetService.itemHasBackground(modelData);
                                    root.startWidgetDrag(zwc.zoneName, index, modelData.id, BarWidgetService.getWidgetInfo(modelData.type).name, BarWidgetService.getWidgetInfo(modelData.type).icon, hasBg, glob.x, glob.y);
                                }
                                onPositionChanged: (mouse) => {
                                    if (!root.isDraggingWidget)
                                        return ;

                                    var glob = cardDragMa.mapToItem(root.windowRootItem, mouse.x, mouse.y);
                                    var foundZone = "";
                                    var foundIdx = -1;
                                    var zoneTargets = [{
                                        "name": "left",
                                        "col": (typeof leftZoneCol !== "undefined" ? leftZoneCol : root.registeredZones["left"])
                                    }, {
                                        "name": "center",
                                        "col": (typeof centerZoneCol !== "undefined" ? centerZoneCol : root.registeredZones["center"])
                                    }, {
                                        "name": "right",
                                        "col": (typeof rightZoneCol !== "undefined" ? rightZoneCol : root.registeredZones["right"])
                                    }];
                                    for (var i = 0; i < zoneTargets.length; i++) {
                                        var zt = zoneTargets[i];
                                        if (!zt.col)
                                            continue;

                                        var pt = cardDragMa.mapToItem(zt.col, mouse.x, mouse.y);
                                        if (pt.x >= -20 && pt.x <= zt.col.width + 20 && pt.y >= 0 && pt.y <= zt.col.height + 30) {
                                            foundZone = zt.name;
                                            foundIdx = zt.col.calculateInsertIndex(pt.y);
                                            break;
                                        }
                                    }
                                    root.updateWidgetDrag(glob.x, glob.y, foundZone, foundIdx);
                                }
                                onReleased: {
                                    root.finishWidgetDrag();
                                }
                                onCanceled: {
                                    root.cancelWidgetDrag();
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                spacing: 8
                                z: 1

                                Text {
                                    text: "drag_indicator"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: Colors.cfg.textSecondary
                                    opacity: itemCardH.hovered ? 0.75 : 0.35

                                    Behavior on opacity { NumberAnimation { duration: 140 } }
                                }

                                Text {
                                    text: BarWidgetService.getWidgetInfo(modelData.type).icon
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    color: itemCard.isHidden
                                        ? Colors.cfg.textSecondary
                                        : (BarWidgetService.itemHasBackground(modelData) ? Colors.cfg.primary : Colors.cfg.secondary)
                                }

                                Text {
                                    text: BarWidgetService.getWidgetInfo(modelData.type).name
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: itemCard.isHidden ? Colors.cfg.textSecondary : Colors.cfg.textBright
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Rectangle {
                                    id: visBtn

                                    z: 2
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    radius: 14
                                    color: visBtnH.hovered ? Colors.m3SecondaryContainer : "transparent"
                                    opacity: (itemCard.isHidden || itemCardH.hovered || visBtnH.hovered) ? 1.0 : 0.28

                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on opacity { NumberAnimation { duration: 140 } }

                                    HoverHandler {
                                        id: visBtnH
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: itemCard.isHidden ? "visibility_off" : "visibility"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        color: visBtnH.hovered
                                            ? Colors.m3OnSecondaryContainer
                                            : (itemCard.isHidden ? Colors.cfg.textBright : Colors.cfg.textSecondary)
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            BarWidgetService.toggleVisibility(zwc.zoneName, modelData.id);
                                        }
                                    }
                                }

                                Rectangle {
                                    id: widgetConfigBtn

                                    z: 2
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    radius: 14
                                    color: widgetConfigH.hovered ? Colors.m3SecondaryContainer : "transparent"
                                    opacity: (itemCardH.hovered || widgetConfigH.hovered) ? 1.0 : 0.35

                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on opacity { NumberAnimation { duration: 140 } }

                                    HoverHandler {
                                        id: widgetConfigH
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "tune"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        color: widgetConfigH.hovered ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.openWidgetConfigModal(modelData, zwc.zoneName);
                                        }
                                    }

                                }

                                Rectangle {
                                    id: delBtn

                                    z: 2
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    radius: 14
                                    color: delBtnH.hovered ? Qt.alpha(Colors.cfg.error || "#ff5555", 0.16) : "transparent"
                                    opacity: (itemCardH.hovered || delBtnH.hovered) ? 1.0 : 0.32

                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on opacity { NumberAnimation { duration: 140 } }

                                    HoverHandler {
                                        id: delBtnH
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "delete"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        color: delBtnH.hovered ? (Colors.cfg.error || "#ff5555") : Colors.cfg.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            BarWidgetService.removeWidget(zwc.zoneName, modelData.id);
                                        }
                                    }

                                }

                            }

                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 3
                            radius: 1.5
                            color: Colors.cfg.primary
                            visible: root.isDraggingWidget && root.widgetDragHoverZone === zwc.zoneName && root.widgetDragHoverIndex === zwc.widgetsList.length && index === zwc.widgetsList.length - 1
                        }

                    }

                }

                Item {
                    id: dropHintArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: (!zwc.widgetsList || zwc.widgetsList.length === 0) ? 96 : 24

                    Text {
                        anchors.centerIn: parent
                        visible: dropHintArea.height >= 44 || !zwc.widgetsList || zwc.widgetsList.length === 0 || zwc.isDropTarget
                        text: qsTr("Drop widgets here")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: zwc.isDropTarget ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        opacity: zwc.isDropTarget ? 0.85 : 0.32

                        Behavior on opacity { NumberAnimation { duration: 160 } }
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
        description: qsTr("Corner curvature, outer margins, paddings, and widget gaps")
        collapsible: true
        hint: qsTr("Configure capsule corner rounding, screen edge gaps, and widget spacing")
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
                title: qsTr("Sync Widget Capsules with Bar Curvature")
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
                    title: qsTr("Widget Capsule Corner Radius")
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
                title: qsTr("Bar Widget Spacing")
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
                title: qsTr("Capsule Widget Spacing")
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
                        "label": qsTr("Organic (Liquid Bézier)")
                    }, {
                        "id": "circular",
                        "label": qsTr("Circular (True Arc)")
                    }]
                    onSelected: (val) => {
                        Config.cfg.barMeltStyle = val;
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
