import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

// Floating M3 Contextual Inspector Bar shown in DIY Mode when the Bar or a Bar Applet is selected.
Item {
    id: barInspectorHost

    readonly property bool isBarFocus: DesktopWidgetService.diyFocusTarget === "bar"
    readonly property var selectedInfo: {
        var _l = BarAppletService.leftApplets;
        var _c = BarAppletService.centerApplets;
        var _r = BarAppletService.rightApplets;
        var _id = DesktopWidgetService.selectedBarAppletId;
        return DesktopWidgetService.getSelectedBarApplet();
    }
    readonly property var selectedApplet: selectedInfo ? selectedInfo.item : null
    readonly property string selectedZone: selectedInfo ? selectedInfo.zone : ""
    readonly property string appletType: selectedApplet ? BarAppletService.normalizeType(selectedApplet.type) : ""
    readonly property var appletMeta: selectedApplet ? BarAppletService.getAppletInfo(selectedApplet.type) : null
    readonly property bool hasCapsule: selectedApplet ? BarAppletService.itemHasBackground(selectedApplet) : false
    readonly property bool isAppletVisible: selectedApplet ? (selectedApplet.visible !== false) : true
    readonly property bool hasCustomConfig: appletType === "clock"
        || appletType === "workspaces"
        || appletType === "cpu"
        || appletType === "ram"
        || appletType === "gpu"
        || appletType === "disk"
    readonly property bool showConfigPopover: isBarFocus && hasCustomConfig && DesktopWidgetService.appletConfigPopoverOpen

    readonly property alias pillBar: inspectorPill
    readonly property alias configCard: appletConfigCard

    visible: isBarFocus
    implicitWidth: inspectorPill.implicitWidth
    implicitHeight: inspectorPill.implicitHeight
    width: implicitWidth
    height: implicitHeight

    // Floating M3 Configuration Popover directly above the inspector pill (for Clock, Workspaces, CPU/RAM/GPU/Disk)
    Rectangle {
        id: appletConfigCard
        visible: barInspectorHost.showConfigPopover
        anchors.bottom: inspectorPill.top
        anchors.bottomMargin: 10
        anchors.horizontalCenter: inspectorPill.horizontalCenter
        implicitWidth: Math.min(540, Math.max(300, cfgContentCol.implicitWidth + 28))
        implicitHeight: cfgContentCol.implicitHeight + 24
        width: implicitWidth
        height: implicitHeight
        radius: Config.m3ContainerRadius
        color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.98)
        z: 10

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            anchors.topMargin: 0
            anchors.bottomMargin: -6
            radius: parent.radius + 4
            color: Qt.rgba(0, 0, 0, 0.34)
            z: -1
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        ColumnLayout {
            id: cfgContentCol
            anchors.centerIn: parent
            spacing: 10

            // Header Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: barInspectorHost.appletMeta ? barInspectorHost.appletMeta.icon : "tune"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    color: Colors.cfg.primary
                }

                Text {
                    text: barInspectorHost.appletMeta
                        ? qsTr("%1 Options").arg(barInspectorHost.appletMeta.name)
                        : qsTr("Applet Options")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Colors.cfg.textBright
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 13
                    color: closeCfgMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: closeCfgMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                    }

                    MouseArea {
                        id: closeCfgMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DesktopWidgetService.appletConfigPopoverOpen = false
                    }
                }
            }

            // CLOCK CONFIGURATION
            ColumnLayout {
                visible: barInspectorHost.appletType === "clock"
                spacing: 8

                Row {
                    spacing: 4

                    Repeater {
                        model: [
                            { "id": "time_calendar", "label": qsTr("Time & Cal") },
                            { "id": "time_only", "label": qsTr("Only Time") },
                            { "id": "time_day", "label": qsTr("Time & Day") },
                            { "id": "time_day_month", "label": qsTr("Day & Month") },
                            { "id": "time_full", "label": qsTr("Full Date") }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: (Config.cfg && Config.cfg.clockFormat ? Config.cfg.clockFormat : "time_calendar") === modelData.id
                            implicitWidth: clkFmtLbl.implicitWidth + 18
                            implicitHeight: 30
                            width: implicitWidth
                            height: implicitHeight
                            radius: Config.m3PillRadius(height)
                            color: active
                                ? Colors.m3SecondaryContainer
                                : (clkFmtMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                            Text {
                                id: clkFmtLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: active ? Font.DemiBold : Font.Medium
                                color: active ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                            }

                            MouseArea {
                                id: clkFmtMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (Config.cfg) {
                                        Config.cfg.clockFormat = modelData.id;
                                        Config.save();
                                    }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    spacing: 10

                    Text {
                        text: qsTr("Time Format")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: Colors.cfg.textSecondary
                    }

                    Rectangle {
                        implicitWidth: clk24Row.implicitWidth + 6
                        implicitHeight: 30
                        radius: Config.m3PillRadius(implicitHeight)
                        color: Colors.m3SurfaceContainer

                        Row {
                            id: clk24Row
                            anchors.centerIn: parent
                            spacing: 2

                            Repeater {
                                model: [
                                    { "label": "12h", "val": false },
                                    { "label": "24h", "val": true }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: Boolean(Config.cfg && Config.cfg.clock24h) === modelData.val
                                    width: 42
                                    height: 24
                                    radius: Config.m3PillRadius(height)
                                    color: active ? Colors.m3SecondaryContainer : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.weight: active ? Font.Bold : Font.Medium
                                        color: active ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (Config.cfg) {
                                                Config.cfg.clock24h = modelData.val;
                                                Config.save();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // WORKSPACES CONFIGURATION
            ColumnLayout {
                visible: barInspectorHost.appletType === "workspaces"
                spacing: 8

                RowLayout {
                    spacing: 10

                    Text {
                        text: qsTr("Count")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: Colors.cfg.textSecondary
                    }

                    Rectangle {
                        implicitWidth: wsCountRow.implicitWidth + 8
                        implicitHeight: 30
                        radius: Config.m3PillRadius(implicitHeight)
                        color: Colors.m3SurfaceContainer

                        Row {
                            id: wsCountRow
                            anchors.centerIn: parent
                            spacing: 4

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 12
                                color: wsDecMa.containsMouse ? Colors.m3SecondaryContainer : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "remove"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    color: Colors.cfg.textBright
                                }
                                MouseArea {
                                    id: wsDecMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (Config.cfg) {
                                            var cur = Config.cfg.workspacesCount !== undefined ? Number(Config.cfg.workspacesCount) : 3;
                                            Config.cfg.workspacesCount = Math.max(1, cur - 1);
                                            Config.save();
                                        }
                                    }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String((Config.cfg && Config.cfg.workspacesCount !== undefined) ? Config.cfg.workspacesCount : 3)
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.bold: true
                                color: Colors.cfg.textBright
                                horizontalAlignment: Text.AlignHCenter
                                width: 24
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 12
                                color: wsIncMa.containsMouse ? Colors.m3SecondaryContainer : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "add"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    color: Colors.cfg.textBright
                                }
                                MouseArea {
                                    id: wsIncMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (Config.cfg) {
                                            var cur = Config.cfg.workspacesCount !== undefined ? Number(Config.cfg.workspacesCount) : 3;
                                            Config.cfg.workspacesCount = Math.min(10, cur + 1);
                                            Config.save();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Show numbers toggle pill
                    Rectangle {
                        id: wsNumPill
                        readonly property bool active: Boolean(Config.cfg && Config.cfg.workspacesShowNumbers)
                        implicitWidth: wsNumLbl.implicitWidth + 18
                        implicitHeight: 30
                        radius: Config.m3PillRadius(implicitHeight)
                        color: wsNumPill.active ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                        Text {
                            id: wsNumLbl
                            anchors.centerIn: parent
                            text: qsTr("Numbers")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: wsNumPill.active ? Font.DemiBold : Font.Medium
                            color: wsNumPill.active ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (Config.cfg) {
                                    Config.cfg.workspacesShowNumbers = !Boolean(Config.cfg.workspacesShowNumbers);
                                    Config.save();
                                }
                            }
                        }
                    }

                    // Follow Bar Curvature toggle pill
                    Rectangle {
                        id: wsRadPill
                        readonly property bool active: !Config.cfg || Config.cfg.workspacesFollowBarRadius !== false
                        implicitWidth: wsRadLbl.implicitWidth + 18
                        implicitHeight: 30
                        radius: Config.m3PillRadius(implicitHeight)
                        color: wsRadPill.active ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                        Text {
                            id: wsRadLbl
                            anchors.centerIn: parent
                            text: qsTr("Match Curvature")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: wsRadPill.active ? Font.DemiBold : Font.Medium
                            color: wsRadPill.active ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (Config.cfg) {
                                    Config.cfg.workspacesFollowBarRadius = !(Config.cfg.workspacesFollowBarRadius !== false);
                                    Config.save();
                                }
                            }
                        }
                    }
                }

                // Roman / Common numbering style
                RowLayout {
                    visible: Boolean(Config.cfg && Config.cfg.workspacesShowNumbers)
                    spacing: 6

                    Text {
                        text: qsTr("Style")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: Colors.cfg.textSecondary
                    }

                    Repeater {
                        model: [
                            { "id": "roman", "label": qsTr("Roman (I, II)") },
                            { "id": "common", "label": qsTr("Common (1, 2)") }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: ((Config.cfg && Config.cfg.workspacesNumberStyle) ? Config.cfg.workspacesNumberStyle : "roman") === modelData.id
                            implicitWidth: wsStyLbl.implicitWidth + 18
                            implicitHeight: 28
                            radius: Config.m3PillRadius(implicitHeight)
                            color: active ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                            Text {
                                id: wsStyLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: active ? Font.DemiBold : Font.Medium
                                color: active ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (Config.cfg) {
                                        Config.cfg.workspacesNumberStyle = modelData.id;
                                        Config.save();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // HARDWARE MONITORS (CPU / RAM / GPU / DISK) CONFIGURATION
            RowLayout {
                visible: barInspectorHost.appletType === "cpu"
                    || barInspectorHost.appletType === "ram"
                    || barInspectorHost.appletType === "gpu"
                    || barInspectorHost.appletType === "disk"
                spacing: 8

                Rectangle {
                    id: hwHidePill
                    readonly property bool active: Boolean(Config.cfg && Config.cfg.hardwareHidePercent)
                    implicitWidth: hwHideLbl.implicitWidth + 20
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: hwHidePill.active ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                    Text {
                        id: hwHideLbl
                        anchors.centerIn: parent
                        text: qsTr("Ring Only (Hide Numbers)")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: hwHidePill.active ? Font.DemiBold : Font.Medium
                        color: hwHidePill.active ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (Config.cfg) {
                                Config.cfg.hardwareHidePercent = !Boolean(Config.cfg.hardwareHidePercent);
                                Config.save();
                            }
                        }
                    }
                }

                Rectangle {
                    id: hwAbsPill
                    readonly property bool active: Boolean(Config.cfg && Config.cfg.hardwareShowAbsolute)
                    implicitWidth: hwAbsLbl.implicitWidth + 20
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: hwAbsPill.active ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                    Text {
                        id: hwAbsLbl
                        anchors.centerIn: parent
                        text: qsTr("Absolute Units (GB / °C)")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: hwAbsPill.active ? Font.DemiBold : Font.Medium
                        color: hwAbsPill.active ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (Config.cfg) {
                                Config.cfg.hardwareShowAbsolute = !Boolean(Config.cfg.hardwareShowAbsolute);
                                Config.save();
                            }
                        }
                    }
                }
            }
        }
    }

    // Main Floating Inspector Pill
    Rectangle {
        id: inspectorPill
        implicitWidth: (barInspectorHost.selectedApplet ? appletRow.implicitWidth : barRow.implicitWidth) + 24
        implicitHeight: 48
        width: implicitWidth
        height: implicitHeight
        radius: Config.m3PillRadius(height)
        color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.98)

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            anchors.topMargin: 0
            anchors.bottomMargin: -6
            radius: parent.radius + 4
            color: Qt.rgba(0, 0, 0, 0.30)
            z: -1
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        // MODE A: Bar-Level Editing (Edge Position & Style)
        RowLayout {
            id: barRow
            visible: barInspectorHost.selectedApplet === null
            anchors.centerIn: parent
            spacing: 8

            RowLayout {
                spacing: 6

                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: 14
                    color: Colors.m3IconContainer

                    Text {
                        anchors.centerIn: parent
                        text: "toolbar"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
                        color: Colors.cfg.primary
                    }
                }

                Text {
                    text: qsTr("Bar")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Colors.cfg.textBright
                }
            }

            Rectangle { implicitWidth: 1; implicitHeight: 22; color: Qt.alpha(Colors.cfg.textBright, 0.12) }

            // 4 Valid Screen Edges
            Rectangle {
                implicitWidth: edgeSegRow.implicitWidth + 6
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SurfaceContainer

                Row {
                    id: edgeSegRow
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: [
                            { "id": "top", "label": qsTr("Top") },
                            { "id": "bottom", "label": qsTr("Bottom") },
                            { "id": "left", "label": qsTr("Left") },
                            { "id": "right", "label": qsTr("Right") }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: Config.barPosition === modelData.id
                            implicitWidth: edgeLbl.implicitWidth + 16
                            height: 26
                            width: implicitWidth
                            radius: Config.m3PillRadius(height)
                            color: active
                                ? Colors.cfg.primary
                                : (edgeMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.10) : "transparent")

                            Behavior on color { ColorAnimation { duration: 110 } }

                            Text {
                                id: edgeLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: active ? Font.Bold : Font.Medium
                                color: active ? Colors.cfg.on_primary : Qt.alpha(Colors.cfg.textBright, 0.80)
                            }

                            MouseArea {
                                id: edgeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DesktopWidgetService.commitEdgeMove("bar", modelData.id)
                            }
                        }
                    }
                }
            }

            Rectangle { implicitWidth: 1; implicitHeight: 22; color: Qt.alpha(Colors.cfg.textBright, 0.12) }

            // Bar Display Style (Full Screen / Island / Capsules)
            Row {
                spacing: 4

                Repeater {
                    model: [
                        { "id": 1, "label": qsTr("Full") },
                        { "id": 0, "label": qsTr("Island") },
                        { "id": 2, "label": qsTr("Capsules") }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: ((Config.cfg && Config.cfg.barMode !== undefined) ? Config.cfg.barMode : 1) === modelData.id
                        implicitWidth: modeLbl.implicitWidth + 18
                        height: 30
                        width: implicitWidth
                        radius: Config.m3PillRadius(height)
                        color: active
                            ? Colors.cfg.primary
                            : (bModeMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.10) : Colors.m3SurfaceContainer)

                        Behavior on color { ColorAnimation { duration: 110 } }

                        Text {
                            id: modeLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: active ? Font.Bold : Font.Medium
                            color: active ? Colors.cfg.on_primary : Qt.alpha(Colors.cfg.textBright, 0.86)
                        }

                        MouseArea {
                            id: bModeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DesktopWidgetService.setBarModeDiy(modelData.id)
                        }
                    }
                }
            }
        }

        // MODE B: Individual Bar Applet Editing
        RowLayout {
            id: appletRow
            visible: barInspectorHost.selectedApplet !== null
            anchors.centerIn: parent
            spacing: 8

            // Back to Bar button
            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: backBarMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                Text {
                    anchors.centerIn: parent
                    text: "arrow_back"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: backBarMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }

                MouseArea {
                    id: backBarMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DesktopWidgetService.focusBar()
                }
            }

            // Selected Applet badge
            RowLayout {
                spacing: 6

                Text {
                    text: barInspectorHost.appletMeta ? barInspectorHost.appletMeta.icon : "extension"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    color: Colors.cfg.primary
                }

                Text {
                    text: barInspectorHost.appletMeta ? barInspectorHost.appletMeta.name : ""
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Colors.cfg.textBright
                }
            }

            Rectangle { implicitWidth: 1; implicitHeight: 22; color: Qt.alpha(Colors.cfg.textBright, 0.12) }

            // Reorder Stepper (Previous / Next)
            Rectangle {
                implicitWidth: stepRow.implicitWidth + 6
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SurfaceContainer

                Row {
                    id: stepRow
                    anchors.centerIn: parent
                    spacing: 2

                    Rectangle {
                        readonly property bool canPrev: barInspectorHost.selectedInfo !== null && barInspectorHost.selectedInfo.index > 0
                        width: 28
                        height: 26
                        radius: Config.m3PillRadius(height)
                        color: (canPrev && prevMa.containsMouse) ? Colors.m3SecondaryContainer : "transparent"
                        opacity: canPrev ? 1.0 : 0.35

                        Text {
                            anchors.centerIn: parent
                            text: Config.isBarVertical ? "arrow_upward" : "arrow_back"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            color: (parent.canPrev && prevMa.containsMouse) ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        MouseArea {
                            id: prevMa
                            anchors.fill: parent
                            enabled: parent.canPrev
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (barInspectorHost.selectedApplet)
                                    DesktopWidgetService.stepBarAppletDiy(barInspectorHost.selectedZone, barInspectorHost.selectedApplet.id, -1);
                            }
                        }
                    }

                    Rectangle {
                        readonly property bool canNext: barInspectorHost.selectedInfo !== null && barInspectorHost.selectedInfo.index < (barInspectorHost.selectedInfo.count - 1)
                        width: 28
                        height: 26
                        radius: Config.m3PillRadius(height)
                        color: (canNext && nextMa.containsMouse) ? Colors.m3SecondaryContainer : "transparent"
                        opacity: canNext ? 1.0 : 0.35

                        Text {
                            anchors.centerIn: parent
                            text: Config.isBarVertical ? "arrow_downward" : "arrow_forward"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            color: (parent.canNext && nextMa.containsMouse) ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        MouseArea {
                            id: nextMa
                            anchors.fill: parent
                            enabled: parent.canNext
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (barInspectorHost.selectedApplet)
                                    DesktopWidgetService.stepBarAppletDiy(barInspectorHost.selectedZone, barInspectorHost.selectedApplet.id, 1);
                            }
                        }
                    }
                }
            }

            // Zone Transfer Pills (Left / Center / Right or Top / Center / Bottom)
            Rectangle {
                implicitWidth: zoneSegRow.implicitWidth + 6
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SurfaceContainer

                Row {
                    id: zoneSegRow
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: [
                            { "id": "left", "hLabel": qsTr("Left"), "vLabel": qsTr("Top") },
                            { "id": "center", "hLabel": qsTr("Center"), "vLabel": qsTr("Center") },
                            { "id": "right", "hLabel": qsTr("Right"), "vLabel": qsTr("Bottom") }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: barInspectorHost.selectedZone === modelData.id
                            implicitWidth: zLbl.implicitWidth + 14
                            height: 26
                            width: implicitWidth
                            radius: Config.m3PillRadius(height)
                            color: active
                                ? Colors.cfg.primary
                                : (zMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.10) : "transparent")

                            Text {
                                id: zLbl
                                anchors.centerIn: parent
                                text: Config.isBarVertical ? modelData.vLabel : modelData.hLabel
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: active ? Font.Bold : Font.Medium
                                color: active ? Colors.cfg.on_primary : Qt.alpha(Colors.cfg.textBright, 0.80)
                            }

                            MouseArea {
                                id: zMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (barInspectorHost.selectedApplet && !active)
                                        DesktopWidgetService.transferBarAppletDiy(barInspectorHost.selectedApplet.id, barInspectorHost.selectedZone, modelData.id);
                                }
                            }
                        }
                    }
                }
            }

            Rectangle { implicitWidth: 1; implicitHeight: 22; color: Qt.alpha(Colors.cfg.textBright, 0.12) }

            // Capsule Background Toggle
            Rectangle {
                implicitWidth: capRow.implicitWidth + 16
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                color: barInspectorHost.hasCapsule
                    ? Colors.m3SecondaryContainer
                    : (capMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                Row {
                    id: capRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: barInspectorHost.hasCapsule ? "crop_din" : "crop_free"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: barInspectorHost.hasCapsule ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Capsule")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: barInspectorHost.hasCapsule ? Font.DemiBold : Font.Medium
                        color: barInspectorHost.hasCapsule ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }
                }

                MouseArea {
                    id: capMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (barInspectorHost.selectedApplet)
                            DesktopWidgetService.toggleBarAppletBackgroundDiy(barInspectorHost.selectedZone, barInspectorHost.selectedApplet.id);
                    }
                }
            }

            // Configure button (Clock, Workspaces, CPU, RAM, GPU, Disk)
            Rectangle {
                visible: barInspectorHost.hasCustomConfig
                implicitWidth: cfgBtnRow.implicitWidth + 16
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                color: barInspectorHost.showConfigPopover
                    ? Colors.cfg.primary
                    : (cfgBtnMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer)

                Row {
                    id: cfgBtnRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "tune"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: barInspectorHost.showConfigPopover
                            ? Colors.cfg.on_primary
                            : (cfgBtnMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.primary)
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Configure")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: barInspectorHost.showConfigPopover
                            ? Colors.cfg.on_primary
                            : (cfgBtnMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                    }
                }

                MouseArea {
                    id: cfgBtnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: DesktopWidgetService.appletConfigPopoverOpen = !DesktopWidgetService.appletConfigPopoverOpen
                }
            }

            // Visibility Toggle button
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 16
                color: visMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                Text {
                    anchors.centerIn: parent
                    text: barInspectorHost.isAppletVisible ? "visibility" : "visibility_off"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    color: barInspectorHost.isAppletVisible
                        ? (visMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                        : Colors.cfg.textSecondary
                }

                MouseArea {
                    id: visMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (barInspectorHost.selectedApplet)
                            DesktopWidgetService.toggleBarAppletVisibilityDiy(barInspectorHost.selectedZone, barInspectorHost.selectedApplet.id);
                    }
                }
            }

            // Delete Applet button
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: 16
                color: delApMa.containsMouse ? Qt.alpha(Colors.cfg.error, 0.22) : Colors.m3SurfaceContainer

                Text {
                    anchors.centerIn: parent
                    text: "delete"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    color: delApMa.containsMouse ? Colors.cfg.error : Colors.cfg.textSecondary
                }

                MouseArea {
                    id: delApMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (barInspectorHost.selectedApplet)
                            DesktopWidgetService.removeBarAppletDiy(barInspectorHost.selectedZone, barInspectorHost.selectedApplet.id);
                    }
                }
            }
        }
    }
}
