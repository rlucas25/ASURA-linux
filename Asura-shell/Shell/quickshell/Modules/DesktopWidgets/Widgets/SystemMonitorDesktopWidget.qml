import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services
import "SystemMonitorWidgetConfig.js" as SysMonConfig

Item {
    id: sysRoot

    property string widgetMode: "default"
    property var widgetOptions: ({})
    property real widgetScale: 1.0
    property bool previewMode: false

    readonly property var resolvedConfig: SysMonConfig.normalizeSysMonOptions(widgetOptions)
    readonly property string sysStyle: resolvedConfig.style
    readonly property bool isVertical: resolvedConfig.orientation === "vertical"
    readonly property bool showLabels: resolvedConfig.showLabels
    readonly property real s: isNaN(widgetScale) ? 1.0 : Math.max(0.15, widgetScale)

    // Universal 3-tone mini-palette
    readonly property string colorTone: (widgetOptions && widgetOptions.colorTone) ? String(widgetOptions.colorTone) : "primary"
    readonly property var widgetPal: DesktopWidgetService.resolveWidgetPalette(colorTone)
    readonly property color inkPrimary: widgetPal.inkPrimary
    readonly property color inkSecondary: widgetPal.inkSecondary
    readonly property color inkAccent: widgetPal.inkAccent

    function metricAccent(id) {
        if (id === "ram") return widgetPal.accent2;
        if (id === "gpu") return widgetPal.accent3;
        if (id === "temp") {
            if (tempVal >= 80) return widgetPal.accentError;
            if (tempVal >= 60) return widgetPal.accentWarm;
            return widgetPal.accentSuccess;
        }
        return widgetPal.inkAccent;
    }

    property bool _subscribed: false
    Component.onCompleted: {
        if (!previewMode) {
            SystemMonitorService.subscribe();
            _subscribed = true;
        }
    }
    Component.onDestruction: {
        if (_subscribed) {
            SystemMonitorService.unsubscribe();
            _subscribed = false;
        }
    }

    // Live vs preview telemetry values (updated smoothly without recreating Repeater delegates!)
    readonly property real cpuVal: previewMode ? 34 : Math.max(0, Math.min(100, Number(SystemMonitorService.cpuPercent || 0)))
    readonly property real ramVal: previewMode ? 58 : Math.max(0, Math.min(100, Number(SystemMonitorService.memPercent || 0)))
    readonly property bool hasGpu: previewMode ? true : Boolean(SystemMonitorService.gpuAvailable)
    readonly property real gpuVal: previewMode ? 42 : Math.max(0, Math.min(100, Number(SystemMonitorService.gpuPercent || 0)))
    readonly property int tempVal: previewMode ? 56 : Math.max(0, Math.round(Number(SystemMonitorService.cpuTemp || SystemMonitorService.gpuTemp || 0)))

    readonly property var cpuHist: previewMode ? [22, 28, 35, 31, 40, 38, 29, 33, 44, 41, 36, 32, 30, 35, 37, 34] : (SystemMonitorService.cpuHistory || [])
    readonly property var ramHist: previewMode ? [52, 53, 54, 54, 55, 56, 56, 57, 57, 58, 57, 58, 58, 59, 58, 58] : (SystemMonitorService.ramHistory || [])
    readonly property var gpuHist: previewMode ? [18, 24, 30, 38, 45, 52, 48, 40, 36, 44, 50, 46, 41, 39, 43, 42] : (SystemMonitorService.gpuHistory || [])

    // STABLE metric ID lists: ONLY change when toggles change, NEVER on poll updates (zero flicker!)
    readonly property var metricIds: {
        var ids = [];
        if (resolvedConfig.showCpu) ids.push("cpu");
        if (resolvedConfig.showRam) ids.push("ram");
        if (resolvedConfig.showGpu && hasGpu) ids.push("gpu");
        if (resolvedConfig.showTemp) ids.push("temp");
        if (ids.length === 0) ids.push("cpu");
        return ids;
    }

    readonly property var graphMetricIds: {
        var ids = [];
        for (var i = 0; i < metricIds.length; i++) {
            if (metricIds[i] !== "temp") ids.push(metricIds[i]);
        }
        if (ids.length === 0) ids.push(metricIds[0]);
        return ids;
    }

    function metricLabel(id) {
        if (id === "cpu") return "CPU";
        if (id === "ram") return "RAM";
        if (id === "gpu") return "GPU";
        return "TEMP";
    }

    function metricIcon(id) {
        if (id === "cpu") return "memory";
        if (id === "ram") return "storage";
        if (id === "gpu") return "developer_board";
        return "device_thermostat";
    }

    function metricText(id) {
        if (id === "cpu") return Math.round(cpuVal) + "%";
        if (id === "ram") return Math.round(ramVal) + "%";
        if (id === "gpu") return Math.round(gpuVal) + "%";
        return tempVal + "°";
    }

    function metricRatio(id) {
        if (id === "cpu") return cpuVal / 100.0;
        if (id === "ram") return ramVal / 100.0;
        if (id === "gpu") return gpuVal / 100.0;
        return Math.max(0, Math.min(1, (tempVal - 25) / 70.0));
    }

    function metricHist(id) {
        if (id === "cpu") return cpuHist;
        if (id === "ram") return ramHist;
        if (id === "gpu") return gpuHist;
        return [];
    }

    // =========================================================================
    // STYLE 1: RINGS — Orbital circular gauges per active metric
    // =========================================================================
    Item {
        visible: sysRoot.sysStyle === "rings"
        anchors.fill: parent

        Grid {
            anchors.centerIn: parent
            columns: sysRoot.isVertical ? 1 : sysRoot.metricIds.length
            spacing: Math.max(6, Math.round(12 * sysRoot.s))

            Repeater {
                model: sysRoot.metricIds
                delegate: Item {
                    id: ringItem
                    required property string modelData
                    readonly property real liveRatio: sysRoot.metricRatio(modelData)
                    readonly property string liveText: sysRoot.metricText(modelData)
                    width: Math.max(46, Math.round(84 * sysRoot.s))
                    height: Math.max(46, Math.round(84 * sysRoot.s))

                    Canvas {
                        id: ringCanvas
                        anchors.fill: parent
                        antialiasing: true
                        renderTarget: Canvas.Image
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        property real ratioVal: ringItem.liveRatio
                        Behavior on ratioVal { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        property color accCol: sysRoot.metricAccent(ringItem.modelData)
                        property color fgCol: sysRoot.inkPrimary
                        onRatioValChanged: requestPaint()
                        onAccColChanged: requestPaint()
                        onFgColChanged: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d");
                            if (!ctx || width <= 4 || height <= 4) return;
                            ctx.reset();
                            ctx.clearRect(0, 0, width, height);
                            var cx = width * 0.5, cy = height * 0.5;
                            var lw = Math.max(3, 5.5 * sysRoot.s);
                            var r = Math.min(cx, cy) - lw;
                            var startA = Math.PI * 0.75;
                            var sweep = Math.PI * 1.5;

                            ctx.beginPath();
                            ctx.arc(cx, cy, r, startA, startA + sweep);
                            ctx.strokeStyle = Qt.alpha(fgCol, 0.16).toString();
                            ctx.lineWidth = lw;
                            ctx.lineCap = "round";
                            ctx.stroke();

                            var frac = Math.max(0.03, Math.min(1.0, ratioVal));
                            ctx.beginPath();
                            ctx.arc(cx, cy, r, startA, startA + sweep * frac);
                            ctx.strokeStyle = accCol.toString();
                            ctx.lineWidth = lw;
                            ctx.lineCap = "round";
                            ctx.stroke();
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 0

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ringItem.liveText
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(10, Math.round(17 * sysRoot.s))
                            font.weight: Font.Bold
                            font.features: ({ "tnum": 1 })
                            color: sysRoot.inkPrimary
                        }
                        Text {
                            visible: sysRoot.showLabels
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: sysRoot.metricLabel(ringItem.modelData)
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(7, Math.round(9.5 * sysRoot.s))
                            font.weight: Font.DemiBold
                            font.letterSpacing: Math.max(0.4, 0.8 * sysRoot.s)
                            color: sysRoot.inkSecondary
                        }
                    }

                    Text {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(4 * sysRoot.s)
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: sysRoot.metricIcon(ringItem.modelData)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(9, Math.round(13 * sysRoot.s))
                        color: sysRoot.metricAccent(ringItem.modelData)
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 2: PILLS — Tonal tiles with circular icon badges & stop-dot tracks
    // =========================================================================
    Item {
        visible: sysRoot.sysStyle === "pills"
        anchors.fill: parent

        GridLayout {
            anchors.fill: parent
            anchors.margins: Math.max(3, Math.round(5 * sysRoot.s))
            columns: sysRoot.isVertical ? 1 : sysRoot.metricIds.length
            columnSpacing: Math.max(6, Math.round(9 * sysRoot.s))
            rowSpacing: Math.max(6, Math.round(8 * sysRoot.s))

            Repeater {
                model: sysRoot.metricIds
                delegate: Rectangle {
                    id: pillCard
                    required property string modelData
                    readonly property real liveRatio: sysRoot.metricRatio(modelData)
                    readonly property string liveText: sysRoot.metricText(modelData)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Math.max(10, Math.round(20 * sysRoot.s))
                    color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.72)
                    border.width: Math.max(1, Math.round(1 * sysRoot.s))
                    border.color: Qt.alpha(Colors.cfg.outlineVariant, 0.22)

                    // Vertical row
                    RowLayout {
                        visible: sysRoot.isVertical
                        anchors.fill: parent
                        anchors.leftMargin: Math.max(8, Math.round(12 * sysRoot.s))
                        anchors.rightMargin: Math.max(8, Math.round(12 * sysRoot.s))
                        spacing: Math.max(8, Math.round(10 * sysRoot.s))

                        Rectangle {
                            Layout.preferredWidth: Math.max(20, Math.round(30 * sysRoot.s))
                            Layout.preferredHeight: Layout.preferredWidth
                            radius: Layout.preferredWidth * 0.5
                            color: sysRoot.widgetPal.surfaceContainer

                            Text {
                                anchors.centerIn: parent
                                text: sysRoot.metricIcon(pillCard.modelData)
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: Math.max(11, Math.round(16 * sysRoot.s))
                                color: sysRoot.widgetPal.onSurfaceContainer
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Math.max(3, Math.round(5 * sysRoot.s))

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    visible: sysRoot.showLabels
                                    text: sysRoot.metricLabel(pillCard.modelData)
                                    font.family: "Google Sans"
                                    font.pixelSize: Math.max(8, Math.round(11 * sysRoot.s))
                                    font.weight: Font.Medium
                                    color: sysRoot.inkSecondary
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: pillCard.liveText
                                    font.family: "Google Sans"
                                    font.pixelSize: Math.max(9, Math.round(13.5 * sysRoot.s))
                                    font.weight: Font.Bold
                                    font.features: ({ "tnum": 1 })
                                    color: sysRoot.inkPrimary
                                }
                            }

                            // Progress track + stop indicator dot
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.max(5, Math.round(7 * sysRoot.s))

                                Rectangle {
                                    anchors.fill: parent
                                    radius: height * 0.5
                                    color: Qt.alpha(sysRoot.inkPrimary, 0.14)
                                }
                                Rectangle {
                                    width: Math.max(height, parent.width * Math.max(0.05, Math.min(1, pillCard.liveRatio)))
                                    height: parent.height
                                    radius: height * 0.5
                                    color: sysRoot.metricAccent(pillCard.modelData)
                                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.rightMargin: Math.max(1, Math.round(1.5 * sysRoot.s))
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(3, Math.round(4 * sysRoot.s))
                                    height: width
                                    radius: width * 0.5
                                    color: Qt.alpha(sysRoot.metricAccent(pillCard.modelData), 0.85)
                                }
                            }
                        }
                    }

                    // Horizontal squircle tile
                    ColumnLayout {
                        visible: !sysRoot.isVertical
                        anchors.fill: parent
                        anchors.margins: Math.max(7, Math.round(11 * sysRoot.s))
                        spacing: Math.max(4, Math.round(6 * sysRoot.s))

                        RowLayout {
                            Layout.fillWidth: true
                            Rectangle {
                                Layout.preferredWidth: Math.max(18, Math.round(26 * sysRoot.s))
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth * 0.5
                                color: sysRoot.widgetPal.surfaceContainer

                                Text {
                                    anchors.centerIn: parent
                                    text: sysRoot.metricIcon(pillCard.modelData)
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: Math.max(10, Math.round(14 * sysRoot.s))
                                    color: sysRoot.widgetPal.onSurfaceContainer
                                }
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                visible: sysRoot.showLabels
                                text: sysRoot.metricLabel(pillCard.modelData)
                                font.family: "Google Sans"
                                font.pixelSize: Math.max(7, Math.round(10.5 * sysRoot.s))
                                font.weight: Font.Medium
                                color: sysRoot.inkSecondary
                            }
                        }

                        Text {
                            text: pillCard.liveText
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(13, Math.round(22 * sysRoot.s))
                            font.weight: Font.Bold
                            font.features: ({ "tnum": 1 })
                            color: sysRoot.inkPrimary
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(5, Math.round(7 * sysRoot.s))

                            Rectangle {
                                anchors.fill: parent
                                radius: height * 0.5
                                color: Qt.alpha(sysRoot.inkPrimary, 0.14)
                            }
                            Rectangle {
                                width: Math.max(height, parent.width * Math.max(0.05, Math.min(1, pillCard.liveRatio)))
                                height: parent.height
                                radius: height * 0.5
                                color: sysRoot.metricAccent(pillCard.modelData)
                                Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                            }
                            Rectangle {
                                anchors.right: parent.right
                                anchors.rightMargin: Math.max(1, Math.round(1.5 * sysRoot.s))
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(3, Math.round(4 * sysRoot.s))
                                height: width
                                radius: width * 0.5
                                color: Qt.alpha(sysRoot.metricAccent(pillCard.modelData), 0.85)
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 3: SPARKLINE — Smooth live area history charts
    // =========================================================================
    Item {
        visible: sysRoot.sysStyle === "sparkline"
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.max(4, Math.round(6 * sysRoot.s))
            spacing: Math.max(4, Math.round(6 * sysRoot.s))

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: sysRoot.isVertical ? 1 : sysRoot.graphMetricIds.length
                columnSpacing: Math.max(6, Math.round(10 * sysRoot.s))
                rowSpacing: Math.max(6, Math.round(8 * sysRoot.s))

                Repeater {
                    model: sysRoot.graphMetricIds
                    delegate: Rectangle {
                        id: spCard
                        required property string modelData
                        readonly property var liveHist: sysRoot.metricHist(modelData)
                        readonly property string liveText: sysRoot.metricText(modelData)
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Math.max(8, Math.round(14 * sysRoot.s))
                        color: Qt.alpha(sysRoot.inkPrimary, 0.07)
                        border.width: Math.max(1, Math.round(1 * sysRoot.s))
                        border.color: Qt.alpha(sysRoot.inkPrimary, 0.12)
                        clip: true

                        Canvas {
                            id: spCanvas
                            anchors.fill: parent
                            anchors.topMargin: Math.round(22 * sysRoot.s)
                            antialiasing: true
                            renderTarget: Canvas.Image
                            property var hist: spCard.liveHist
                            property color accCol: sysRoot.metricAccent(spCard.modelData)
                            onHistChanged: requestPaint()
                            onAccColChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            onPaint: {
                                var ctx = getContext("2d");
                                if (!ctx || width <= 4 || height <= 4) return;
                                ctx.reset();
                                ctx.clearRect(0, 0, width, height);
                                var pts = hist || [];
                                if (pts.length < 2) return;
                                var n = pts.length;
                                var padY = Math.max(3, 4 * sysRoot.s);
                                var usableH = Math.max(4, height - padY * 2);

                                ctx.beginPath();
                                ctx.moveTo(0, height);
                                for (var i = 0; i < n; i++) {
                                    var px = (i / (n - 1)) * width;
                                    var v = Math.max(0, Math.min(100, Number(pts[i] || 0))) / 100.0;
                                    var py = padY + usableH * (1.0 - v);
                                    if (i === 0) ctx.lineTo(px, py);
                                    else {
                                        var prevX = ((i - 1) / (n - 1)) * width;
                                        var prevV = Math.max(0, Math.min(100, Number(pts[i - 1] || 0))) / 100.0;
                                        var prevY = padY + usableH * (1.0 - prevV);
                                        var mx = (prevX + px) * 0.5;
                                        ctx.quadraticCurveTo(prevX, prevY, mx, (prevY + py) * 0.5);
                                        if (i === n - 1) ctx.lineTo(px, py);
                                    }
                                }
                                ctx.lineTo(width, height);
                                ctx.closePath();

                                var grad = ctx.createLinearGradient(0, 0, 0, height);
                                grad.addColorStop(0.0, Qt.alpha(accCol, 0.42).toString());
                                grad.addColorStop(1.0, Qt.alpha(accCol, 0.02).toString());
                                ctx.fillStyle = grad;
                                ctx.fill();

                                ctx.beginPath();
                                for (var j = 0; j < n; j++) {
                                    var sx = (j / (n - 1)) * width;
                                    var sv = Math.max(0, Math.min(100, Number(pts[j] || 0))) / 100.0;
                                    var sy = padY + usableH * (1.0 - sv);
                                    if (j === 0) ctx.moveTo(sx, sy);
                                    else ctx.lineTo(sx, sy);
                                }
                                ctx.strokeStyle = accCol.toString();
                                ctx.lineWidth = Math.max(1.5, 2.2 * sysRoot.s);
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.stroke();
                            }
                        }

                        RowLayout {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: Math.max(5, Math.round(8 * sysRoot.s))

                            Text {
                                visible: sysRoot.showLabels
                                text: sysRoot.metricLabel(spCard.modelData)
                                font.family: "Google Sans"
                                font.pixelSize: Math.max(8, Math.round(10.5 * sysRoot.s))
                                font.weight: Font.DemiBold
                                color: sysRoot.inkSecondary
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: spCard.liveText
                                font.family: "Google Sans"
                                font.pixelSize: Math.max(9, Math.round(13 * sysRoot.s))
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                                color: sysRoot.inkPrimary
                            }
                        }
                    }
                }
            }

            Row {
                visible: sysRoot.resolvedConfig.showTemp && sysRoot.isVertical
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.max(4, Math.round(6 * sysRoot.s))
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "device_thermostat"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: Math.max(10, Math.round(14 * sysRoot.s))
                    color: sysRoot.inkAccent
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: sysRoot.tempVal + "°C"
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(9, Math.round(12 * sysRoot.s))
                    font.weight: Font.Bold
                    font.features: ({ "tnum": 1 })
                    color: sysRoot.inkPrimary
                }
            }
        }
    }

    // =========================================================================
    // STYLE 4: DOT MATRIX — Retro LED dot-column telemetry meters
    // =========================================================================
    Item {
        visible: sysRoot.sysStyle === "dotmatrix"
        anchors.fill: parent

        GridLayout {
            anchors.fill: parent
            anchors.margins: Math.max(4, Math.round(8 * sysRoot.s))
            columns: sysRoot.isVertical ? 1 : sysRoot.metricIds.length
            columnSpacing: Math.max(8, Math.round(12 * sysRoot.s))
            rowSpacing: Math.max(6, Math.round(8 * sysRoot.s))

            Repeater {
                model: sysRoot.metricIds
                delegate: Item {
                    id: dmItem
                    required property string modelData
                    readonly property real liveRatio: sysRoot.metricRatio(modelData)
                    readonly property string liveText: sysRoot.metricText(modelData)
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        visible: !sysRoot.isVertical
                        anchors.fill: parent
                        spacing: Math.max(3, Math.round(5 * sysRoot.s))

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: dmItem.liveText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.max(9, Math.round(13 * sysRoot.s))
                            font.weight: Font.Bold
                            color: sysRoot.inkPrimary
                        }

                        Canvas {
                            id: dmColCanvas
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            antialiasing: true
                            renderTarget: Canvas.Image
                            property real ratioVal: dmItem.liveRatio
                            property color accCol: sysRoot.metricAccent(dmItem.modelData)
                            property color fgCol: sysRoot.inkPrimary
                            onRatioValChanged: requestPaint()
                            onAccColChanged: requestPaint()
                            onFgColChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            onPaint: {
                                var ctx = getContext("2d");
                                if (!ctx || width <= 4 || height <= 4) return;
                                ctx.reset();
                                var cols = 4, rows = 7;
                                var stepX = width / cols, stepY = height / rows;
                                var r = Math.max(1.5, Math.min(stepX, stepY) * 0.34);
                                var litRows = Math.max(1, Math.round(ratioVal * rows));
                                for (var rw = 0; rw < rows; rw++) {
                                    var isLit = (rows - 1 - rw) < litRows;
                                    ctx.fillStyle = (isLit ? accCol : Qt.alpha(fgCol, 0.14)).toString();
                                    for (var cl = 0; cl < cols; cl++) {
                                        ctx.beginPath();
                                        ctx.arc((cl + 0.5) * stepX, (rw + 0.5) * stepY, r, 0, Math.PI * 2);
                                        ctx.fill();
                                    }
                                }
                            }
                        }

                        Text {
                            visible: sysRoot.showLabels
                            Layout.alignment: Qt.AlignHCenter
                            text: sysRoot.metricLabel(dmItem.modelData)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.max(7, Math.round(10 * sysRoot.s))
                            font.weight: Font.Medium
                            color: sysRoot.inkSecondary
                        }
                    }

                    RowLayout {
                        visible: sysRoot.isVertical
                        anchors.fill: parent
                        spacing: Math.max(6, Math.round(8 * sysRoot.s))

                        Text {
                            visible: sysRoot.showLabels
                            Layout.preferredWidth: Math.max(26, Math.round(36 * sysRoot.s))
                            text: sysRoot.metricLabel(dmItem.modelData)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.max(8, Math.round(10.5 * sysRoot.s))
                            font.weight: Font.Bold
                            color: sysRoot.inkSecondary
                        }

                        Canvas {
                            id: dmRowCanvas
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(12, Math.round(18 * sysRoot.s))
                            antialiasing: true
                            renderTarget: Canvas.Image
                            property real ratioVal: dmItem.liveRatio
                            property color accCol: sysRoot.metricAccent(dmItem.modelData)
                            property color fgCol: sysRoot.inkPrimary
                            onRatioValChanged: requestPaint()
                            onAccColChanged: requestPaint()
                            onFgColChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            onPaint: {
                                var ctx = getContext("2d");
                                if (!ctx || width <= 4 || height <= 4) return;
                                ctx.reset();
                                var cols = 12, rows = 2;
                                var stepX = width / cols, stepY = height / rows;
                                var r = Math.max(1.5, Math.min(stepX, stepY) * 0.34);
                                var litCols = Math.max(1, Math.round(ratioVal * cols));
                                for (var cl = 0; cl < cols; cl++) {
                                    var isLit = cl < litCols;
                                    ctx.fillStyle = (isLit ? accCol : Qt.alpha(fgCol, 0.14)).toString();
                                    for (var rw = 0; rw < rows; rw++) {
                                        ctx.beginPath();
                                        ctx.arc((cl + 0.5) * stepX, (rw + 0.5) * stepY, r, 0, Math.PI * 2);
                                        ctx.fill();
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.preferredWidth: Math.max(26, Math.round(36 * sysRoot.s))
                            horizontalAlignment: Text.AlignRight
                            text: dmItem.liveText
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.max(9, Math.round(12 * sysRoot.s))
                            font.weight: Font.Bold
                            color: sysRoot.inkPrimary
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 5: MINIMAL — Clean borderless floating typographic readout
    // =========================================================================
    Item {
        visible: sysRoot.sysStyle === "minimal"
        anchors.fill: parent

        Grid {
            anchors.centerIn: parent
            columns: sysRoot.isVertical ? 1 : sysRoot.metricIds.length
            columnSpacing: Math.max(10, Math.round(18 * sysRoot.s))
            rowSpacing: Math.max(4, Math.round(8 * sysRoot.s))

            Repeater {
                model: sysRoot.metricIds
                delegate: Row {
                    required property string modelData
                    spacing: Math.max(4, Math.round(6 * sysRoot.s))

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: sysRoot.metricIcon(modelData)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(11, Math.round(16 * sysRoot.s))
                        color: sysRoot.metricAccent(modelData)
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        Text {
                            text: sysRoot.metricText(modelData)
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(12, Math.round(20 * sysRoot.s))
                            font.weight: Font.Bold
                            font.features: ({ "tnum": 1 })
                            color: sysRoot.inkPrimary
                        }
                        Text {
                            visible: sysRoot.showLabels
                            text: sysRoot.metricLabel(modelData)
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(7, Math.round(9.5 * sysRoot.s))
                            font.weight: Font.Medium
                            color: sysRoot.inkSecondary
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 6: MATERIAL — Unified M3 Expressive gauges with exact clipped level,
    // luminance-aware contrast, uniform chips & subtle hover/click spring
    // =========================================================================
    Item {
        id: matSysView
        visible: sysRoot.sysStyle === "material"
        anchors.fill: parent
        anchors.margins: sysRoot.resolvedConfig.showBackground ? Math.max(4, Math.round(6 * sysRoot.s)) : 0

        readonly property bool interactive: !sysRoot.previewMode && !DesktopWidgetService.diyModeActive
        readonly property bool hasCardBg: sysRoot.resolvedConfig.showBackground
        property string expandedId: ""

        // Slow, calm ambient wave phase (runs only when hovered or in active use)
        property real ambientPhase: 0.7
        NumberAnimation on ambientPhase {
            from: 0
            to: Math.PI * 2
            duration: 4200
            loops: Animation.Infinite
            running: matSysView.visible && !sysRoot.previewMode && matSysView.interactive
        }

        function isCritical(id) {
            if (id === "temp") return sysRoot.tempVal >= 80;
            return (sysRoot.metricRatio(id) * 100.0) >= 85;
        }

        // Standardized linear 0..1 fill ratio (TEMP maps 0..100°C directly so 45° reads as 45%)
        function expressiveRatio(id) {
            if (id === "temp") return Math.max(0.0, Math.min(1.0, sysRoot.tempVal / 100.0));
            return Math.max(0.0, Math.min(1.0, sysRoot.metricRatio(id)));
        }

        function metricDetailText(id) {
            if (id === "temp") {
                if (sysRoot.tempVal >= 80) return "HOT";
                if (sysRoot.tempVal >= 65) return "WARM";
                return "COOL";
            }
            var h = sysRoot.metricHist(id) || [];
            var peak = Math.round(expressiveRatio(id) * 100);
            for (var i = 0; i < h.length; i++) {
                var v = Math.round(Number(h[i] || 0));
                if (v > peak) peak = v;
            }
            return "PK " + Math.min(100, peak) + "%";
        }

        // Perceived luminance helper composited over a dark desktop base (#161922)
        // so translucent light containers never falsely report luminance = 1.0
        function _lum(c) {
            var a = Math.max(0, Math.min(1, c.a));
            var r = c.r * a + 0.086 * (1 - a);
            var g = c.g * a + 0.098 * (1 - a);
            var b = c.b * a + 0.133 * (1 - a);
            return 0.2126 * r + 0.7152 * g + 0.0722 * b;
        }

        function gaugeBgCol(id) {
            var crit = isCritical(id);
            if (sysRoot.colorTone === "light")
                return Qt.alpha(sysRoot.inkPrimary, crit ? 0.26 : 0.16);
            if (sysRoot.colorTone === "dark")
                return Qt.alpha(sysRoot.inkPrimary, 0.86);
            if (crit)
                return Qt.tint(Colors.m3SurfaceContainerHigh, Qt.alpha("#f38ba8", 0.26));
            return Qt.alpha(Colors.m3SurfaceContainerHigh, 0.90);
        }

        function gaugeFillCol(id) {
            var crit = isCritical(id);
            if (crit) return "#f38ba8";
            if (sysRoot.colorTone === "light")
                return Qt.alpha(sysRoot.inkPrimary, 0.78);
            if (sysRoot.colorTone === "dark")
                return sysRoot.inkAccent;
            var pri = Colors.cfg ? Colors.cfg.primary : "#89b4fa";
            var sec = (Colors.cfg && Colors.cfg.secondary) ? Colors.cfg.secondary : pri;
            var ter = (Colors.cfg && Colors.cfg.tertiary) ? Colors.cfg.tertiary : sec;
            if (id === "ram") return sec;
            if (id === "gpu") return ter;
            return pri;
        }

        function gaugeRimCol(id) {
            if (isCritical(id)) return Qt.alpha("#f38ba8", 0.72);
            if (sysRoot.colorTone === "light")
                return Qt.alpha(sysRoot.inkPrimary, 0.40);
            if (sysRoot.colorTone === "dark")
                return Qt.alpha(sysRoot.widgetPal.onAccent, 0.28);
            return Qt.alpha(gaugeFillCol(id), matSysView.hasCardBg ? 0.34 : 0.50);
        }

        // Uniform surface/text role for bottom label chips; accent reserved for active/alert only
        function chipBgCol(id, active) {
            if (isCritical(id)) return "#f38ba8";
            if (active) return sysRoot.inkAccent;
            if (sysRoot.colorTone === "dark")
                return Qt.alpha(sysRoot.inkPrimary, 0.86);
            return Colors.m3SurfaceContainerHigh;
        }

        function chipFgCol(id, active) {
            var bg = chipBgCol(id, active);
            return _lum(bg) > 0.52 ? "#11131a" : "#f5f7ff";
        }

        Grid {
            anchors.centerIn: parent
            columns: sysRoot.isVertical ? 1 : sysRoot.metricIds.length
            columnSpacing: Math.max(8, Math.round(12 * sysRoot.s))
            rowSpacing: Math.max(8, Math.round(10 * sysRoot.s))

            Repeater {
                model: sysRoot.metricIds
                delegate: Item {
                    id: matShapeTile
                    required property string modelData
                    readonly property real exactRatio: matSysView.expressiveRatio(modelData)
                    readonly property string liveText: sysRoot.metricText(modelData)
                    readonly property bool isCrit: matSysView.isCritical(modelData)
                    readonly property bool isExpanded: matSysView.expandedId === modelData
                    readonly property bool isActive: matTileMa.containsMouse || isExpanded
                    readonly property color bgC: matSysView.gaugeBgCol(modelData)
                    readonly property color fillC: matSysView.gaugeFillCol(modelData)
                    readonly property color rimC: matSysView.gaugeRimCol(modelData)

                    // Effective level behind the center readout (blends toward fillC when >= 46%)
                    readonly property real effFill: exactRatio <= 0.005 ? 0.0 : Math.max(0.06, exactRatio)
                    readonly property color textBackdropCol: effFill >= 0.46 ? fillC : bgC
                    readonly property color autoInkCol: matSysView._lum(textBackdropCol) > 0.50 ? "#11131a" : "#f5f7ff"
                    readonly property bool nearWaterline: effFill >= 0.34 && effFill <= 0.64

                    width: Math.max(54, Math.round(92 * sysRoot.s))
                    height: Math.max(66, Math.round((sysRoot.showLabels ? 116 : 92) * sysRoot.s))

                    scale: matTileMa.pressed ? 0.95 : (matTileMa.containsMouse ? 1.04 : 1.0)
                    Behavior on scale {
                        NumberAnimation {
                            duration: 210
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.35
                        }
                    }

                    // M3 Expressive Gauge Canvas (unified Soft Squircle for % load, Pill-Arch for TEMP)
                    Canvas {
                        id: matShapeCanvas
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(52, Math.round(88 * sysRoot.s))
                        height: width
                        antialiasing: true
                        renderTarget: Canvas.Image

                        property string shapeKind: matShapeTile.modelData
                        property real ratioVal: matShapeTile.exactRatio
                        Behavior on ratioVal { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        property real morph: (matShapeTile.isActive || matShapeTile.isCrit) ? 1.0 : 0.0
                        Behavior on morph { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        property real ph: matSysView.ambientPhase
                        property bool hovered: matTileMa.containsMouse
                        property bool hasCardBg: matSysView.hasCardBg
                        property color bgCol: matShapeTile.bgC
                        property color fillCol: matShapeTile.fillC
                        property color rimCol: matShapeTile.rimC

                        onRatioValChanged: requestPaint()
                        onMorphChanged: requestPaint()
                        onPhChanged: requestPaint()
                        onHoveredChanged: requestPaint()
                        onHasCardBgChanged: requestPaint()
                        onBgColChanged: requestPaint()
                        onFillColChanged: requestPaint()
                        onRimColChanged: requestPaint()
                        onShapeKindChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        function _traceSilhouette(ctx, x0, y0, w, h, kind, morphAmt) {
                            ctx.beginPath();
                            if (kind === "temp") {
                                // Intentional distinct silhouette for Temperature: M3 Organic Arch / Dome
                                var rTop = w * 0.5;
                                var rBot = Math.min(w * 0.36, w * (0.24 + 0.08 * morphAmt));
                                var cx = x0 + rTop;
                                var topCy = y0 + rTop;
                                var botY = y0 + h;
                                ctx.arc(cx, topCy, rTop, Math.PI, 0, false);
                                ctx.lineTo(x0 + w, botY - rBot);
                                ctx.quadraticCurveTo(x0 + w, botY, x0 + w - rBot, botY);
                                ctx.lineTo(x0 + rBot, botY);
                                ctx.quadraticCurveTo(x0, botY, x0, botY - rBot);
                                ctx.closePath();
                                return;
                            }

                            // Unified M3 Expressive Soft Squircle for continuous % metrics (CPU, RAM, GPU)
                            // Morphs smoothly to a rounder cushion on hover or critical threshold
                            var rr = Math.min(w, h) * (0.30 + 0.11 * morphAmt);
                            var x1 = x0 + w;
                            var y1 = y0 + h;
                            ctx.moveTo(x0 + rr, y0);
                            ctx.lineTo(x1 - rr, y0);
                            ctx.quadraticCurveTo(x1, y0, x1, y0 + rr);
                            ctx.lineTo(x1, y1 - rr);
                            ctx.quadraticCurveTo(x1, y1, x1 - rr, y1);
                            ctx.lineTo(x0 + rr, y1);
                            ctx.quadraticCurveTo(x0, y1, x0, y1 - rr);
                            ctx.lineTo(x0, y0 + rr);
                            ctx.quadraticCurveTo(x0, y0, x0 + rr, y0);
                            ctx.closePath();
                        }

                        onPaint: {
                            var ctx = getContext("2d");
                            if (!ctx || width <= 8 || height <= 8) return;
                            ctx.reset();
                            ctx.clearRect(0, 0, width, height);

                            // Single standardized interior bounding box for ALL gauges
                            var pad = Math.max(3, Math.round(4 * sysRoot.s));
                            var x0 = pad;
                            var y0 = pad;
                            var iw = width - pad * 2;
                            var ih = height - pad * 2;

                            // 0. Subtle elevation drop shadow when borderless (no card background)
                            if (!hasCardBg) {
                                ctx.save();
                                _traceSilhouette(ctx, x0, y0 + Math.max(1.5, 2.2 * sysRoot.s), iw, ih, shapeKind, morph);
                                ctx.fillStyle = "rgba(0, 0, 0, 0.28)";
                                ctx.fill();
                                ctx.restore();
                            }

                            // 1. Tonal container silhouette
                            _traceSilhouette(ctx, x0, y0, iw, ih, shapeKind, morph);
                            ctx.fillStyle = bgCol.toString();
                            ctx.fill();

                            // 2. Clipped exact-height liquid fill (strictly inside [y0, y0 + ih])
                            ctx.save();
                            _traceSilhouette(ctx, x0, y0, iw, ih, shapeKind, morph);
                            ctx.clip();

                            var clamped = Math.max(0.0, Math.min(1.0, ratioVal));
                            if (clamped > 0.005) {
                                // Guaranteed subtle min-fill (0.07) so very low values like 4% remain clearly visible
                                var eff = Math.max(0.07, clamped);
                                var fillY = (y0 + ih) - ih * eff;
                                // Low-amplitude calm wave in rest, slightly livelier on hover
                                var baseAmp = hovered ? Math.max(2.0, 3.0 * sysRoot.s) : Math.max(1.2, 1.8 * sysRoot.s);
                                // Taper wave near 0% and 100% so extremes stay crisp & never overflow/vanish
                                var edgeFade = Math.min(1.0, Math.min(eff, 1.0 - eff) / 0.14);
                                var amp = baseAmp * Math.max(0.0, edgeFade);

                                ctx.beginPath();
                                ctx.moveTo(x0, y0 + ih + 1);
                                for (var px = x0; px <= x0 + iw; px += 2) {
                                    var t = (px - x0) / Math.max(1, iw);
                                    var wy = fillY + Math.sin(t * Math.PI * 2.0 + ph) * amp;
                                    ctx.lineTo(px, wy);
                                }
                                ctx.lineTo(x0 + iw, y0 + ih + 1);
                                ctx.closePath();
                                ctx.fillStyle = fillCol.toString();
                                ctx.fill();

                                // Subtle crisp waterline highlight for unambiguous level reading
                                if (eff < 0.985) {
                                    ctx.beginPath();
                                    for (var wx = x0; wx <= x0 + iw; wx += 2) {
                                        var wt = (wx - x0) / Math.max(1, iw);
                                        var wy2 = fillY + Math.sin(wt * Math.PI * 2.0 + ph) * amp;
                                        if (wx === x0) ctx.moveTo(wx, wy2);
                                        else ctx.lineTo(wx, wy2);
                                    }
                                    ctx.strokeStyle = "rgba(255, 255, 255, 0.28)";
                                    ctx.lineWidth = Math.max(1.0, 1.2 * sysRoot.s);
                                    ctx.stroke();
                                }
                            }

                            // Subtle top M3 specular sheen
                            var sheen = ctx.createLinearGradient(0, y0, 0, y0 + ih * 0.42);
                            sheen.addColorStop(0.0, "rgba(255, 255, 255, 0.12)");
                            sheen.addColorStop(1.0, "rgba(255, 255, 255, 0.0)");
                            ctx.fillStyle = sheen;
                            ctx.fillRect(x0, y0, iw, ih * 0.42);

                            ctx.restore();

                            // 3. Crisp minimal outer rim so gauges never vanish over busy wallpapers
                            _traceSilhouette(ctx, x0, y0, iw, ih, shapeKind, morph);
                            ctx.strokeStyle = rimCol.toString();
                            ctx.lineWidth = Math.max(1.2, (hasCardBg ? 1.2 : 1.5) * sysRoot.s);
                            ctx.stroke();
                        }
                    }

                    // Soft scrim pill behind text ONLY when the waterline crosses the center (34%..64%)
                    Rectangle {
                        visible: matShapeTile.nearWaterline
                        anchors.centerIn: matShapeCanvas
                        width: matValueText.implicitWidth + Math.max(10, Math.round(14 * sysRoot.s))
                        height: matValueText.implicitHeight + Math.max(2, Math.round(4 * sysRoot.s))
                        radius: height * 0.5
                        color: matSysView._lum(matShapeTile.autoInkCol) < 0.5
                            ? Qt.rgba(1, 1, 1, 0.20)
                            : Qt.rgba(0, 0, 0, 0.24)
                    }

                    // Sculptural Tabular Value with dynamic luminance-based on-token color
                    Text {
                        id: matValueText
                        anchors.centerIn: matShapeCanvas
                        text: matShapeTile.liveText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(12, Math.round(21 * sysRoot.s))
                        font.weight: Font.Black
                        font.letterSpacing: -0.5 * sysRoot.s
                        font.features: ({ "tnum": 1 })
                        color: matShapeTile.autoInkCol
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }

                    // Uniform Bottom Label Chip (clean vertical gap, single surface role, highlight on active/alert only)
                    Rectangle {
                        visible: sysRoot.showLabels
                        anchors.top: matShapeCanvas.bottom
                        anchors.topMargin: Math.max(4, Math.round(6 * sysRoot.s))
                        anchors.horizontalCenter: matShapeCanvas.horizontalCenter
                        width: Math.max(Math.round(58 * sysRoot.s), matPillRow.implicitWidth + Math.max(10, Math.round(14 * sysRoot.s)))
                        height: Math.max(16, Math.round(21 * sysRoot.s))
                        radius: height * 0.5
                        color: matSysView.chipBgCol(matShapeTile.modelData, matShapeTile.isActive)
                        border.width: Math.max(1, Math.round(1 * sysRoot.s))
                        border.color: matShapeTile.isCrit || matShapeTile.isActive
                            ? "transparent"
                            : Qt.alpha(Colors.cfg ? Colors.cfg.outlineVariant : "#ffffff", matSysView.hasCardBg ? 0.16 : 0.28)
                        Behavior on color { ColorAnimation { duration: 180 } }

                        Row {
                            id: matPillRow
                            anchors.centerIn: parent
                            spacing: Math.max(2, Math.round(3.5 * sysRoot.s))

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !matShapeTile.isExpanded
                                text: sysRoot.metricIcon(matShapeTile.modelData)
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: Math.max(8, Math.round(11 * sysRoot.s))
                                color: matSysView.chipFgCol(matShapeTile.modelData, matShapeTile.isActive)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: matShapeTile.isExpanded
                                    ? matSysView.metricDetailText(matShapeTile.modelData)
                                    : sysRoot.metricLabel(matShapeTile.modelData)
                                font.family: "Google Sans"
                                font.pixelSize: Math.max(7, Math.round(9.5 * sysRoot.s))
                                font.weight: Font.Bold
                                font.letterSpacing: Math.max(0.2, 0.4 * sysRoot.s)
                                font.features: ({ "tnum": 1 })
                                color: matSysView.chipFgCol(matShapeTile.modelData, matShapeTile.isActive)
                            }
                        }
                    }

                    // M3 Hover/Click interaction area (click toggles peak/status detail)
                    MouseArea {
                        id: matTileMa
                        anchors.fill: parent
                        hoverEnabled: matSysView.interactive
                        enabled: matSysView.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            matSysView.expandedId = (matSysView.expandedId === matShapeTile.modelData)
                                ? ""
                                : matShapeTile.modelData;
                        }
                    }
                }
            }
        }
    }
}
