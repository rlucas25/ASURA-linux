import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services
import "BatteryWidgetConfig.js" as BatteryConfig

Item {
    id: batRoot

    property string widgetMode: "default"
    property var widgetOptions: ({})
    property real widgetScale: 1.0
    property bool previewMode: false

    readonly property var resolvedConfig: BatteryConfig.normalizeBatteryOptions(widgetOptions)
    readonly property string batStyle: resolvedConfig.style
    readonly property bool isVertical: resolvedConfig.orientation === "vertical"
    readonly property bool showBluetooth: resolvedConfig.showBluetooth
    readonly property bool showDetails: resolvedConfig.showDetails
    readonly property real s: isNaN(widgetScale) ? 1.0 : Math.max(0.15, widgetScale)
    readonly property bool interactive: !previewMode && !DesktopWidgetService.diyModeActive

    // Universal 3-tone mini-palette
    readonly property string colorTone: (widgetOptions && widgetOptions.colorTone) ? String(widgetOptions.colorTone) : "primary"
    readonly property var widgetPal: DesktopWidgetService.resolveWidgetPalette(colorTone)
    readonly property color inkPrimary: widgetPal.inkPrimary
    readonly property color inkSecondary: widgetPal.inkSecondary
    readonly property color inkAccent: widgetPal.inkAccent

    // Rich semantic & multi-accent roles derived from active theme
    readonly property color hostSemanticAccent: {
        if (hasHostBattery && !isCharging && hostPercent <= 20) return widgetPal.accentError;
        if (isCharging) return widgetPal.accentSuccess;
        if (hasHostBattery && hostPercent <= 45) return widgetPal.accentWarm;
        return widgetPal.inkAccent;
    }
    readonly property color profileAccent: {
        if (profileId === "performance") return widgetPal.accentWarm;
        if (profileId === "power-saver") return widgetPal.accentSuccess;
        return widgetPal.accent2;
    }
    function deviceAccent(idx) {
        if (idx === 0) return hostSemanticAccent;
        if (idx === 1) return widgetPal.accent2;
        if (idx === 2) return widgetPal.accent3;
        return widgetPal.accentWarm;
    }

    // Host battery & power profile state
    readonly property bool hasHostBattery: previewMode ? true : PowerProfileService.hasBattery
    readonly property int hostPercent: previewMode ? 82 : PowerProfileService.batteryPercent
    readonly property bool isCharging: previewMode ? true : PowerProfileService.isCharging
    readonly property string timeStr: previewMode ? qsTr("28m until full") : PowerProfileService.formattedTimeEstimate
    readonly property string profileId: previewMode ? "balanced" : PowerProfileService.currentProfile
    readonly property string profileLabel: profileId === "performance" ? qsTr("Performance")
        : (profileId === "power-saver" ? qsTr("Power Saver") : qsTr("Balanced"))
    readonly property string profileIcon: profileId === "performance" ? "speed"
        : (profileId === "power-saver" ? "eco" : "balance")

    // Connected Bluetooth devices reporting battery (0..1 -> 0..100%)
    readonly property var btBatteryDevices: {
        if (!showBluetooth) return [];
        if (previewMode) {
            return [
                { "name": "Buds Pro", "pct": 90, "icon": "headphones" },
                { "name": "MX Master", "pct": 65, "icon": "mouse" }
            ];
        }
        var out = [];
        var devs = BluetoothService.connectedDevices || [];
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (!d) continue;
            var pct = BluetoothService.getDeviceBatteryPercent(d);
            if (pct < 0) continue;
            var nm = BluetoothService.getDeviceDisplayName(d);
            var ic = "bluetooth_connected";
            var low = (nm + " " + String(d.icon || "")).toLowerCase();
            if (low.indexOf("head") !== -1 || low.indexOf("bud") !== -1 || low.indexOf("pod") !== -1 || low.indexOf("audio") !== -1)
                ic = "headphones";
            else if (low.indexOf("mouse") !== -1)
                ic = "mouse";
            else if (low.indexOf("key") !== -1)
                ic = "keyboard";
            else if (low.indexOf("game") !== -1 || low.indexOf("pad") !== -1 || low.indexOf("controller") !== -1)
                ic = "sports_esports";
            out.push({ "name": nm, "pct": pct, "icon": ic });
            if (out.length >= 3) break;
        }
        return out;
    }

    // Unified device list for "devices" style (Host + Bluetooth)
    readonly property var allPowerDevices: {
        var list = [];
        if (hasHostBattery) {
            list.push({
                "name": qsTr("System"),
                "pct": hostPercent,
                "icon": isCharging ? "bolt" : "laptop_mac",
                "charging": isCharging
            });
        }
        for (var i = 0; i < btBatteryDevices.length; i++) {
            list.push({
                "name": btBatteryDevices[i].name,
                "pct": btBatteryDevices[i].pct,
                "icon": btBatteryDevices[i].icon,
                "charging": false
            });
        }
        if (list.length === 0) {
            list.push({ "name": qsTr("AC Power"), "pct": 100, "icon": "power", "charging": true });
        }
        return list;
    }

    // Continuous smooth wave phase when charging (used by Liquid & Material styles)
    property real wavePhase: 0.6
    NumberAnimation on wavePhase {
        from: 0
        to: Math.PI * 2
        duration: 2400
        loops: Animation.Infinite
        running: !batRoot.previewMode && batRoot.visible && batRoot.isCharging && (batRoot.batStyle === "liquid" || batRoot.batStyle === "material")
    }

    // Reusable clickable Power Profile pill
    component ProfileChip: Rectangle {
        id: profChip
        implicitWidth: profRow.implicitWidth + Math.max(8, Math.round(14 * batRoot.s))
        implicitHeight: Math.max(16, Math.round(22 * batRoot.s))
        width: implicitWidth
        height: implicitHeight
        radius: height * 0.5
        color: profMa.containsMouse ? Qt.alpha(batRoot.inkAccent, 0.26) : batRoot.widgetPal.surfaceContainer

        Row {
            id: profRow
            anchors.centerIn: parent
            spacing: Math.max(3, Math.round(4 * batRoot.s))
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: batRoot.profileIcon
                font.family: "Material Symbols Rounded"
                font.pixelSize: Math.max(9, Math.round(12 * batRoot.s))
                color: batRoot.profileAccent
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: batRoot.profileLabel
                font.family: "Google Sans"
                font.pixelSize: Math.max(7, Math.round(10 * batRoot.s))
                font.weight: Font.DemiBold
                color: batRoot.widgetPal.onSurfaceContainer
            }
        }

        MouseArea {
            id: profMa
            anchors.fill: parent
            hoverEnabled: batRoot.interactive
            enabled: batRoot.interactive
            cursorShape: Qt.PointingHandCursor
            onClicked: PowerProfileService.cycleProfile()
        }
    }

    // Compact row of Bluetooth device battery pills
    component BtMiniStrip: Flow {
        visible: batRoot.btBatteryDevices.length > 0
        spacing: Math.max(4, Math.round(6 * batRoot.s))

        Repeater {
            model: batRoot.btBatteryDevices
            delegate: Rectangle {
                required property var modelData
                required property int index
                implicitWidth: btPillRow.implicitWidth + Math.max(8, Math.round(12 * batRoot.s))
                implicitHeight: Math.max(16, Math.round(22 * batRoot.s))
                width: implicitWidth
                height: implicitHeight
                radius: height * 0.5
                color: Qt.alpha(batRoot.inkPrimary, 0.10)
                border.width: Math.max(1, Math.round(1 * batRoot.s))
                border.color: Qt.alpha(batRoot.inkPrimary, 0.14)

                Row {
                    id: btPillRow
                    anchors.centerIn: parent
                    spacing: Math.max(3, Math.round(4 * batRoot.s))

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.icon
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(9, Math.round(12 * batRoot.s))
                        color: batRoot.deviceAccent(index + 1)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.name
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(7, Math.round(10 * batRoot.s))
                        font.weight: Font.Medium
                        color: batRoot.inkSecondary
                        maximumLineCount: 1
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.pct + "%"
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(7, Math.round(10 * batRoot.s))
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                        color: batRoot.inkPrimary
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 1: LIQUID — Animated dual-wave liquid battery capsule
    // =========================================================================
    Item {
        visible: batRoot.batStyle === "liquid"
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.max(4, Math.round(6 * batRoot.s))
            spacing: Math.max(5, Math.round(8 * batRoot.s))

            // Liquid Battery Capsule
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: Math.max(44, Math.round(68 * batRoot.s))

                Canvas {
                    id: liquidCanvas
                    anchors.fill: parent
                    antialiasing: true
                    renderTarget: Canvas.Image
                    property real pct: batRoot.hostPercent
                    property real ph: batRoot.wavePhase
                    property bool chg: batRoot.isCharging
                    property bool vert: batRoot.isVertical
                    property color acc: batRoot.hostSemanticAccent
                    property color fg: batRoot.inkPrimary
                    onPctChanged: requestPaint()
                    onPhChanged: requestPaint()
                    onChgChanged: requestPaint()
                    onVertChanged: requestPaint()
                    onAccChanged: requestPaint()
                    onFgChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    function _roundRectPath(ctx, x, y, w, h, r) {
                        var rr = Math.min(r, Math.min(w, h) * 0.5);
                        ctx.beginPath();
                        ctx.moveTo(x + rr, y);
                        ctx.lineTo(x + w - rr, y);
                        ctx.quadraticCurveTo(x + w, y, x + w, y + rr);
                        ctx.lineTo(x + w, y + h - rr);
                        ctx.quadraticCurveTo(x + w, y + h, x + w - rr, y + h);
                        ctx.lineTo(x + rr, y + h);
                        ctx.quadraticCurveTo(x, y + h, x, y + h - rr);
                        ctx.lineTo(x, y + rr);
                        ctx.quadraticCurveTo(x, y, x + rr, y);
                        ctx.closePath();
                    }

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 8 || height <= 8) return;
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        var r = Math.max(10, Math.round(18 * batRoot.s));
                        var bw = Math.max(1.5, 2 * batRoot.s);

                        // Outer translucent shell
                        _roundRectPath(ctx, bw * 0.5, bw * 0.5, width - bw, height - bw, r);
                        ctx.fillStyle = Qt.alpha(fg, 0.09).toString();
                        ctx.fill();

                        // Clip inside capsule for liquid waves
                        ctx.save();
                        _roundRectPath(ctx, bw, bw, width - bw * 2, height - bw * 2, Math.max(4, r - bw));
                        ctx.clip();

                        var frac = Math.max(0.06, Math.min(1.0, pct / 100.0));
                        var amp = chg ? Math.max(3, 5.5 * batRoot.s) : Math.max(1.5, 2.5 * batRoot.s);

                        if (!vert) {
                            // Horizontal liquid fill (left -> right with vertical wave crest)
                            var fillX = width * frac;
                            // Back wave
                            ctx.beginPath();
                            ctx.moveTo(0, 0);
                            for (var y1 = 0; y1 <= height; y1 += 3) {
                                var wx1 = fillX + Math.sin((y1 / Math.max(12, height)) * Math.PI * 2.4 - ph * 1.1) * amp;
                                ctx.lineTo(wx1, y1);
                            }
                            ctx.lineTo(0, height);
                            ctx.closePath();
                            ctx.fillStyle = Qt.alpha(acc, 0.42).toString();
                            ctx.fill();

                            // Front wave
                            ctx.beginPath();
                            ctx.moveTo(0, 0);
                            for (var y2 = 0; y2 <= height; y2 += 3) {
                                var wx2 = fillX + Math.sin((y2 / Math.max(12, height)) * Math.PI * 2.0 + ph) * amp;
                                ctx.lineTo(wx2, y2);
                            }
                            ctx.lineTo(0, height);
                            ctx.closePath();
                            ctx.fillStyle = Qt.alpha(acc, 0.78).toString();
                            ctx.fill();
                        } else {
                            // Vertical liquid fill (bottom -> top with horizontal wave crest)
                            var fillY = height * (1.0 - frac);
                            ctx.beginPath();
                            ctx.moveTo(0, height);
                            for (var x1 = 0; x1 <= width; x1 += 3) {
                                var wy1 = fillY + Math.sin((x1 / Math.max(12, width)) * Math.PI * 2.4 - ph * 1.1) * amp;
                                ctx.lineTo(x1, wy1);
                            }
                            ctx.lineTo(width, height);
                            ctx.closePath();
                            ctx.fillStyle = Qt.alpha(acc, 0.42).toString();
                            ctx.fill();

                            ctx.beginPath();
                            ctx.moveTo(0, height);
                            for (var x2 = 0; x2 <= width; x2 += 3) {
                                var wy2 = fillY + Math.sin((x2 / Math.max(12, width)) * Math.PI * 2.0 + ph) * amp;
                                ctx.lineTo(x2, wy2);
                            }
                            ctx.lineTo(width, height);
                            ctx.closePath();
                            ctx.fillStyle = Qt.alpha(acc, 0.78).toString();
                            ctx.fill();
                        }
                        ctx.restore();

                        // Crisp capsule outline
                        _roundRectPath(ctx, bw * 0.5, bw * 0.5, width - bw, height - bw, r);
                        ctx.strokeStyle = Qt.alpha(fg, 0.24).toString();
                        ctx.lineWidth = bw;
                        ctx.stroke();
                    }
                }

                // Dual-layer inverted-contrast readout (matching Bar BatteryMenu.qml)
                Item {
                    id: liquidReadoutFrame
                    anchors.fill: parent
                    readonly property real fillFrac: Math.max(0.06, Math.min(1.0, batRoot.hostPercent / 100.0))

                    // Base layer over unfilled track
                    Row {
                        id: liquidBaseRow
                        anchors.centerIn: parent
                        spacing: Math.max(4, Math.round(6 * batRoot.s))

                        Text {
                            visible: batRoot.isCharging
                            anchors.verticalCenter: parent.verticalCenter
                            text: "bolt"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Math.max(14, Math.round(22 * batRoot.s))
                            color: batRoot.inkPrimary
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: batRoot.hasHostBattery ? (batRoot.hostPercent + "%") : qsTr("AC")
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(16, Math.round(28 * batRoot.s))
                            font.weight: Font.Bold
                            font.features: ({ "tnum": 1 })
                            color: batRoot.inkPrimary
                        }
                    }

                    // Inverted-contrast overlay clipped to the liquid fill region
                    Item {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.top: batRoot.isVertical ? undefined : parent.top
                        width: batRoot.isVertical ? parent.width : parent.width * liquidReadoutFrame.fillFrac
                        height: batRoot.isVertical ? parent.height * liquidReadoutFrame.fillFrac : parent.height
                        clip: true

                        Item {
                            x: 0
                            y: batRoot.isVertical ? -(liquidReadoutFrame.height - parent.height) : 0
                            width: liquidReadoutFrame.width
                            height: liquidReadoutFrame.height

                            Row {
                                anchors.centerIn: parent
                                spacing: Math.max(4, Math.round(6 * batRoot.s))

                                Text {
                                    visible: batRoot.isCharging
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "bolt"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: Math.max(14, Math.round(22 * batRoot.s))
                                    color: batRoot.widgetPal.onAccent
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: batRoot.hasHostBattery ? (batRoot.hostPercent + "%") : qsTr("AC")
                                    font.family: "Google Sans"
                                    font.pixelSize: Math.max(16, Math.round(28 * batRoot.s))
                                    font.weight: Font.Bold
                                    font.features: ({ "tnum": 1 })
                                    color: batRoot.widgetPal.onAccent
                                }
                            }
                        }
                    }
                }
            }

            // Details row (time estimate + clickable power profile)
            RowLayout {
                visible: batRoot.showDetails
                Layout.fillWidth: true
                spacing: Math.max(6, Math.round(8 * batRoot.s))

                Text {
                    Layout.fillWidth: true
                    text: batRoot.timeStr
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(8, Math.round(11 * batRoot.s))
                    font.weight: Font.Medium
                    color: batRoot.inkSecondary
                    elide: Text.ElideRight
                }

                ProfileChip {}
            }

            BtMiniStrip {
                Layout.fillWidth: true
            }
        }
    }

    // =========================================================================
    // STYLE 2: ORBITAL — Circular charge ring + profile & Bluetooth strip
    // =========================================================================
    Item {
        visible: batRoot.batStyle === "orbital"
        anchors.fill: parent

        GridLayout {
            anchors.centerIn: parent
            width: parent.width - Math.round(12 * batRoot.s)
            columns: batRoot.isVertical ? 1 : 2
            columnSpacing: Math.max(10, Math.round(14 * batRoot.s))
            rowSpacing: Math.max(6, Math.round(8 * batRoot.s))

            Item {
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                Layout.preferredWidth: Math.max(64, Math.round(112 * batRoot.s))
                Layout.preferredHeight: Layout.preferredWidth

                Canvas {
                    id: batOrbCanvas
                    anchors.fill: parent
                    antialiasing: true
                    renderTarget: Canvas.Image
                    property int pct: batRoot.hostPercent
                    property color acc: batRoot.hostSemanticAccent
                    property color fg: batRoot.inkPrimary
                    onPctChanged: requestPaint()
                    onAccChanged: requestPaint()
                    onFgChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 4 || height <= 4) return;
                        ctx.reset();
                        var cx = width * 0.5, cy = height * 0.5;
                        var lw = Math.max(4, 7 * batRoot.s);
                        var r = Math.min(cx, cy) - lw;
                        var startA = -Math.PI * 0.5;

                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.strokeStyle = Qt.alpha(fg, 0.16).toString();
                        ctx.lineWidth = lw;
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.arc(cx, cy, r, startA, startA + Math.PI * 2 * Math.max(0.03, pct / 100.0));
                        ctx.strokeStyle = acc.toString();
                        ctx.lineWidth = lw;
                        ctx.lineCap = "round";
                        ctx.stroke();
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Text {
                        visible: batRoot.isCharging
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "bolt"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(10, Math.round(16 * batRoot.s))
                        color: batRoot.inkAccent
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: batRoot.hasHostBattery ? (batRoot.hostPercent + "%") : qsTr("AC")
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(13, Math.round(22 * batRoot.s))
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                        color: batRoot.inkPrimary
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.max(4, Math.round(6 * batRoot.s))

                Text {
                    visible: batRoot.showDetails
                    Layout.fillWidth: true
                    horizontalAlignment: batRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                    text: batRoot.timeStr
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(8, Math.round(11 * batRoot.s))
                    color: batRoot.inkSecondary
                    elide: Text.ElideRight
                }

                ProfileChip {
                    visible: batRoot.showDetails
                    Layout.alignment: batRoot.isVertical ? Qt.AlignHCenter : Qt.AlignLeft
                }

                BtMiniStrip {
                    Layout.fillWidth: true
                }
            }
        }
    }

    // =========================================================================
    // STYLE 3: MINIMAL — Clean floating percentage, slim bar & Bluetooth chips
    // =========================================================================
    Item {
        visible: batRoot.batStyle === "minimal"
        anchors.fill: parent

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - Math.round(12 * batRoot.s)
            spacing: Math.max(4, Math.round(6 * batRoot.s))

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.max(4, Math.round(6 * batRoot.s))

                Text {
                    text: batRoot.isCharging ? "bolt" : "battery_5_bar"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: Math.max(14, Math.round(20 * batRoot.s))
                    color: batRoot.inkAccent
                }
                Text {
                    text: batRoot.hasHostBattery ? (batRoot.hostPercent + "%") : qsTr("AC Power")
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(14, Math.round(24 * batRoot.s))
                    font.weight: Font.Bold
                    font.features: ({ "tnum": 1 })
                    color: batRoot.inkPrimary
                }
                Item { Layout.fillWidth: true }
                ProfileChip { visible: batRoot.showDetails && !batRoot.isVertical }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(4, Math.round(6 * batRoot.s))
                radius: height * 0.5
                color: Qt.alpha(batRoot.inkPrimary, 0.16)
                Rectangle {
                    width: Math.max(height, parent.width * (batRoot.hostPercent / 100.0))
                    height: parent.height
                    radius: parent.radius
                    color: batRoot.hostSemanticAccent
                }
            }

            Text {
                visible: batRoot.showDetails
                Layout.fillWidth: true
                text: batRoot.timeStr
                font.family: "Google Sans"
                font.pixelSize: Math.max(8, Math.round(10.5 * batRoot.s))
                color: batRoot.inkSecondary
                elide: Text.ElideRight
            }

            BtMiniStrip {
                Layout.fillWidth: true
            }
        }
    }

    // =========================================================================
    // STYLE 4: DEVICES (labeled "Pills") — Tonal tiles matching System Monitor pills
    // =========================================================================
    Item {
        visible: batRoot.batStyle === "devices"
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.max(3, Math.round(5 * batRoot.s))
            spacing: Math.max(6, Math.round(8 * batRoot.s))

            RowLayout {
                visible: batRoot.showDetails
                Layout.fillWidth: true
                Text {
                    text: qsTr("POWER")
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(8, Math.round(10 * batRoot.s))
                    font.weight: Font.Bold
                    font.letterSpacing: Math.max(0.5, 1.2 * batRoot.s)
                    color: batRoot.inkSecondary
                }
                Item { Layout.fillWidth: true }
                ProfileChip {}
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: batRoot.isVertical ? 1 : batRoot.allPowerDevices.length
                columnSpacing: Math.max(6, Math.round(9 * batRoot.s))
                rowSpacing: Math.max(6, Math.round(8 * batRoot.s))

                Repeater {
                    model: batRoot.allPowerDevices
                    delegate: Rectangle {
                        id: batPillCard
                        required property var modelData
                        required property int index
                        readonly property real liveRatio: Math.max(0.05, Math.min(1.0, Number(modelData.pct || 0) / 100.0))
                        readonly property color cardAcc: batRoot.deviceAccent(index)
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Math.max(10, Math.round(20 * batRoot.s))
                        color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.72)
                        border.width: Math.max(1, Math.round(1 * batRoot.s))
                        border.color: Qt.alpha(Colors.cfg.outlineVariant, 0.22)

                        // Vertical row (matching System Monitor pills)
                        RowLayout {
                            visible: batRoot.isVertical
                            anchors.fill: parent
                            anchors.leftMargin: Math.max(8, Math.round(12 * batRoot.s))
                            anchors.rightMargin: Math.max(8, Math.round(12 * batRoot.s))
                            spacing: Math.max(8, Math.round(10 * batRoot.s))

                            Rectangle {
                                Layout.preferredWidth: Math.max(20, Math.round(30 * batRoot.s))
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth * 0.5
                                color: batRoot.widgetPal.surfaceContainer

                                Text {
                                    anchors.centerIn: parent
                                    text: batPillCard.modelData.icon
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: Math.max(11, Math.round(16 * batRoot.s))
                                    color: batRoot.widgetPal.onSurfaceContainer
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Math.max(3, Math.round(5 * batRoot.s))

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        text: batPillCard.modelData.name
                                        font.family: "Google Sans"
                                        font.pixelSize: Math.max(8, Math.round(11 * batRoot.s))
                                        font.weight: Font.Medium
                                        color: batRoot.inkSecondary
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: batPillCard.modelData.pct + "%"
                                        font.family: "Google Sans"
                                        font.pixelSize: Math.max(9, Math.round(13.5 * batRoot.s))
                                        font.weight: Font.Bold
                                        font.features: ({ "tnum": 1 })
                                        color: batRoot.inkPrimary
                                    }
                                }

                                // Progress track + stop indicator dot
                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.max(5, Math.round(7 * batRoot.s))

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: height * 0.5
                                        color: Qt.alpha(batRoot.inkPrimary, 0.14)
                                    }
                                    Rectangle {
                                        width: Math.max(height, parent.width * batPillCard.liveRatio)
                                        height: parent.height
                                        radius: height * 0.5
                                        color: batPillCard.cardAcc
                                        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                    }
                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.rightMargin: Math.max(1, Math.round(1.5 * batRoot.s))
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.max(3, Math.round(4 * batRoot.s))
                                        height: width
                                        radius: width * 0.5
                                        color: Qt.alpha(batPillCard.cardAcc, 0.85)
                                    }
                                }
                            }
                        }

                        // Horizontal squircle tile (matching System Monitor pills)
                        ColumnLayout {
                            visible: !batRoot.isVertical
                            anchors.fill: parent
                            anchors.margins: Math.max(7, Math.round(11 * batRoot.s))
                            spacing: Math.max(4, Math.round(6 * batRoot.s))

                            RowLayout {
                                Layout.fillWidth: true
                                Rectangle {
                                    Layout.preferredWidth: Math.max(18, Math.round(26 * batRoot.s))
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Layout.preferredWidth * 0.5
                                    color: batRoot.widgetPal.surfaceContainer

                                    Text {
                                        anchors.centerIn: parent
                                        text: batPillCard.modelData.icon
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: Math.max(10, Math.round(14 * batRoot.s))
                                        color: batRoot.widgetPal.onSurfaceContainer
                                    }
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    Layout.maximumWidth: Math.round(64 * batRoot.s)
                                    text: batPillCard.modelData.name
                                    font.family: "Google Sans"
                                    font.pixelSize: Math.max(7, Math.round(10.5 * batRoot.s))
                                    font.weight: Font.Medium
                                    color: batRoot.inkSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                text: batPillCard.modelData.pct + "%"
                                font.family: "Google Sans"
                                font.pixelSize: Math.max(13, Math.round(22 * batRoot.s))
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                                color: batRoot.inkPrimary
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.max(5, Math.round(7 * batRoot.s))

                                Rectangle {
                                    anchors.fill: parent
                                    radius: height * 0.5
                                    color: Qt.alpha(batRoot.inkPrimary, 0.14)
                                }
                                Rectangle {
                                    width: Math.max(height, parent.width * batPillCard.liveRatio)
                                    height: parent.height
                                    radius: height * 0.5
                                    color: batPillCard.cardAcc
                                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.rightMargin: Math.max(1, Math.round(1.5 * batRoot.s))
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(3, Math.round(4 * batRoot.s))
                                    height: width
                                    radius: width * 0.5
                                    color: Qt.alpha(batPillCard.cardAcc, 0.85)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 5: ASCII — Retro terminal TUI battery & Bluetooth power meter
    // =========================================================================
    Item {
        id: asciiBatView
        visible: batRoot.batStyle === "ascii"
        anchors.fill: parent

        function _asciiBar(pctVal, slots) {
            var n = Math.max(6, slots);
            var fill = Math.round(Math.max(0, Math.min(100, pctVal)) / 100.0 * n);
            var out = "[";
            for (var i = 0; i < n; i++) out += (i < fill ? "█" : "░");
            return out + "]";
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - Math.round(12 * batRoot.s)
            spacing: Math.max(3, Math.round(5 * batRoot.s))

            RowLayout {
                width: parent.width
                Text {
                    Layout.fillWidth: true
                    text: "┌─[ " + (batRoot.isCharging ? "⚡ CHG" : "BAT") + " · " + (batRoot.hasHostBattery ? (batRoot.hostPercent + "%") : "AC") + " ]"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(7, Math.round(11 * batRoot.s))
                    font.weight: Font.Bold
                    color: batRoot.inkAccent
                    elide: Text.ElideRight
                }
                Rectangle {
                    visible: batRoot.showDetails
                    implicitWidth: ascProfTxt.implicitWidth + Math.max(4, Math.round(8 * batRoot.s))
                    implicitHeight: ascProfTxt.implicitHeight + Math.max(2, Math.round(4 * batRoot.s))
                    width: implicitWidth
                    height: implicitHeight
                    radius: 0
                    color: ascProfMa.containsMouse ? Qt.alpha(batRoot.inkAccent, 0.25) : Qt.alpha(batRoot.inkAccent, 0.14)

                    Text {
                        id: ascProfTxt
                        anchors.centerIn: parent
                        text: "[" + batRoot.profileLabel.toUpperCase() + "]"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(9.5 * batRoot.s))
                        font.weight: Font.Bold
                        color: batRoot.inkAccent
                    }
                    MouseArea {
                        id: ascProfMa
                        anchors.fill: parent
                        hoverEnabled: batRoot.interactive
                        enabled: batRoot.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PowerProfileService.cycleProfile()
                    }
                }
            }

            // Host battery ASCII bar
            Text {
                width: parent.width
                horizontalAlignment: batRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                text: asciiBatView._asciiBar(batRoot.hostPercent, batRoot.isVertical ? 14 : 20) + " " + (batRoot.hasHostBattery ? (batRoot.hostPercent + "%") : "AC")
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(8, Math.round(12 * batRoot.s))
                font.weight: Font.Bold
                color: batRoot.inkPrimary
                elide: Text.ElideRight
            }

            // Time estimate line
            Text {
                visible: batRoot.showDetails
                width: parent.width
                horizontalAlignment: batRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                text: "> " + batRoot.timeStr
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(10 * batRoot.s))
                color: batRoot.inkSecondary
                elide: Text.ElideRight
            }

            // Connected Bluetooth devices in ASCII
            Repeater {
                model: batRoot.btBatteryDevices
                delegate: Text {
                    required property var modelData
                    width: parent.width
                    horizontalAlignment: batRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                    text: "  " + modelData.name + " " + asciiBatView._asciiBar(modelData.pct, 8) + " " + modelData.pct + "%"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(7, Math.round(10 * batRoot.s))
                    color: batRoot.inkPrimary
                    elide: Text.ElideRight
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: batRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                text: batRoot.isVertical ? "└─────────────────────┘" : "└─────────────────────────────┘"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(10.5 * batRoot.s))
                color: Qt.alpha(batRoot.inkPrimary, 0.45)
                elide: Text.ElideRight
            }
        }
    }

    // =========================================================================
    // STYLE 6: MATERIAL — M3 Expressive Hero 12-Lobe Blossom + Clover Crest + BT Mini-Rings
    // =========================================================================
    Item {
        id: matBatView
        visible: batRoot.batStyle === "material"
        anchors.fill: parent

        readonly property bool isLowAlert: batRoot.hasHostBattery && !batRoot.isCharging && batRoot.hostPercent <= 20
        readonly property color cookieBgCol: {
            if (batRoot.colorTone === "light") return Qt.alpha(batRoot.inkPrimary, 0.18);
            if (batRoot.colorTone === "dark") return Qt.alpha(batRoot.inkPrimary, 0.78);
            var base = isLowAlert ? "#f38ba8" : (Colors.cfg ? Colors.cfg.primary : "#89b4fa");
            return Qt.tint(Colors.m3SurfaceContainerHigh, Qt.alpha(base, 0.28));
        }
        readonly property color cookieFillCol: {
            if (batRoot.colorTone === "light") return Qt.alpha(batRoot.inkPrimary, 0.44);
            if (batRoot.colorTone === "dark") return batRoot.inkAccent;
            var base = isLowAlert ? "#f38ba8" : (Colors.cfg ? Colors.cfg.primary : "#89b4fa");
            return Qt.alpha(base, 0.80);
        }
        readonly property color crestBgCol: {
            if (batRoot.colorTone === "light") return batRoot.inkPrimary;
            if (batRoot.colorTone === "dark") return batRoot.widgetPal.onAccent;
            if (isLowAlert) return "#f38ba8";
            return (Colors.cfg && Colors.cfg.tertiary) ? Colors.cfg.tertiary
                : ((Colors.cfg && Colors.cfg.secondary) ? Colors.cfg.secondary : batRoot.inkAccent);
        }
        readonly property color crestFgCol: {
            if (batRoot.colorTone === "light") return batRoot.widgetPal.onAccent;
            if (batRoot.colorTone === "dark") return batRoot.inkPrimary;
            return batRoot.widgetPal.onAccent;
        }
        readonly property color heroTextCol: {
            if (batRoot.colorTone === "dark") return batRoot.widgetPal.onAccent;
            if (batRoot.colorTone === "primary" && (!batRoot.hasHostBattery || batRoot.hostPercent >= 55))
                return batRoot.widgetPal.onAccent;
            return batRoot.inkPrimary;
        }

        GridLayout {
            anchors.centerIn: parent
            width: parent.width - Math.round(10 * batRoot.s)
            columns: batRoot.isVertical ? 1 : 2
            columnSpacing: Math.max(10, Math.round(14 * batRoot.s))
            rowSpacing: Math.max(6, Math.round(8 * batRoot.s))

            // ── Hero 12-Lobe Scalloped Blossom / Cookie Battery Sculpture ──
            Item {
                id: heroCookieBox
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                Layout.preferredWidth: Math.max(66, Math.round((batRoot.isVertical ? 114 : 108) * batRoot.s))
                Layout.preferredHeight: Layout.preferredWidth

                Canvas {
                    id: heroCookieCanvas
                    anchors.fill: parent
                    antialiasing: true
                    renderTarget: Canvas.Image

                    property real pctVal: batRoot.hasHostBattery ? batRoot.hostPercent : 100
                    Behavior on pctVal { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                    property real ph: batRoot.wavePhase
                    property bool chg: batRoot.isCharging
                    property color bgCol: matBatView.cookieBgCol
                    property color fillCol: matBatView.cookieFillCol
                    property color rimCol: matBatView.crestBgCol

                    onPctValChanged: requestPaint()
                    onPhChanged: requestPaint()
                    onChgChanged: requestPaint()
                    onBgColChanged: requestPaint()
                    onFillColChanged: requestPaint()
                    onRimColChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    function _traceBlossom(ctx, w, h, pad) {
                        var cx = w * 0.5, cy = h * 0.5;
                        var maxR = Math.min(cx, cy) - pad;
                        var amp = 0.075;
                        var baseR = maxR / (1.0 + amp);
                        var steps = 144;
                        ctx.beginPath();
                        for (var i = 0; i <= steps; i++) {
                            var a = (i / steps) * Math.PI * 2;
                            var rr = baseR * (1.0 + amp * Math.cos(12 * a));
                            var px = cx + Math.cos(a) * rr;
                            var py = cy + Math.sin(a) * rr;
                            if (i === 0) ctx.moveTo(px, py);
                            else ctx.lineTo(px, py);
                        }
                        ctx.closePath();
                    }

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 8 || height <= 8) return;
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        var pad = Math.max(2, 3 * batRoot.s);

                        // 1. Tonal 12-lobe cookie base
                        _traceBlossom(ctx, width, height, pad);
                        ctx.fillStyle = bgCol.toString();
                        ctx.fill();

                        // 2. Clipped live bottom-up liquid charge level
                        ctx.save();
                        _traceBlossom(ctx, width, height, pad);
                        ctx.clip();

                        var frac = Math.max(0.08, Math.min(1.0, pctVal / 100.0));
                        var fillY = height * (1.0 - frac);
                        var amp = chg ? Math.max(2.5, 4.2 * batRoot.s) : Math.max(1.5, 2.4 * batRoot.s);

                        // Back soft wave
                        ctx.beginPath();
                        ctx.moveTo(0, height);
                        for (var x1 = 0; x1 <= width; x1 += 3) {
                            var wy1 = fillY + Math.sin((x1 / Math.max(12, width)) * Math.PI * 2.2 - ph * 1.1) * amp;
                            ctx.lineTo(x1, wy1);
                        }
                        ctx.lineTo(width, height);
                        ctx.closePath();
                        ctx.fillStyle = Qt.alpha(fillCol, 0.45).toString();
                        ctx.fill();

                        // Front main wave
                        ctx.beginPath();
                        ctx.moveTo(0, height);
                        for (var x2 = 0; x2 <= width; x2 += 3) {
                            var wy2 = fillY + Math.sin((x2 / Math.max(12, width)) * Math.PI * 2.0 + ph) * amp;
                            ctx.lineTo(x2, wy2);
                        }
                        ctx.lineTo(width, height);
                        ctx.closePath();
                        ctx.fillStyle = fillCol.toString();
                        ctx.fill();

                        // Subtle upper M3 highlight sheen
                        var sheen = ctx.createLinearGradient(0, 0, 0, height * 0.45);
                        sheen.addColorStop(0.0, "rgba(255,255,255,0.16)");
                        sheen.addColorStop(1.0, "rgba(255,255,255,0.0)");
                        ctx.fillStyle = sheen;
                        ctx.fillRect(0, 0, width, height * 0.45);

                        ctx.restore();

                        // 3. Crisp rim stroke
                        _traceBlossom(ctx, width, height, pad);
                        ctx.strokeStyle = Qt.alpha(rimCol, 0.40).toString();
                        ctx.lineWidth = Math.max(1.2, 1.6 * batRoot.s);
                        ctx.stroke();
                    }
                }

                // Oversized sculptural percentage readout
                Row {
                    anchors.centerIn: parent
                    spacing: Math.max(1, Math.round(1 * batRoot.s))

                    Text {
                        anchors.baseline: parent.verticalCenter
                        anchors.baselineOffset: Math.round(10 * batRoot.s)
                        text: batRoot.hasHostBattery ? String(batRoot.hostPercent) : qsTr("AC")
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(16, Math.round(28 * batRoot.s))
                        font.weight: Font.Black
                        font.letterSpacing: -1.0 * batRoot.s
                        font.features: ({ "tnum": 1 })
                        color: matBatView.heroTextCol
                    }
                    Text {
                        visible: batRoot.hasHostBattery
                        anchors.baseline: parent.verticalCenter
                        anchors.baselineOffset: Math.round(8 * batRoot.s)
                        text: "%"
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(9, Math.round(13 * batRoot.s))
                        font.weight: Font.Bold
                        color: Qt.alpha(matBatView.heroTextCol, 0.85)
                    }
                }

                // Overlapping 4-Lobe Clover Crest Badge (top-right corner)
                Item {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: -Math.round(2 * batRoot.s)
                    anchors.rightMargin: -Math.round(2 * batRoot.s)
                    width: Math.max(22, Math.round(34 * batRoot.s))
                    height: width

                    Canvas {
                        id: cloverCrestCanvas
                        anchors.fill: parent
                        antialiasing: true
                        renderTarget: Canvas.Image
                        property color bgCol: matBatView.crestBgCol
                        onBgColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d");
                            if (!ctx || width <= 4 || height <= 4) return;
                            ctx.reset();
                            var cx = width * 0.5, cy = height * 0.5;
                            var amp = 0.13;
                            var baseR = (Math.min(cx, cy) - 1) / (1.0 + amp);
                            ctx.beginPath();
                            for (var i = 0; i <= 72; i++) {
                                var a = (i / 72) * Math.PI * 2;
                                var rr = baseR * (1.0 + amp * Math.cos(4 * (a - Math.PI * 0.25)));
                                var px = cx + Math.cos(a) * rr;
                                var py = cy + Math.sin(a) * rr;
                                if (i === 0) ctx.moveTo(px, py);
                                else ctx.lineTo(px, py);
                            }
                            ctx.closePath();
                            ctx.fillStyle = bgCol.toString();
                            ctx.fill();
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: batRoot.isCharging ? "bolt" : batRoot.profileIcon
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(11, Math.round(17 * batRoot.s))
                        color: matBatView.crestFgCol
                    }
                }
            }

            // ── Expressive Info, Power Profile Pill & Bluetooth Mini-Rings ──
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.max(5, Math.round(7 * batRoot.s))

                // Status & Time estimate
                ColumnLayout {
                    visible: batRoot.showDetails
                    Layout.fillWidth: true
                    spacing: Math.max(1, Math.round(1.5 * batRoot.s))

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: batRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                        text: !batRoot.hasHostBattery ? qsTr("AC Power")
                            : (batRoot.isCharging ? qsTr("Charging") : qsTr("On Battery"))
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(10, Math.round(14 * batRoot.s))
                        font.weight: Font.Bold
                        color: batRoot.inkPrimary
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: batRoot.timeStr.length > 0
                        Layout.fillWidth: true
                        horizontalAlignment: batRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                        text: batRoot.timeStr
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(8, Math.round(10.5 * batRoot.s))
                        font.weight: Font.Medium
                        color: batRoot.inkSecondary
                        elide: Text.ElideRight
                    }
                }

                // Expressive M3 Stadium Power Profile Pill (interactive)
                Rectangle {
                    visible: batRoot.showDetails
                    Layout.alignment: batRoot.isVertical ? Qt.AlignHCenter : Qt.AlignLeft
                    implicitWidth: matProfRow.implicitWidth + Math.max(12, Math.round(20 * batRoot.s))
                    implicitHeight: Math.max(20, Math.round(28 * batRoot.s))
                    width: implicitWidth
                    height: implicitHeight
                    radius: height * 0.5
                    color: matProfMa.containsMouse
                        ? Qt.alpha(batRoot.inkAccent, 0.30)
                        : batRoot.widgetPal.surfaceContainer
                    scale: matProfMa.pressed ? 0.95 : 1.0
                    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                    Row {
                        id: matProfRow
                        anchors.centerIn: parent
                        spacing: Math.max(4, Math.round(6 * batRoot.s))

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: batRoot.profileIcon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Math.max(11, Math.round(15 * batRoot.s))
                            color: batRoot.widgetPal.onSurfaceContainer
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: batRoot.profileLabel
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(8, Math.round(11.5 * batRoot.s))
                            font.weight: Font.Bold
                            color: batRoot.widgetPal.onSurfaceContainer
                        }
                    }

                    MouseArea {
                        id: matProfMa
                        anchors.fill: parent
                        hoverEnabled: batRoot.interactive
                        enabled: batRoot.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PowerProfileService.cycleProfile()
                    }
                }

                // Expressive Bluetooth Mini-Ring Badges
                Flow {
                    visible: batRoot.btBatteryDevices.length > 0
                    Layout.fillWidth: !batRoot.isVertical
                    Layout.maximumWidth: parent.width
                    Layout.alignment: batRoot.isVertical ? Qt.AlignHCenter : Qt.AlignLeft
                    spacing: Math.max(5, Math.round(7 * batRoot.s))

                    Repeater {
                        model: batRoot.btBatteryDevices
                        delegate: Rectangle {
                            id: matBtBadge
                            required property var modelData
                            required property int index
                            readonly property color btAcc: batRoot.deviceAccent(index + 1)
                            implicitWidth: matBtRow.implicitWidth + Math.max(8, Math.round(14 * batRoot.s))
                            implicitHeight: Math.max(22, Math.round(30 * batRoot.s))
                            width: implicitWidth
                            height: implicitHeight
                            radius: Math.max(10, Math.round(14 * batRoot.s))
                            color: batRoot.colorTone === "dark"
                                ? Qt.alpha(batRoot.inkPrimary, 0.72)
                                : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.80)
                            border.width: Math.max(1, Math.round(1 * batRoot.s))
                            border.color: Qt.alpha(matBtBadge.btAcc, 0.34)

                            Row {
                                id: matBtRow
                                anchors.centerIn: parent
                                spacing: Math.max(4, Math.round(6 * batRoot.s))

                                // Mini radial charge ring around Bluetooth device icon
                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(16, Math.round(22 * batRoot.s))
                                    height: width

                                    Canvas {
                                        anchors.fill: parent
                                        antialiasing: true
                                        renderTarget: Canvas.Image
                                        property int devPct: matBtBadge.modelData.pct
                                        property color accCol: matBtBadge.btAcc
                                        property color fgCol: batRoot.colorTone === "dark" ? batRoot.widgetPal.onAccent : batRoot.inkPrimary
                                        onDevPctChanged: requestPaint()
                                        onAccColChanged: requestPaint()
                                        onFgColChanged: requestPaint()
                                        onWidthChanged: requestPaint()
                                        onHeightChanged: requestPaint()

                                        onPaint: {
                                            var ctx = getContext("2d");
                                            if (!ctx || width <= 4 || height <= 4) return;
                                            ctx.reset();
                                            var cx = width * 0.5, cy = height * 0.5;
                                            var lw = Math.max(1.8, 2.4 * batRoot.s);
                                            var r = Math.min(cx, cy) - lw * 0.75;
                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                            ctx.strokeStyle = Qt.alpha(fgCol, 0.18).toString();
                                            ctx.lineWidth = lw;
                                            ctx.stroke();

                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, -Math.PI * 0.5, -Math.PI * 0.5 + Math.PI * 2 * Math.max(0.04, devPct / 100.0));
                                            ctx.strokeStyle = accCol.toString();
                                            ctx.lineWidth = lw;
                                            ctx.lineCap = "round";
                                            ctx.stroke();
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: matBtBadge.modelData.icon
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: Math.max(8, Math.round(11 * batRoot.s))
                                        color: batRoot.colorTone === "dark" ? batRoot.widgetPal.onAccent : batRoot.inkPrimary
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: matBtBadge.modelData.pct + "%"
                                    font.family: "Montserrat"
                                    font.pixelSize: Math.max(8, Math.round(11 * batRoot.s))
                                    font.weight: Font.ExtraBold
                                    font.features: ({ "tnum": 1 })
                                    color: batRoot.colorTone === "dark" ? batRoot.widgetPal.onAccent : batRoot.inkPrimary
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
