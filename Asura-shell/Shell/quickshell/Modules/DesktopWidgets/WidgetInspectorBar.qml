import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Asura
import qs.Services
import "Widgets/ClockWidgetConfig.js" as ClockConfig
import "Widgets/MediaWidgetConfig.js" as MediaConfig
import "Widgets/SpectrumWidgetConfig.js" as SpectrumConfig
import "Widgets/SystemMonitorWidgetConfig.js" as SysMonConfig
import "Widgets/BatteryWidgetConfig.js" as BatteryConfig
import "Widgets/TasksWidgetConfig.js" as TasksConfig

// Floating M3 Contextual Inspector Bar shown in DIY Mode whenever a widget is selected.
Rectangle {
    id: inspectorRoot

    readonly property var selectedWidget: {
        var _rev = DesktopWidgetService.dataRevision;
        return DesktopWidgetService.getWidgetById(DesktopWidgetService.selectedWidgetId);
    }
    readonly property var widgetMeta: selectedWidget ? DesktopWidgetService.getWidgetMeta(selectedWidget.type) : null
    readonly property bool hasSelection: selectedWidget !== null && widgetMeta !== null
    readonly property bool isClock: selectedWidget !== null && selectedWidget.type === "clock"
    readonly property bool isMedia: selectedWidget !== null && selectedWidget.type === "media"
    readonly property bool isSpectrum: selectedWidget !== null && selectedWidget.type === "spectrum"
    readonly property bool isSysMon: selectedWidget !== null && selectedWidget.type === "sysmon"
    readonly property bool isBattery: selectedWidget !== null && selectedWidget.type === "battery"
    readonly property bool isTasks: selectedWidget !== null && selectedWidget.type === "tasks"
    readonly property bool hasStyles: Boolean(widgetMeta && widgetMeta.styles && widgetMeta.styles.length > 0)
    readonly property bool widgetShowBackground: Boolean(selectedWidget && selectedWidget.options && selectedWidget.options.showBackground === true)
    readonly property string widgetColorTone: (selectedWidget && selectedWidget.options && selectedWidget.options.colorTone)
        ? String(selectedWidget.options.colorTone) : "primary"

    readonly property var clockCfg: isClock
        ? ClockConfig.normalizeClockOptions(selectedWidget.options, selectedWidget.mode, Boolean(Config.cfg && Config.cfg.clock24h))
        : ClockConfig.DEFAULT_OPTIONS
    readonly property var mediaCfg: isMedia
        ? MediaConfig.normalizeMediaOptions(selectedWidget.options)
        : MediaConfig.DEFAULT_OPTIONS
    readonly property var spectrumCfg: isSpectrum
        ? SpectrumConfig.normalizeSpectrumOptions(selectedWidget.options)
        : SpectrumConfig.DEFAULT_OPTIONS
    readonly property var sysMonCfg: isSysMon
        ? SysMonConfig.normalizeSysMonOptions(selectedWidget.options)
        : SysMonConfig.DEFAULT_OPTIONS
    readonly property var batteryCfg: isBattery
        ? BatteryConfig.normalizeBatteryOptions(selectedWidget.options)
        : BatteryConfig.DEFAULT_OPTIONS
    readonly property var tasksCfg: isTasks
        ? TasksConfig.normalizeTasksOptions(selectedWidget.options)
        : TasksConfig.DEFAULT_OPTIONS

    readonly property string activeStyleId: isClock ? clockCfg.style
        : (isMedia ? mediaCfg.style
        : (isSpectrum ? spectrumCfg.style
        : (isSysMon ? sysMonCfg.style
        : (isBattery ? batteryCfg.style
        : (isTasks ? tasksCfg.style : "")))))
    readonly property var activeStyleMeta: hasStyles ? DesktopWidgetService.getStyleMeta(selectedWidget.type, activeStyleId) : null
    readonly property string activeOrientation: isClock ? clockCfg.orientation
        : (isMedia ? mediaCfg.orientation
        : (isSpectrum ? spectrumCfg.orientation
        : (isSysMon ? sysMonCfg.orientation
        : (isBattery ? batteryCfg.orientation : "horizontal"))))
    readonly property bool supportsOrientation: isClock || isMedia || isSysMon || isBattery || (isSpectrum && !(activeStyleMeta && activeStyleMeta.polar === true) && spectrumCfg.edge === "none")
    readonly property bool supportsEdgeDock: isSpectrum && !(activeStyleMeta && activeStyleMeta.polar === true)

    readonly property bool isAnalogClock: Boolean(isClock && activeStyleMeta && activeStyleMeta.analog === true)
    readonly property bool clockShowDate: clockCfg.showDate
    readonly property bool clockUse24h: clockCfg.use24h
    readonly property int currentAngle: selectedWidget ? Math.round(Number(selectedWidget.rotation || 0)) : 0
    readonly property int currentScalePct: selectedWidget ? Math.round(Number(selectedWidget.scale || 1.0) * 100) : 100

    // Linked to DiyChromeSurface's bottom tray Style Gallery
    property bool styleGalleryActive: false
    signal styleGalleryToggled()

    readonly property bool perspectiveActive: DesktopWidgetService.distortModeActive && hasSelection
    readonly property bool hasPerspective: {
        if (!selectedWidget || !selectedWidget.options) return false;
        var o = selectedWidget.options;
        var keys = ["cornerTL", "cornerTR", "cornerBR", "cornerBL"];
        for (var i = 0; i < keys.length; i++) {
            var c = o[keys[i]];
            if (c && (Math.abs(Number(c.x || 0)) > 0.002 || Math.abs(Number(c.y || 0)) > 0.002))
                return true;
        }
        return false;
    }

    onVisibleChanged: {
        if (!visible && (angleInput.focus || angleInput.activeFocus)) {
            angleInput.focus = false;
            DesktopWidgetService.chromeSearchFocused = false;
        }
    }
    onHasSelectionChanged: {
        if (!hasSelection && (angleInput.focus || angleInput.activeFocus)) {
            angleInput.focus = false;
            DesktopWidgetService.chromeSearchFocused = false;
        }
    }

    visible: hasSelection
    implicitWidth: inspectorRow.implicitWidth + 24
    implicitHeight: 48
    width: implicitWidth
    height: implicitHeight
    radius: Config.m3PillRadius(height)
    color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.98)

    opacity: hasSelection ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    // Soft floating elevation shadow behind the contextual inspector bar
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        anchors.topMargin: 0
        anchors.bottomMargin: -6
        radius: parent.radius + 4
        color: Qt.rgba(0, 0, 0, 0.30)
        z: -1
    }

    // Absorb stray clicks (and blur angle input if clicking elsewhere on the bar)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: {
            if (angleInput.focus || angleInput.activeFocus) {
                angleInput.focus = false;
                DesktopWidgetService.chromeSearchFocused = false;
            }
        }
    }

    RowLayout {
        id: inspectorRow
        anchors.centerIn: parent
        spacing: 8

        // Widget type pill
        RowLayout {
            spacing: 6

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: inspectorRoot.widgetMeta ? inspectorRoot.widgetMeta.icon : "widgets"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: Colors.cfg.primary
                }
            }

            Text {
                text: inspectorRoot.widgetMeta ? inspectorRoot.widgetMeta.name : ""
                font.family: "Google Sans"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: Colors.cfg.textBright
            }
        }

        // Divider
        Rectangle {
            implicitWidth: 1
            implicitHeight: 22
            color: Qt.alpha(Colors.cfg.textBright, 0.12)
        }

        // Generic Visual Modes selector (for non-styled future widgets)
        RowLayout {
            visible: !inspectorRoot.hasStyles
            spacing: 4

            Repeater {
                model: (!inspectorRoot.hasStyles && inspectorRoot.widgetMeta && inspectorRoot.widgetMeta.modes) ? inspectorRoot.widgetMeta.modes : []

                delegate: Rectangle {
                    id: modeChip
                    required property var modelData
                    readonly property bool isCurrent: inspectorRoot.selectedWidget && inspectorRoot.selectedWidget.mode === modelData.id

                    implicitWidth: modeChipLbl.implicitWidth + 22
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: isCurrent
                        ? Colors.m3SecondaryContainer
                        : (modeMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 110 } }

                    Text {
                        id: modeChipLbl
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        font.weight: modeChip.isCurrent ? Font.DemiBold : Font.Medium
                        color: modeChip.isCurrent ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }

                    MouseArea {
                        id: modeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorRoot.selectedWidget) {
                                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                                    "mode": modelData.id
                                }, true, true);
                            }
                        }
                    }
                }
            }
        }

        // Shared Axis 1: Active Style indicator / Bottom Style Gallery toggle (for any styled widget)
        Rectangle {
            id: stylePickerBtn
            visible: inspectorRoot.hasStyles
            implicitWidth: stylePickerBtnRow.implicitWidth + 18
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: inspectorRoot.styleGalleryActive
                ? Colors.m3SecondaryContainer
                : (stylePickerBtnMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.10) : Colors.m3SurfaceContainer)

            Behavior on color { ColorAnimation { duration: 110 } }

            RowLayout {
                id: stylePickerBtnRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    text: inspectorRoot.activeStyleMeta ? inspectorRoot.activeStyleMeta.icon : "palette"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: inspectorRoot.styleGalleryActive ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                }

                Text {
                    text: inspectorRoot.activeStyleMeta ? inspectorRoot.activeStyleMeta.label : qsTr("Style")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: inspectorRoot.styleGalleryActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                }
            }

            ToolTip.visible: stylePickerBtnMa.containsMouse
            ToolTip.delay: 350
            ToolTip.text: inspectorRoot.styleGalleryActive ? qsTr("Show all widgets in tray") : qsTr("Browse styles in tray")

            MouseArea {
                id: stylePickerBtnMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: inspectorRoot.styleGalleryToggled()
            }
        }

        // Divider
        Rectangle {
            visible: inspectorRoot.supportsOrientation
            implicitWidth: 1
            implicitHeight: 22
            color: Qt.alpha(Colors.cfg.textBright, 0.12)
        }

        // Shared Axis 2: Orientation toggle (Horizontal / Vertical)
        Rectangle {
            visible: inspectorRoot.supportsOrientation
            implicitWidth: orientRow.implicitWidth + 6
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            Row {
                id: orientRow
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: ClockConfig.ORIENTATIONS

                    delegate: Rectangle {
                        id: orientBtn
                        required property var modelData
                        readonly property bool activeOrient: inspectorRoot.activeOrientation === modelData.id

                        width: 34
                        height: 26
                        radius: Config.m3PillRadius(height)
                        color: activeOrient
                            ? Colors.m3SecondaryContainer
                            : (orientMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : "transparent")

                        Behavior on color { ColorAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            color: orientBtn.activeOrient ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        ToolTip.visible: orientMa.containsMouse
                        ToolTip.delay: 350
                        ToolTip.text: modelData.label

                        MouseArea {
                            id: orientMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (inspectorRoot.selectedWidget) {
                                    DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                                        "options": { "orientation": modelData.id }
                                    }, true, true);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Clock Axis 3: Show/Hide Date toggle pill
        Rectangle {
            id: dateChip
            visible: inspectorRoot.isClock
            implicitWidth: dateRow.implicitWidth + 18
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: inspectorRoot.clockShowDate
                ? Colors.m3SecondaryContainer
                : (dateMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

            Behavior on color { ColorAnimation { duration: 110 } }

            RowLayout {
                id: dateRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    text: "calendar_today"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 14
                    color: inspectorRoot.clockShowDate ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }

                Text {
                    text: qsTr("Date")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.weight: inspectorRoot.clockShowDate ? Font.DemiBold : Font.Medium
                    color: inspectorRoot.clockShowDate ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                }
            }

            MouseArea {
                id: dateMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (inspectorRoot.selectedWidget) {
                        DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                            "options": { "showDate": !inspectorRoot.clockShowDate }
                        }, true, true);
                    }
                }
            }
        }

        // Clock-specific 12h / 24h segmented toggle (digital styles only)
        Rectangle {
            visible: inspectorRoot.isClock && !inspectorRoot.isAnalogClock
            implicitWidth: 1
            implicitHeight: 22
            color: Qt.alpha(Colors.cfg.textBright, 0.12)
        }

        Rectangle {
            visible: inspectorRoot.isClock && !inspectorRoot.isAnalogClock
            implicitWidth: fmtRow.implicitWidth + 6
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            Row {
                id: fmtRow
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: [
                        { "label": "12h", "val": false },
                        { "label": "24h", "val": true }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool activeFmt: inspectorRoot.clockUse24h === modelData.val

                        width: 40
                        height: 26
                        radius: Config.m3PillRadius(height)
                        color: activeFmt ? Colors.m3SecondaryContainer : "transparent"

                        Behavior on color { ColorAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: activeFmt ? Font.Bold : Font.Medium
                            color: activeFmt ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (inspectorRoot.selectedWidget) {
                                    DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                                        "options": { "use24h": modelData.val }
                                    }, true, true);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Media-specific toggles (Controls / Progress / Auto-hide)
        RowLayout {
            visible: inspectorRoot.isMedia
            spacing: 6

            Repeater {
                model: [
                    { "key": "showControls", "label": qsTr("Controls"), "icon": "play_circle",    "val": inspectorRoot.mediaCfg.showControls },
                    { "key": "showProgress", "label": qsTr("Progress"), "icon": "linear_scale",   "val": inspectorRoot.mediaCfg.showProgress },
                    { "key": "hideWhenIdle", "label": qsTr("Auto-hide"), "icon": "visibility_off", "val": inspectorRoot.mediaCfg.hideWhenIdle }
                ]

                delegate: Rectangle {
                    id: mediaOptChip
                    required property var modelData
                    implicitWidth: mediaOptRow.implicitWidth + 16
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: modelData.val
                        ? Colors.m3SecondaryContainer
                        : (mediaOptMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 110 } }

                    RowLayout {
                        id: mediaOptRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: mediaOptChip.modelData.icon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: mediaOptChip.modelData.val ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                        Text {
                            text: mediaOptChip.modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: mediaOptChip.modelData.val ? Font.DemiBold : Font.Medium
                            color: mediaOptChip.modelData.val ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }
                    }

                    MouseArea {
                        id: mediaOptMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorRoot.selectedWidget) {
                                var p = {};
                                p[mediaOptChip.modelData.key] = !mediaOptChip.modelData.val;
                                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "options": p }, true, true);
                            }
                        }
                    }
                }
            }
        }

        // Spectrum Edge Dock (1-click full-width Top/Bottom or full-height Left/Right)
        Rectangle {
            visible: inspectorRoot.supportsEdgeDock
            implicitWidth: 1
            implicitHeight: 22
            color: Qt.alpha(Colors.cfg.textBright, 0.12)
        }

        Rectangle {
            visible: inspectorRoot.supportsEdgeDock
            implicitWidth: edgeDockRow.implicitWidth + 6
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            Row {
                id: edgeDockRow
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: SpectrumConfig.EDGES

                    delegate: Rectangle {
                        id: edgeBtn
                        required property var modelData
                        readonly property bool activeEdge: inspectorRoot.spectrumCfg.edge === modelData.id

                        width: 30
                        height: 26
                        radius: Config.m3PillRadius(height)
                        color: activeEdge
                            ? Colors.m3SecondaryContainer
                            : (edgeMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : "transparent")

                        Behavior on color { ColorAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            color: edgeBtn.activeEdge ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        ToolTip.visible: edgeMa.containsMouse
                        ToolTip.delay: 350
                        ToolTip.text: modelData.label

                        MouseArea {
                            id: edgeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (inspectorRoot.selectedWidget) {
                                    var nextEdge = modelData.id;
                                    var patch = { "options": { "edge": nextEdge } };
                                    if (nextEdge === "bottom" || nextEdge === "top") {
                                        patch.options.orientation = "horizontal";
                                        patch.rotation = 0;
                                    } else if (nextEdge === "left" || nextEdge === "right") {
                                        patch.options.orientation = "vertical";
                                        patch.rotation = 0;
                                    }
                                    DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, patch, true, true);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Spectrum Bars / Detail stepper + Opacity stepper
        Rectangle {
            visible: inspectorRoot.isSpectrum
            implicitWidth: barsStepRow.implicitWidth + 10
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            function _stepBars(delta) {
                if (!inspectorRoot.selectedWidget) return;
                var cur = inspectorRoot.spectrumCfg.barCount > 0
                    ? inspectorRoot.spectrumCfg.barCount
                    : (inspectorRoot.spectrumCfg.edge !== "none" ? 56 : (inspectorRoot.spectrumCfg.style === "radial" ? 36 : 28));
                var next = Math.max(12, Math.min(96, Math.round((cur + delta) / 4) * 4));
                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                    "options": { "barCount": next }
                }, true, true);
            }

            WheelHandler {
                onWheel: (ev) => parent._stepBars(ev.angleDelta.y > 0 ? 4 : -4)
            }

            Row {
                id: barsStepRow
                anchors.centerIn: parent
                spacing: 3

                Rectangle {
                    width: 22; height: 22; radius: 11
                    anchors.verticalCenter: parent.verticalCenter
                    color: barsMinusMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.12) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "remove"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 13
                        color: Colors.cfg.textSecondary
                    }
                    MouseArea {
                        id: barsMinusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: barsStepRow.parent._stepBars(-8)
                    }
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "bar_chart"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 13
                        color: Colors.cfg.primary
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: inspectorRoot.spectrumCfg.barCount > 0 ? String(inspectorRoot.spectrumCfg.barCount) : qsTr("Auto")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Colors.cfg.textBright
                    }
                }

                Rectangle {
                    width: 22; height: 22; radius: 11
                    anchors.verticalCenter: parent.verticalCenter
                    color: barsPlusMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.12) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "add"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 13
                        color: Colors.cfg.textSecondary
                    }
                    MouseArea {
                        id: barsPlusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: barsStepRow.parent._stepBars(8)
                    }
                }
            }

            ToolTip.visible: barsMinusMa.containsMouse || barsPlusMa.containsMouse
            ToolTip.delay: 350
            ToolTip.text: qsTr("Bars / detail count (scroll or click - / +)")
        }

        Rectangle {
            visible: inspectorRoot.isSpectrum
            implicitWidth: opStepRow.implicitWidth + 10
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            function _stepOpacity(delta) {
                if (!inspectorRoot.selectedWidget) return;
                var cur = Number(inspectorRoot.spectrumCfg.spectrumOpacity || 1.0);
                var next = Math.max(0.2, Math.min(1.0, Math.round((cur + delta) * 10) / 10));
                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                    "options": { "spectrumOpacity": next }
                }, true, true);
            }

            WheelHandler {
                onWheel: (ev) => parent._stepOpacity(ev.angleDelta.y > 0 ? 0.1 : -0.1)
            }

            Row {
                id: opStepRow
                anchors.centerIn: parent
                spacing: 3

                Rectangle {
                    width: 22; height: 22; radius: 11
                    anchors.verticalCenter: parent.verticalCenter
                    color: opMinusMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.12) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "remove"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 13
                        color: Colors.cfg.textSecondary
                    }
                    MouseArea {
                        id: opMinusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: opStepRow.parent._stepOpacity(-0.1)
                    }
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "opacity"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 13
                        color: Colors.cfg.primary
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(Number(inspectorRoot.spectrumCfg.spectrumOpacity || 1.0) * 100) + "%"
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: Colors.cfg.textBright
                    }
                }

                Rectangle {
                    width: 22; height: 22; radius: 11
                    anchors.verticalCenter: parent.verticalCenter
                    color: opPlusMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.12) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "add"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 13
                        color: Colors.cfg.textSecondary
                    }
                    MouseArea {
                        id: opPlusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: opStepRow.parent._stepOpacity(0.1)
                    }
                }
            }

            ToolTip.visible: opMinusMa.containsMouse || opPlusMa.containsMouse
            ToolTip.delay: 350
            ToolTip.text: qsTr("Spectrum opacity (scroll or click - / +)")
        }

        // Spectrum-specific toggles (Mirror / Peak Caps / Auto-hide)
        RowLayout {
            visible: inspectorRoot.isSpectrum
            spacing: 4

            Repeater {
                model: [
                    { "key": "mirror",       "label": qsTr("Mirror"),    "icon": "flip",           "val": inspectorRoot.spectrumCfg.mirror },
                    { "key": "peakCaps",     "label": qsTr("Peaks"),     "icon": "show_chart",     "val": inspectorRoot.spectrumCfg.peakCaps },
                    { "key": "hideWhenIdle", "label": qsTr("Auto-hide"), "icon": "visibility_off", "val": inspectorRoot.spectrumCfg.hideWhenIdle }
                ]

                delegate: Rectangle {
                    id: specOptChip
                    required property var modelData
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: modelData.val
                        ? Colors.m3SecondaryContainer
                        : (specOptMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 110 } }

                    Text {
                        anchors.centerIn: parent
                        text: specOptChip.modelData.icon
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
                        color: specOptChip.modelData.val ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                    }

                    ToolTip.visible: specOptMa.containsMouse
                    ToolTip.delay: 300
                    ToolTip.text: specOptChip.modelData.label

                    MouseArea {
                        id: specOptMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorRoot.selectedWidget) {
                                var p = {};
                                p[specOptChip.modelData.key] = !specOptChip.modelData.val;
                                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "options": p }, true, true);
                            }
                        }
                    }
                }
            }
        }

        // System Monitor contextual toggles (CPU / RAM / GPU / Temp / Labels)
        RowLayout {
            visible: inspectorRoot.isSysMon
            spacing: 4

            Repeater {
                model: [
                    { "key": "showCpu",    "label": "CPU",    "val": inspectorRoot.sysMonCfg.showCpu },
                    { "key": "showRam",    "label": "RAM",    "val": inspectorRoot.sysMonCfg.showRam },
                    { "key": "showGpu",    "label": "GPU",    "val": inspectorRoot.sysMonCfg.showGpu },
                    { "key": "showTemp",   "label": "Temp",   "val": inspectorRoot.sysMonCfg.showTemp },
                    { "key": "showLabels", "label": "Labels", "val": inspectorRoot.sysMonCfg.showLabels }
                ]

                delegate: Rectangle {
                    id: sysOptChip
                    required property var modelData
                    implicitWidth: sysOptTxt.implicitWidth + 16
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: modelData.val
                        ? Colors.m3SecondaryContainer
                        : (sysOptMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 110 } }

                    Text {
                        id: sysOptTxt
                        anchors.centerIn: parent
                        text: sysOptChip.modelData.label
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: sysOptChip.modelData.val ? Font.DemiBold : Font.Medium
                        color: sysOptChip.modelData.val ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }

                    MouseArea {
                        id: sysOptMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorRoot.selectedWidget) {
                                var p = {};
                                p[sysOptChip.modelData.key] = !sysOptChip.modelData.val;
                                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "options": p }, true, true);
                            }
                        }
                    }
                }
            }
        }

        // Battery & Power contextual toggles (Bluetooth / Details)
        RowLayout {
            visible: inspectorRoot.isBattery
            spacing: 6

            Repeater {
                model: [
                    { "key": "showBluetooth", "label": qsTr("Bluetooth"), "icon": "bluetooth", "val": inspectorRoot.batteryCfg.showBluetooth },
                    { "key": "showDetails",   "label": qsTr("Details"),   "icon": "bolt",      "val": inspectorRoot.batteryCfg.showDetails }
                ]

                delegate: Rectangle {
                    id: batOptChip
                    required property var modelData
                    implicitWidth: batOptRow.implicitWidth + 16
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: modelData.val
                        ? Colors.m3SecondaryContainer
                        : (batOptMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 110 } }

                    RowLayout {
                        id: batOptRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            text: batOptChip.modelData.icon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: batOptChip.modelData.val ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                        Text {
                            text: batOptChip.modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: batOptChip.modelData.val ? Font.DemiBold : Font.Medium
                            color: batOptChip.modelData.val ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }
                    }

                    MouseArea {
                        id: batOptMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorRoot.selectedWidget) {
                                var p = {};
                                p[batOptChip.modelData.key] = !batOptChip.modelData.val;
                                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "options": p }, true, true);
                            }
                        }
                    }
                }
            }
        }

        // Tasks / To-Do contextual controls (Limit 3/5/8 + Done + Header)
        RowLayout {
            visible: inspectorRoot.isTasks
            spacing: 6

            Rectangle {
                visible: inspectorRoot.tasksCfg.style !== "focus"
                implicitWidth: limRow.implicitWidth + 6
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SurfaceContainer

                Row {
                    id: limRow
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: [3, 5, 8]
                        delegate: Rectangle {
                            required property int modelData
                            readonly property bool activeLim: inspectorRoot.tasksCfg.maxItems === modelData
                            width: 26; height: 26; radius: 13
                            color: activeLim ? Colors.m3SecondaryContainer : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: String(modelData)
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: activeLim ? Font.Bold : Font.Medium
                                color: activeLim ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (inspectorRoot.selectedWidget) {
                                        DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                                            "options": { "maxItems": modelData }
                                        }, true, true);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Repeater {
                model: [
                    { "key": "showCompleted", "label": qsTr("Done"),   "icon": "check_circle", "val": inspectorRoot.tasksCfg.showCompleted },
                    { "key": "showHeader",    "label": qsTr("Header"), "icon": "title",        "val": inspectorRoot.tasksCfg.showHeader }
                ]

                delegate: Rectangle {
                    id: tskOptChip
                    required property var modelData
                    implicitWidth: tskOptRow.implicitWidth + 16
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: modelData.val
                        ? Colors.m3SecondaryContainer
                        : (tskOptMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 110 } }

                    RowLayout {
                        id: tskOptRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            text: tskOptChip.modelData.icon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: tskOptChip.modelData.val ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                        Text {
                            text: tskOptChip.modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: tskOptChip.modelData.val ? Font.DemiBold : Font.Medium
                            color: tskOptChip.modelData.val ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }
                    }

                    MouseArea {
                        id: tskOptMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorRoot.selectedWidget) {
                                var p = {};
                                p[tskOptChip.modelData.key] = !tskOptChip.modelData.val;
                                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "options": p }, true, true);
                            }
                        }
                    }
                }
            }
        }

        // Universal per-widget 3-tone dynamic palette selector (Primary / Secondary / Tertiary)
        Rectangle {
            implicitWidth: 1
            implicitHeight: 22
            color: Qt.alpha(Colors.cfg.textBright, 0.12)
        }

        Rectangle {
            id: colorTonePill
            implicitWidth: toneRow.implicitWidth + 10
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            Row {
                id: toneRow
                anchors.centerIn: parent
                spacing: 5

                Repeater {
                    model: [
                        { "id": "primary", "label": qsTr("Accent tone"), "col": Colors.cfg.primary },
                        { "id": "light",   "label": qsTr("Light / Mono"), "col": Colors.cfg.textBright },
                        { "id": "dark",    "label": qsTr("Dark / Ink"),   "col": Colors.m3SurfaceContainerLowest }
                    ]

                    delegate: Item {
                        id: toneDotHost
                        required property var modelData
                        readonly property bool activeTone: inspectorRoot.widgetColorTone === modelData.id
                        width: 20
                        height: 20

                        Rectangle {
                            anchors.centerIn: parent
                            width: toneDotHost.activeTone ? 18 : (toneDotMa.containsMouse ? 16 : 14)
                            height: width
                            radius: width * 0.5
                            color: toneDotHost.modelData.col
                            border.width: toneDotHost.activeTone ? 2 : 1
                            border.color: toneDotHost.activeTone
                                ? Colors.cfg.textBright
                                : Qt.alpha(Colors.cfg.textBright, 0.25)

                            Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        }

                        ToolTip.visible: toneDotMa.containsMouse
                        ToolTip.delay: 300
                        ToolTip.text: toneDotHost.modelData.label

                        MouseArea {
                            id: toneDotMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (inspectorRoot.selectedWidget) {
                                    DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                                        "options": { "colorTone": toneDotHost.modelData.id }
                                    }, true, true);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Universal per-widget translucent background toggle (available for ALL widget types)

        Rectangle {
            id: bgChip
            implicitWidth: bgRow.implicitWidth + 16
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: inspectorRoot.widgetShowBackground
                ? Colors.m3SecondaryContainer
                : (bgMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

            Behavior on color { ColorAnimation { duration: 110 } }

            RowLayout {
                id: bgRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    text: inspectorRoot.widgetShowBackground ? "layers" : "layers_clear"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: inspectorRoot.widgetShowBackground ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }

                Text {
                    text: qsTr("Bg")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.weight: inspectorRoot.widgetShowBackground ? Font.DemiBold : Font.Medium
                    color: inspectorRoot.widgetShowBackground ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                }
            }

            ToolTip.visible: bgMa.containsMouse
            ToolTip.delay: 350
            ToolTip.text: qsTr("Toggle widget background card")

            MouseArea {
                id: bgMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (inspectorRoot.selectedWidget) {
                        DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                            "options": { "showBackground": !inspectorRoot.widgetShowBackground }
                        }, true, true);
                    }
                }
            }
        }

        // Editable Angle chip (type exact degrees, scroll ±5°, or click icon to reset to 0°)
        Rectangle {
            id: angleChip
            visible: !(inspectorRoot.isSpectrum && inspectorRoot.spectrumCfg.edge !== "none")
            implicitWidth: angleChipRow.implicitWidth + 14
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: (angleInput.focus || angleInput.activeFocus)
                ? Colors.m3SecondaryContainer
                : (angleIconMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)
            border.width: (angleInput.focus || angleInput.activeFocus) ? 1.5 : 0
            border.color: Colors.cfg.primary

            Behavior on color { ColorAnimation { duration: 110 } }

            function _applyAngle(deg) {
                if (!inspectorRoot.selectedWidget) return;
                var n = Number(deg);
                if (isNaN(n)) return;
                var norm = Math.round(n) % 360;
                if (norm > 180) norm -= 360;
                if (norm < -180) norm += 360;
                if (norm === -0) norm = 0;
                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "rotation": norm }, true, true);
            }

            WheelHandler {
                onWheel: (ev) => {
                    var step = (ev.modifiers & Qt.ShiftModifier) ? 1 : 5;
                    angleChip._applyAngle(inspectorRoot.currentAngle + (ev.angleDelta.y > 0 ? step : -step));
                }
            }

            RowLayout {
                id: angleChipRow
                anchors.centerIn: parent
                spacing: 3

                Item {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 22

                    Text {
                        anchors.centerIn: parent
                        text: inspectorRoot.currentAngle !== 0 ? "rotate_left" : "screen_rotation_alt"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: inspectorRoot.currentAngle !== 0 ? Colors.cfg.primary : Colors.cfg.textSecondary
                    }

                    ToolTip.visible: angleIconMa.containsMouse
                    ToolTip.delay: 350
                    ToolTip.text: inspectorRoot.currentAngle !== 0 ? qsTr("Reset angle to 0°") : qsTr("Widget rotation (type or scroll)")

                    MouseArea {
                        id: angleIconMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorRoot.currentAngle !== 0) {
                                angleChip._applyAngle(0);
                            } else {
                                angleInput.forceActiveFocus();
                                angleInput.selectAll();
                            }
                        }
                    }
                }

                TextInput {
                    id: angleInput
                    Layout.preferredWidth: 32
                    Layout.alignment: Qt.AlignVCenter
                    text: String(inspectorRoot.currentAngle)
                    horizontalAlignment: TextInput.AlignRight
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: (angleInput.focus || angleInput.activeFocus) ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    selectionColor: Qt.alpha(Colors.cfg.primary, 0.35)
                    selectedTextColor: Colors.cfg.textBright
                    selectByMouse: true
                    maximumLength: 4
                    validator: IntValidator { bottom: -360; top: 360 }

                    function _commit() {
                        var parsed = parseInt(text.trim(), 10);
                        if (!isNaN(parsed)) {
                            angleChip._applyAngle(parsed);
                        }
                        text = String(inspectorRoot.currentAngle);
                    }

                    // On Wayland layershell, DiyChromeSurface starts with WlrKeyboardFocus.None,
                    // so clicking a TextInput sets `focus = true` before `activeFocus` can become true.
                    // Raising `chromeSearchFocused` on `focus` immediately promotes DiyChromeSurface
                    // to WlrKeyboardFocus.Exclusive so keystrokes go straight into angleInput!
                    onFocusChanged: {
                        DesktopWidgetService.chromeSearchFocused = focus;
                        if (focus) {
                            Qt.callLater(function() {
                                if (angleInput.focus) {
                                    angleInput.forceActiveFocus();
                                    angleInput.selectAll();
                                }
                            });
                        } else {
                            _commit();
                        }
                    }

                    onActiveFocusChanged: {
                        if (activeFocus) {
                            DesktopWidgetService.chromeSearchFocused = true;
                            Qt.callLater(function() { angleInput.selectAll(); });
                        }
                    }

                    onAccepted: {
                        _commit();
                        focus = false;
                    }

                    Keys.onEscapePressed: {
                        text = String(inspectorRoot.currentAngle);
                        focus = false;
                    }

                    Connections {
                        target: inspectorRoot
                        function onCurrentAngleChanged() {
                            if (!angleInput.focus && !angleInput.activeFocus)
                                angleInput.text = String(inspectorRoot.currentAngle);
                        }
                    }
                }

                Text {
                    text: "°"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: angleInput.activeFocus ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }
            }
        }

        // 3D Free Distort toggle (unlocks the 4 corner pins directly on the widget)
        Rectangle {
            visible: !(inspectorRoot.isSpectrum && inspectorRoot.spectrumCfg.edge !== "none")
            implicitWidth: perspBtnRow.implicitWidth + 16
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: inspectorRoot.perspectiveActive
                ? Colors.cfg.primary
                : (inspectorRoot.hasPerspective
                    ? Colors.m3SecondaryContainer
                    : (perspBtnMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer))
            Behavior on color { ColorAnimation { duration: 110 } }

            Row {
                id: perspBtnRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "3d_rotation"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: inspectorRoot.perspectiveActive
                        ? Colors.cfg.on_primary
                        : (inspectorRoot.hasPerspective ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("3D")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: inspectorRoot.perspectiveActive
                        ? Colors.cfg.on_primary
                        : (inspectorRoot.hasPerspective ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                }
            }

            ToolTip.visible: perspBtnMa.containsMouse
            ToolTip.delay: 350
            ToolTip.text: inspectorRoot.perspectiveActive
                ? qsTr("Finish 3D corner distortion")
                : qsTr("Unlock 4 corners to distort widget perspective")

            MouseArea {
                id: perspBtnMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: DesktopWidgetService.distortModeActive = !DesktopWidgetService.distortModeActive
            }
        }

        // Quick 1-click Reset 3D Distortion chip (appears only when corners are distorted)
        Rectangle {
            visible: inspectorRoot.hasPerspective && !(inspectorRoot.isSpectrum && inspectorRoot.spectrumCfg.edge !== "none")
            implicitWidth: 32
            implicitHeight: 32
            radius: 16
            color: reset3dMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer
            Behavior on color { ColorAnimation { duration: 110 } }

            Text {
                anchors.centerIn: parent
                text: "restart_alt"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 16
                color: reset3dMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
            }

            ToolTip.visible: reset3dMa.containsMouse
            ToolTip.delay: 350
            ToolTip.text: qsTr("Reset 3D perspective to flat")

            MouseArea {
                id: reset3dMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (!inspectorRoot.selectedWidget) return;
                    DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                        "options": {
                            "cornerTL": { "x": 0, "y": 0 },
                            "cornerTR": { "x": 0, "y": 0 },
                            "cornerBR": { "x": 0, "y": 0 },
                            "cornerBL": { "x": 0, "y": 0 }
                        }
                    });
                }
            }
        }

        // Optional Reset Size chip (only when scaled away from 100%)
        Rectangle {
            visible: Math.abs(inspectorRoot.currentScalePct - 100) >= 2
            implicitWidth: resetSzRow.implicitWidth + 16
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: resetSzMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

            RowLayout {
                id: resetSzRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    text: "aspect_ratio"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Colors.cfg.primary
                }
                Text {
                    text: inspectorRoot.currentScalePct + "%"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.cfg.textBright
                }
            }

            MouseArea {
                id: resetSzMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (inspectorRoot.selectedWidget) {
                        DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "scale": 1.0 }, true, true);
                    }
                }
            }
        }

        // Delete button
        Rectangle {
            implicitWidth: 32
            implicitHeight: 32
            radius: 16
            color: delMa.containsMouse ? Qt.alpha(Colors.cfg.error, 0.22) : Colors.m3SurfaceContainer

            Behavior on color { ColorAnimation { duration: 110 } }

            Text {
                anchors.centerIn: parent
                text: "delete"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 17
                color: delMa.containsMouse ? Colors.cfg.error : Colors.cfg.textSecondary
            }

            MouseArea {
                id: delMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (inspectorRoot.selectedWidget) {
                        DesktopWidgetService.removeWidget(inspectorRoot.selectedWidget.id);
                    }
                }
            }
        }
    }
}
