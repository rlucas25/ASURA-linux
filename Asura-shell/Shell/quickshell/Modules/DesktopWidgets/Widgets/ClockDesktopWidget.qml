import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.Asura
import qs.Services
import "ClockWidgetConfig.js" as ClockConfig

Item {
    id: clockRoot

    property string widgetMode: "minimal"
    property var widgetOptions: ({})
    property real widgetScale: 1.0
    property bool previewMode: false

    readonly property var resolvedConfig: ClockConfig.normalizeClockOptions(
        widgetOptions,
        widgetMode,
        Boolean(Config.cfg && Config.cfg.clock24h)
    )
    readonly property string clockStyle: resolvedConfig.style          // "simple" | "material" | "paper"
    readonly property bool isVertical: resolvedConfig.orientation === "vertical"
    readonly property bool showDate: resolvedConfig.showDate
    readonly property bool use24h: resolvedConfig.use24h
    readonly property real s: isNaN(widgetScale) ? 1.0 : Math.max(0.15, widgetScale)

    property string hoursText: "12"
    property string minutesText: "00"
    property string ampmText: ""
    property string weekdayLong: ""
    property string weekdayShort: ""
    property string dayNumText: ""
    property string monthShort: ""
    property string monthLong: ""
    property string dateText: ""
    property int currentSeconds: 0
    property real hourAngleDeg: 0
    property real minuteAngleDeg: 0
    property real secondAngleDeg: 0

    // Adaptive Material You mini-palette (driven by widget's chosen colorTone: primary / light / dark)
    readonly property string colorTone: (widgetOptions && widgetOptions.colorTone) ? String(widgetOptions.colorTone) : "primary"
    readonly property var widgetPal: DesktopWidgetService.resolveWidgetPalette(colorTone)
    readonly property color _priCol: widgetPal.inkAccent
    readonly property color inkPrimary: widgetPal.inkPrimary
    readonly property color inkAccent: widgetPal.inkAccent
    readonly property color inkMuted: widgetPal.onSurfaceContainer
    readonly property color shadowTint: colorTone === "dark" ? Qt.rgba(255, 255, 255, 0.16) : Qt.rgba(0, 0, 0, 0.42)
    readonly property color _surfLowCol: Colors.m3SurfaceContainerLowest

    // Material sculptural interlocking palette (deep chromatic primary vs luminous pastel primary)
    readonly property color matDark: Qt.rgba(
        _priCol.r * 0.20 + _surfLowCol.r * 0.72 + 0.01,
        _priCol.g * 0.22 + _surfLowCol.g * 0.70 + 0.02,
        _priCol.b * 0.30 + _surfLowCol.b * 0.64 + 0.04,
        1.0
    )
    readonly property color matLight: Qt.rgba(
        _priCol.r * 0.44 + 0.56,
        _priCol.g * 0.44 + 0.56,
        _priCol.b * 0.44 + 0.56,
        1.0
    )

    // Paper flip-clock palette (warm tactile ivory face tinted subtly with widget's tone accent)
    readonly property color paperFaceTop: Qt.tint("#fcf8ec", Qt.alpha(clockRoot._priCol, 0.06))
    readonly property color paperFaceBottom: Qt.tint("#f4edd8", Qt.alpha(clockRoot._priCol, 0.09))
    readonly property color paperInk: "#17181c"
    readonly property color paperFrame: "#141518"
    readonly property color paperCalBody: Qt.tint("#1e1f22", Qt.alpha(Colors.m3SurfaceContainerLowest, 0.45))

    function _repaintActiveCanvas() {
        if (clockStyle === "material" && materialCanvas.visible)
            materialCanvas.requestPaint();
        else if (clockStyle === "analog" && analogCanvas.visible)
            analogCanvas.requestPaint();
        else if (clockStyle === "blossom" && blossomCanvas.visible)
            blossomCanvas.requestPaint();
        else if (clockStyle === "dotmatrix" && dotMatrixCanvas.visible)
            dotMatrixCanvas.requestPaint();
        else if (clockStyle === "outline" && outlineCanvas.visible)
            outlineCanvas.requestPaint();
        else if (clockStyle === "orbital" && orbitalCanvas.visible)
            orbitalCanvas.requestPaint();
        else if (clockStyle === "pixelart" && pixelArtCanvas.visible)
            pixelArtCanvas.requestPaint();
        else if (clockStyle === "cyber" && cyberFrameCanvas.visible)
            cyberFrameCanvas.requestPaint();
    }

    function _refreshClock() {
        var now = new Date();
        var rawH = now.getHours();
        var m = now.getMinutes();
        var sec = now.getSeconds();
        var h = rawH;
        var suffix = "";
        if (!use24h) {
            suffix = h >= 12 ? "PM" : "AM";
            h = h % 12;
            if (h === 0)
                h = 12;
        }
        var nextH = (h < 10 ? "0" : "") + h;
        var nextM = (m < 10 ? "0" : "") + m;
        var timeChanged = (nextH !== hoursText || nextM !== minutesText || suffix !== ampmText);
        var secChanged = (sec !== currentSeconds);

        hoursText = nextH;
        minutesText = nextM;
        ampmText = suffix;
        currentSeconds = sec;
        hourAngleDeg = ((rawH % 12) + m / 60.0 + sec / 3600.0) * 30.0;
        minuteAngleDeg = (m + sec / 60.0) * 6.0;
        secondAngleDeg = sec * 6.0;

        weekdayLong = Qt.formatDateTime(now, "dddd");
        weekdayShort = Qt.formatDateTime(now, "ddd").replace(/\.$/, "").toUpperCase();
        dayNumText = Qt.formatDateTime(now, "d");
        monthShort = Qt.formatDateTime(now, "MMM").replace(/\.$/, "").toUpperCase();
        monthLong = Qt.formatDateTime(now, "MMMM");
        dateText = Qt.formatDateTime(now, "MMM d");

        if (clockStyle === "analog" || clockStyle === "blossom" || clockStyle === "orbital") {
            if (secChanged || timeChanged)
                _repaintActiveCanvas();
        } else if (timeChanged) {
            _repaintActiveCanvas();
        }
    }

    onUse24hChanged: _refreshClock()
    onClockStyleChanged: Qt.callLater(_repaintActiveCanvas)
    onIsVerticalChanged: Qt.callLater(_repaintActiveCanvas)
    onShowDateChanged: Qt.callLater(_repaintActiveCanvas)
    onMatDarkChanged: _repaintActiveCanvas()
    onMatLightChanged: _repaintActiveCanvas()
    onInkPrimaryChanged: _repaintActiveCanvas()
    onInkAccentChanged: _repaintActiveCanvas()
    Component.onCompleted: _refreshClock()

    Timer {
        interval: clockRoot.previewMode ? 15000 : 1000
        running: (clockRoot && clockRoot.visible) ? true : false
        repeat: true
        triggeredOnStart: true
        onTriggered: clockRoot._refreshClock()
    }

    // =========================================================================
    // STYLE 1: SIMPLE — clean floating typography over wallpaper
    // =========================================================================
    Item {
        id: simpleView
        visible: clockRoot.clockStyle === "simple"
        anchors.fill: parent

        // Horizontal Simple
        Column {
            visible: !clockRoot.isVertical
            anchors.centerIn: parent
            spacing: Math.round(4 * clockRoot.s)

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(5 * clockRoot.s)

                Item {
                    width: simpHShadow.implicitWidth
                    height: simpHShadow.implicitHeight
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: simpHShadow
                        x: Math.max(1, Math.round(2 * clockRoot.s))
                        y: Math.max(2, Math.round(3 * clockRoot.s))
                        text: clockRoot.hoursText + ":" + clockRoot.minutesText
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(10, Math.round(74 * clockRoot.s))
                        font.weight: Font.DemiBold
                        font.letterSpacing: -1.5 * clockRoot.s
                        color: clockRoot.shadowTint
                    }

                    Text {
                        text: simpHShadow.text
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(10, Math.round(74 * clockRoot.s))
                        font.weight: Font.DemiBold
                        font.letterSpacing: -1.5 * clockRoot.s
                        color: clockRoot.inkPrimary
                    }
                }

                Rectangle {
                    visible: !clockRoot.use24h && clockRoot.ampmText !== ""
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(14 * clockRoot.s)
                    width: simpHAmpm.implicitWidth + Math.round(12 * clockRoot.s)
                    height: simpHAmpm.implicitHeight + Math.round(6 * clockRoot.s)
                    radius: Config.m3PillRadius(height)
                    color: Qt.alpha(Colors.m3SecondaryContainer, 0.88)

                    Text {
                        id: simpHAmpm
                        anchors.centerIn: parent
                        text: clockRoot.ampmText
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(6, Math.round(12 * clockRoot.s))
                        font.weight: Font.Bold
                        color: clockRoot.inkMuted
                    }
                }
            }

            // Optional floating date line
            Item {
                visible: clockRoot.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                width: simpHDateShadow.implicitWidth
                height: simpHDateShadow.implicitHeight

                Text {
                    id: simpHDateShadow
                    x: Math.max(1, Math.round(1.5 * clockRoot.s))
                    y: Math.max(1, Math.round(2 * clockRoot.s))
                    text: clockRoot.weekdayLong + "  ·  " + clockRoot.dateText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(7, Math.round(14 * clockRoot.s))
                    font.weight: Font.Medium
                    color: clockRoot.shadowTint
                }

                Text {
                    text: simpHDateShadow.text
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(7, Math.round(14 * clockRoot.s))
                    font.weight: Font.Medium
                    color: Qt.alpha(clockRoot.inkPrimary, 0.92)
                }
            }
        }

        // Vertical Simple (Stacked)
        Column {
            visible: clockRoot.isVertical
            anchors.centerIn: parent
            spacing: Math.round(-16 * clockRoot.s)

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: simpVHrShadow.implicitWidth
                height: simpVHrShadow.implicitHeight

                Text {
                    id: simpVHrShadow
                    x: Math.max(1, Math.round(2 * clockRoot.s))
                    y: Math.max(2, Math.round(4 * clockRoot.s))
                    text: clockRoot.hoursText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(90 * clockRoot.s))
                    font.weight: Font.Bold
                    font.letterSpacing: -3 * clockRoot.s
                    color: clockRoot.shadowTint
                }

                Text {
                    text: clockRoot.hoursText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(90 * clockRoot.s))
                    font.weight: Font.Bold
                    font.letterSpacing: -3 * clockRoot.s
                    color: clockRoot.inkPrimary
                }
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: simpVMinShadow.implicitWidth
                height: simpVMinShadow.implicitHeight

                Text {
                    id: simpVMinShadow
                    x: Math.max(1, Math.round(2 * clockRoot.s))
                    y: Math.max(2, Math.round(4 * clockRoot.s))
                    text: clockRoot.minutesText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(90 * clockRoot.s))
                    font.weight: Font.Bold
                    font.letterSpacing: -3 * clockRoot.s
                    color: clockRoot.shadowTint
                }

                Text {
                    text: clockRoot.minutesText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(90 * clockRoot.s))
                    font.weight: Font.Bold
                    font.letterSpacing: -3 * clockRoot.s
                    color: clockRoot.inkAccent
                }
            }

            Item {
                visible: (!clockRoot.use24h && clockRoot.ampmText !== "") || clockRoot.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                width: simpVFooter.implicitWidth
                height: simpVFooter.implicitHeight + Math.round(18 * clockRoot.s)

                Row {
                    id: simpVFooter
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    spacing: Math.round(6 * clockRoot.s)

                    Rectangle {
                        visible: !clockRoot.use24h && clockRoot.ampmText !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: simpVAmpm.implicitWidth + Math.round(10 * clockRoot.s)
                        height: simpVAmpm.implicitHeight + Math.round(4 * clockRoot.s)
                        radius: Config.m3PillRadius(height)
                        color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.84)

                        Text {
                            id: simpVAmpm
                            anchors.centerIn: parent
                            text: clockRoot.ampmText
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(6, Math.round(10 * clockRoot.s))
                            font.weight: Font.Bold
                            color: clockRoot.inkPrimary
                        }
                    }

                    Item {
                        visible: clockRoot.showDate
                        anchors.verticalCenter: parent.verticalCenter
                        width: simpVDateShadow.implicitWidth
                        height: simpVDateShadow.implicitHeight

                        Text {
                            id: simpVDateShadow
                            x: Math.max(1, Math.round(1.5 * clockRoot.s))
                            y: Math.max(1, Math.round(2 * clockRoot.s))
                            text: clockRoot.weekdayShort + " · " + clockRoot.dateText
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(7, Math.round(13 * clockRoot.s))
                            font.weight: Font.DemiBold
                            color: clockRoot.shadowTint
                        }

                        Text {
                            text: simpVDateShadow.text
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(7, Math.round(13 * clockRoot.s))
                            font.weight: Font.DemiBold
                            color: Qt.alpha(clockRoot.inkPrimary, 0.94)
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 2: MATERIAL — Sculptural Material You interlocking cutout digits
    // =========================================================================
    Item {
        id: materialView
        visible: clockRoot.clockStyle === "material"
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            spacing: Math.round(clockRoot.isVertical ? 4 * clockRoot.s : 6 * clockRoot.s)

            Item {
                id: matCanvasStage
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(20, Math.round((clockRoot.isVertical ? 204 : 348) * clockRoot.s))
                height: Math.max(20, Math.round((clockRoot.isVertical ? 208 : 104) * clockRoot.s))

                Canvas {
                    id: materialCanvas
                    anchors.fill: parent
                    antialiasing: true
                    smooth: true
                    renderTarget: Canvas.Image

                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                    layer.smooth: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Qt.rgba(0, 0, 0, 0.38)
                        shadowBlur: 0.45
                        shadowVerticalOffset: Math.max(1, Math.round(4 * clockRoot.s))
                        shadowHorizontalOffset: Math.max(0, Math.round(1 * clockRoot.s))
                    }

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 2 || height <= 2)
                            return;

                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        var d0 = clockRoot.hoursText.charAt(0) || "0";
                        var d1 = clockRoot.hoursText.charAt(1) || "0";
                        var d2 = clockRoot.minutesText.charAt(0) || "0";
                        var d3 = clockRoot.minutesText.charAt(1) || "0";

                        var cDark = clockRoot.matDark.toString();
                        var cLight = clockRoot.matLight.toString();

                        ctx.textAlign = "center";
                        ctx.textBaseline = "middle";
                        ctx.lineJoin = "round";
                        ctx.lineCap = "round";

                        function drawSculptDigit(ch, cx, cy, fillCol, cutoutWidth) {
                            if (cutoutWidth > 0) {
                                ctx.save();
                                ctx.globalCompositeOperation = "destination-out";
                                ctx.strokeStyle = "#000000";
                                ctx.lineWidth = cutoutWidth;
                                ctx.strokeText(ch, cx, cy);
                                ctx.restore();
                            }
                            ctx.save();
                            ctx.globalCompositeOperation = "source-over";
                            ctx.fillStyle = fillCol;
                            ctx.fillText(ch, cx, cy);
                            ctx.restore();
                        }

                        if (clockRoot.isVertical) {
                            // 2x2 interlocking sculptural clock (Android Material You style)
                            var fSize = Math.max(14, Math.round(Math.min(width * 0.60, height * 0.58)));
                            ctx.font = "900 " + fSize + "px 'Montserrat', 'Google Sans', sans-serif";
                            var cutW = Math.max(3, fSize * 0.125);

                            var centerX = width * 0.5;
                            var centerY = height * 0.52;
                            var dx = fSize * 0.285;
                            var dy = fSize * 0.340;

                            // Top-left (dark), Top-right (light, carves notch into top-left)
                            drawSculptDigit(d0, centerX - dx, centerY - dy, cDark, 0);
                            drawSculptDigit(d1, centerX + dx, centerY - dy, cLight, cutW);
                            // Bottom-left (light, carves notch into top-left), Bottom-right (dark, carves notch into neighbors)
                            drawSculptDigit(d2, centerX - dx, centerY + dy, cLight, cutW);
                            drawSculptDigit(d3, centerX + dx, centerY + dy, cDark, cutW);
                        } else {
                            // 1x4 horizontal sculptural pairs with interlocking notches + sculpted colon
                            var hfSize = Math.max(14, Math.round(Math.min(height * 0.94, width * 0.305)));
                            ctx.font = "900 " + hfSize + "px 'Montserrat', 'Google Sans', sans-serif";
                            var hCutW = Math.max(3, hfSize * 0.115);

                            var cy = height * 0.54;
                            var cx = width * 0.5;
                            var pairGap = hfSize * 0.282;
                            var colonHalf = hfSize * 0.49;

                            var x0 = cx - colonHalf - pairGap * 1.48;
                            var x1 = cx - colonHalf + pairGap * 0.42;
                            var x2 = cx + colonHalf - pairGap * 0.42;
                            var x3 = cx + colonHalf + pairGap * 1.48;

                            drawSculptDigit(d0, x0, cy, cDark, 0);
                            drawSculptDigit(d1, x1, cy, cLight, hCutW);

                            // Sculpted tonal colon dots
                            var dotR = Math.max(2.5, hfSize * 0.088);
                            var dotDy = hfSize * 0.175;
                            ctx.save();
                            ctx.globalCompositeOperation = "source-over";
                            ctx.fillStyle = cLight;
                            ctx.beginPath();
                            ctx.arc(cx, cy - dotDy, dotR, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.fillStyle = cDark;
                            ctx.beginPath();
                            ctx.arc(cx, cy + dotDy, dotR, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.restore();

                            drawSculptDigit(d2, x2, cy, cLight, 0);
                            drawSculptDigit(d3, x3, cy, cDark, hCutW);
                        }
                    }
                }
            }

            // Optional Material You tonal Date + AM/PM pill
            Rectangle {
                visible: clockRoot.showDate || (!clockRoot.use24h && clockRoot.ampmText !== "")
                anchors.horizontalCenter: parent.horizontalCenter
                width: matPillRow.implicitWidth + Math.round(20 * clockRoot.s)
                height: Math.max(14, Math.round(26 * clockRoot.s))
                radius: Config.m3PillRadius(height)
                color: Qt.alpha(clockRoot.matDark, 0.92)

                Row {
                    id: matPillRow
                    anchors.centerIn: parent
                    spacing: Math.round(6 * clockRoot.s)

                    Text {
                        visible: clockRoot.showDate
                        text: clockRoot.weekdayShort + " · " + clockRoot.monthShort + " " + clockRoot.dayNumText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(6, Math.round(11.5 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9 * clockRoot.s
                        color: clockRoot.matLight
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        visible: clockRoot.showDate && !clockRoot.use24h && clockRoot.ampmText !== ""
                        width: Math.max(2, Math.round(3.5 * clockRoot.s))
                        height: width
                        radius: width / 2
                        color: Qt.alpha(clockRoot.matLight, 0.55)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: !clockRoot.use24h && clockRoot.ampmText !== ""
                        text: clockRoot.ampmText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(6, Math.round(11 * clockRoot.s))
                        font.weight: Font.Black
                        color: clockRoot.matLight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 3: PAPER — Retro tactile flip-clock tiles + tear-off calendar card
    // =========================================================================
    component PaperFlipTile: Item {
        id: tileRoot
        property string digits: "00"
        property real tileScale: clockRoot.s

        readonly property real tileW: Math.max(24, Math.round(112 * tileScale))
        readonly property real tileH: Math.max(24, Math.round(108 * tileScale))
        readonly property real r: Math.max(6, Math.round(22 * tileScale))
        readonly property real borderW: Math.max(1.5, Math.round(2.5 * tileScale))
        readonly property real depthH: Math.max(2, Math.round(4 * tileScale))

        implicitWidth: tileW
        implicitHeight: tileH + depthH
        width: implicitWidth
        height: implicitHeight

        // 3D bottom lip / tactile drop shadow base
        Rectangle {
            x: 0
            y: tileRoot.depthH
            width: tileRoot.tileW
            height: tileRoot.tileH
            radius: tileRoot.r
            color: clockRoot.paperFrame
        }

        // Main paper tile body (two-tone upper/lower flap halves)
        Rectangle {
            id: tileBody
            x: 0
            y: 0
            width: tileRoot.tileW
            height: tileRoot.tileH
            radius: tileRoot.r
            color: clockRoot.paperFaceTop
            border.width: tileRoot.borderW
            border.color: clockRoot.paperFrame
            clip: true

            // Slightly warmer lower flip half
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: tileRoot.borderW
                anchors.rightMargin: tileRoot.borderW
                anchors.bottomMargin: tileRoot.borderW
                height: (parent.height - tileRoot.borderW * 2) * 0.5
                bottomLeftRadius: Math.max(0, tileRoot.r - tileRoot.borderW)
                bottomRightRadius: Math.max(0, tileRoot.r - tileRoot.borderW)
                color: clockRoot.paperFaceBottom
            }

            // Center mechanical flip crease line
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: tileRoot.borderW
                anchors.rightMargin: tileRoot.borderW
                anchors.verticalCenter: parent.verticalCenter
                height: Math.max(1, Math.round(1.4 * tileRoot.tileScale))
                color: Qt.rgba(0, 0, 0, 0.22)
                z: 2
            }

            // Left & right hinge pin dots
            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: Math.max(3, Math.round(6 * tileRoot.tileScale))
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(3, Math.round(4.5 * tileRoot.tileScale))
                height: width
                radius: width / 2
                color: clockRoot.paperInk
                z: 3
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: Math.max(3, Math.round(6 * tileRoot.tileScale))
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(3, Math.round(4.5 * tileRoot.tileScale))
                height: width
                radius: width / 2
                color: clockRoot.paperInk
                z: 3
            }

            // Crisp tabular flip-clock numerals (with dotted 0 via JetBrainsMono)
            Text {
                anchors.centerIn: parent
                text: tileRoot.digits
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(12, Math.round(56 * tileRoot.tileScale))
                font.weight: Font.Bold
                font.letterSpacing: -1.5 * tileRoot.tileScale
                color: clockRoot.paperInk
                z: 4
            }
        }
    }

    component PaperCalendarTile: Item {
        id: calRoot
        property real tileScale: clockRoot.s
        property real cardW: Math.max(24, Math.round(92 * tileScale))
        property real cardH: Math.max(24, Math.round(108 * tileScale))

        readonly property real r: Math.max(6, Math.round(20 * tileScale))
        readonly property real borderW: Math.max(1.5, Math.round(2.5 * tileScale))
        readonly property real depthH: Math.max(2, Math.round(4 * tileScale))

        implicitWidth: cardW
        implicitHeight: cardH + depthH
        width: implicitWidth
        height: implicitHeight

        // 3D bottom lip base
        Rectangle {
            x: 0
            y: calRoot.depthH
            width: calRoot.cardW
            height: calRoot.cardH
            radius: calRoot.r
            color: clockRoot.paperFrame
        }

        // Main calendar card
        Rectangle {
            x: 0
            y: 0
            width: calRoot.cardW
            height: calRoot.cardH
            radius: calRoot.r
            color: clockRoot.paperCalBody
            border.width: calRoot.borderW
            border.color: clockRoot.paperFrame
            clip: true

            // Accent tear-off weekday header strip
            Rectangle {
                id: calHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: calRoot.borderW
                anchors.leftMargin: calRoot.borderW
                anchors.rightMargin: calRoot.borderW
                height: Math.round((parent.height - calRoot.borderW * 2) * 0.31)
                topLeftRadius: Math.max(0, calRoot.r - calRoot.borderW)
                topRightRadius: Math.max(0, calRoot.r - calRoot.borderW)
                color: clockRoot.inkAccent

                // Left & right tear-off pin holes
                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: Math.max(4, Math.round(8 * calRoot.tileScale))
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(3, Math.round(4.5 * calRoot.tileScale))
                    height: width
                    radius: width / 2
                    color: clockRoot.paperFrame
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: Math.max(4, Math.round(8 * calRoot.tileScale))
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(3, Math.round(4.5 * calRoot.tileScale))
                    height: width
                    radius: width / 2
                    color: clockRoot.paperFrame
                }

                Text {
                    anchors.centerIn: parent
                    text: clockRoot.weekdayShort
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(6, Math.round(13 * calRoot.tileScale))
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8 * calRoot.tileScale
                    color: Colors.cfg.on_primary
                }
            }

            // Hairline separator beneath header
            Rectangle {
                anchors.top: calHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.max(1, Math.round(1.5 * calRoot.tileScale))
                color: clockRoot.paperFrame
            }

            // Day number + Month stacked inside dark lower body
            Column {
                anchors.top: calHeader.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: Math.round(5 * calRoot.tileScale)
                spacing: Math.round(1 * calRoot.tileScale)

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: clockRoot.dayNumText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(10, Math.round(31 * calRoot.tileScale))
                    font.weight: Font.Bold
                    color: "#f5f4f0"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: clockRoot.monthShort
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(6, Math.round(12 * calRoot.tileScale))
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.0 * calRoot.tileScale
                    color: Qt.rgba(0.95, 0.94, 0.90, 0.72)
                }
            }
        }
    }

    component PaperFormatPill: Rectangle {
        id: fmtPill
        property real tileScale: clockRoot.s
        implicitWidth: fmtLbl.implicitWidth + Math.round(18 * tileScale)
        implicitHeight: Math.max(12, Math.round(18 * tileScale))
        width: implicitWidth
        height: implicitHeight
        radius: height / 2
        color: Qt.alpha(clockRoot.paperCalBody, 0.94)
        border.width: Math.max(1, Math.round(1.5 * tileScale))
        border.color: Qt.alpha(Colors.cfg.outline, 0.45)

        Text {
            id: fmtLbl
            anchors.centerIn: parent
            text: clockRoot.use24h ? "24H" : (clockRoot.ampmText || "12H")
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: Math.max(5, Math.round(10 * fmtPill.tileScale))
            font.weight: Font.Bold
            font.letterSpacing: 0.6 * fmtPill.tileScale
            color: "#f5f4f0"
        }
    }

    Item {
        id: paperView
        visible: clockRoot.clockStyle === "paper"
        anchors.fill: parent

        // Horizontal Paper: [HH Tile] : [MM Tile]   [Calendar Tile + Format Pill]
        Column {
            visible: !clockRoot.isVertical
            anchors.centerIn: parent
            spacing: Math.round(6 * clockRoot.s)

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(10 * clockRoot.s)

                PaperFlipTile {
                    digits: clockRoot.hoursText
                    anchors.top: parent.top
                }

                // Colon dots between Hour and Minute tiles
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: Math.round(-2 * clockRoot.s)
                    spacing: Math.round(20 * clockRoot.s)

                    Rectangle {
                        width: Math.max(4, Math.round(7 * clockRoot.s))
                        height: width
                        radius: width / 2
                        color: Qt.alpha(clockRoot.inkAccent, 0.72)
                    }

                    Rectangle {
                        width: Math.max(4, Math.round(7 * clockRoot.s))
                        height: width
                        radius: width / 2
                        color: Qt.alpha(clockRoot.inkAccent, 0.72)
                    }
                }

                PaperFlipTile {
                    digits: clockRoot.minutesText
                    anchors.top: parent.top
                }

                // Optional tear-off Calendar card + 24H/AM/PM pill below it (matching reference)
                Column {
                    visible: clockRoot.showDate
                    anchors.top: parent.top
                    spacing: Math.round(6 * clockRoot.s)

                    PaperCalendarTile {
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    PaperFormatPill {
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }

            // When showDate is OFF, place the compact format pill cleanly centered below the tiles
            PaperFormatPill {
                visible: !clockRoot.showDate
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }

        // Vertical Paper: [HH Tile] stacked over [MM Tile] (+ [Calendar Tile] below when showDate)
        Column {
            visible: clockRoot.isVertical
            anchors.centerIn: parent
            spacing: Math.round(8 * clockRoot.s)

            PaperFlipTile {
                digits: clockRoot.hoursText
                anchors.horizontalCenter: parent.horizontalCenter
            }

            PaperFlipTile {
                digits: clockRoot.minutesText
                anchors.horizontalCenter: parent.horizontalCenter
            }

            PaperCalendarTile {
                visible: clockRoot.showDate
                cardW: Math.max(24, Math.round(112 * clockRoot.s))
                cardH: Math.max(24, Math.round(92 * clockRoot.s))
                anchors.horizontalCenter: parent.horizontalCenter
            }

            PaperFormatPill {
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    // =========================================================================
    // STYLE 4: ANALOG — Clean borderless classic analog dial with 1–12 numerals
    // =========================================================================
    Item {
        id: analogView
        visible: clockRoot.clockStyle === "analog"
        anchors.fill: parent

        readonly property string titleDateStr: {
            var wd = clockRoot.weekdayShort;
            if (wd.length > 1)
                wd = wd.charAt(0) + wd.substring(1).toLowerCase();
            return wd + ", " + clockRoot.monthLong + " " + clockRoot.dayNumText;
        }

        GridLayout {
            anchors.centerIn: parent
            columns: (!clockRoot.isVertical && clockRoot.showDate) ? 2 : 1
            rowSpacing: Math.round(10 * clockRoot.s)
            columnSpacing: Math.round(16 * clockRoot.s)

            // Vertical mode places date cleanly ABOVE the dial (matching reference)
            Item {
                visible: clockRoot.isVertical && clockRoot.showDate
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: anTopDateShadow.implicitWidth
                implicitHeight: anTopDateShadow.implicitHeight

                Text {
                    id: anTopDateShadow
                    x: Math.max(1, Math.round(1.5 * clockRoot.s))
                    y: Math.max(1, Math.round(2 * clockRoot.s))
                    text: analogView.titleDateStr
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(8, Math.round(20 * clockRoot.s))
                    font.weight: Font.Bold
                    color: clockRoot.shadowTint
                }

                Text {
                    text: anTopDateShadow.text
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(8, Math.round(20 * clockRoot.s))
                    font.weight: Font.Bold
                    color: clockRoot.inkPrimary
                }
            }

            // Borderless classic analog dial
            Item {
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                implicitWidth: Math.max(24, Math.round((clockRoot.showDate && !clockRoot.isVertical ? 196 : 206) * clockRoot.s))
                implicitHeight: implicitWidth

                Canvas {
                    id: analogCanvas
                    anchors.fill: parent
                    antialiasing: true
                    smooth: true
                    renderTarget: Canvas.Image
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 4 || height <= 4)
                            return;
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        var cx = width * 0.5;
                        var cy = height * 0.5;
                        var r = Math.min(cx, cy) * 0.94;
                        var sc = clockRoot.s;

                        var inkStr = clockRoot.inkPrimary.toString();
                        var accStr = clockRoot.inkAccent.toString();
                        var shStr = "rgba(0,0,0,0.38)";

                        // 1..12 numerals arranged in a clean borderless circle
                        var numSize = Math.max(7, Math.round(r * 0.255));
                        ctx.font = "700 " + numSize + "px 'Google Sans', sans-serif";
                        ctx.textAlign = "center";
                        ctx.textBaseline = "middle";
                        var numR = r * 0.80;

                        for (var n = 1; n <= 12; n++) {
                            var ang = (n * 30 - 90) * Math.PI / 180.0;
                            var nx = cx + Math.cos(ang) * numR;
                            var ny = cy + Math.sin(ang) * numR;
                            ctx.fillStyle = shStr;
                            ctx.fillText(String(n), nx + Math.max(0.8, 1.4 * sc), ny + Math.max(1, 2 * sc));
                            ctx.fillStyle = inkStr;
                            ctx.fillText(String(n), nx, ny);
                        }

                        function drawHand(deg, len, tailLen, lineW, col) {
                            var rad = (deg - 90) * Math.PI / 180.0;
                            var x1 = cx - Math.cos(rad) * tailLen;
                            var y1 = cy - Math.sin(rad) * tailLen;
                            var x2 = cx + Math.cos(rad) * len;
                            var y2 = cy + Math.sin(rad) * len;

                            ctx.lineCap = "round";
                            ctx.lineWidth = lineW;

                            // Subtle shadow
                            ctx.strokeStyle = shStr;
                            ctx.beginPath();
                            ctx.moveTo(x1 + Math.max(0.8, 1.2 * sc), y1 + Math.max(1, 2 * sc));
                            ctx.lineTo(x2 + Math.max(0.8, 1.2 * sc), y2 + Math.max(1, 2 * sc));
                            ctx.stroke();

                            // Crisp hand
                            ctx.strokeStyle = col;
                            ctx.beginPath();
                            ctx.moveTo(x1, y1);
                            ctx.lineTo(x2, y2);
                            ctx.stroke();
                        }

                        // Hour hand (rounded pill)
                        drawHand(clockRoot.hourAngleDeg, r * 0.44, 0, Math.max(2.5, r * 0.072), inkStr);
                        // Minute hand (longer rounded pill)
                        drawHand(clockRoot.minuteAngleDeg, r * 0.64, 0, Math.max(2.2, r * 0.062), inkStr);
                        // Thin second hand with counterbalance tail
                        drawHand(clockRoot.secondAngleDeg, r * 0.66, r * 0.14, Math.max(1.2, r * 0.020), accStr);

                        // Center hub pin
                        ctx.fillStyle = inkStr;
                        ctx.beginPath();
                        ctx.arc(cx, cy, Math.max(2.5, r * 0.048), 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }

            // Horizontal mode places bold editorial date on the right of the dial
            Column {
                visible: !clockRoot.isVertical && clockRoot.showDate
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(3 * clockRoot.s)

                Item {
                    width: anSideWdShadow.implicitWidth
                    height: anSideWdShadow.implicitHeight
                    Text {
                        id: anSideWdShadow
                        x: Math.max(1, Math.round(1.5 * clockRoot.s))
                        y: Math.max(1, Math.round(2 * clockRoot.s))
                        text: clockRoot.weekdayLong
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(8, Math.round(22 * clockRoot.s))
                        font.weight: Font.Bold
                        color: clockRoot.shadowTint
                    }
                    Text {
                        text: anSideWdShadow.text
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(8, Math.round(22 * clockRoot.s))
                        font.weight: Font.Bold
                        color: clockRoot.inkPrimary
                    }
                }

                Item {
                    width: anSideDateShadow.implicitWidth
                    height: anSideDateShadow.implicitHeight
                    Text {
                        id: anSideDateShadow
                        x: Math.max(1, Math.round(1.5 * clockRoot.s))
                        y: Math.max(1, Math.round(2 * clockRoot.s))
                        text: clockRoot.monthLong + " " + clockRoot.dayNumText
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(7, Math.round(16 * clockRoot.s))
                        font.weight: Font.Medium
                        color: clockRoot.shadowTint
                    }
                    Text {
                        text: anSideDateShadow.text
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(7, Math.round(16 * clockRoot.s))
                        font.weight: Font.Medium
                        color: Qt.alpha(clockRoot.inkAccent, 0.96)
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 5: BLOSSOM — Organic 12-lobe Material You scalloped analog dial
    // =========================================================================
    Item {
        id: blossomView
        visible: clockRoot.clockStyle === "blossom"
        anchors.fill: parent

        GridLayout {
            anchors.centerIn: parent
            columns: (!clockRoot.isVertical && clockRoot.showDate) ? 2 : 1
            rowSpacing: Math.round(8 * clockRoot.s)
            columnSpacing: Math.round(16 * clockRoot.s)

            Item {
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                implicitWidth: Math.max(28, Math.round((clockRoot.showDate && !clockRoot.isVertical ? 202 : 212) * clockRoot.s))
                implicitHeight: implicitWidth

                Canvas {
                    id: blossomCanvas
                    anchors.fill: parent
                    antialiasing: true
                    smooth: true
                    renderTarget: Canvas.Image
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                    layer.smooth: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Qt.rgba(0, 0, 0, 0.34)
                        shadowBlur: 0.42
                        shadowVerticalOffset: Math.max(1, Math.round(4 * clockRoot.s))
                    }

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 4 || height <= 4)
                            return;
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        var cx = width * 0.5;
                        var cy = height * 0.5;
                        var baseR = Math.min(cx, cy) * 0.87;
                        var amp = baseR * 0.072;
                        var lobes = 12;
                        var steps = 180;

                        // Sculptural 12-lobe Material You scalloped flower silhouette
                        ctx.beginPath();
                        for (var i = 0; i <= steps; i++) {
                            var theta = (i / steps) * Math.PI * 2.0;
                            var rad = baseR + amp * Math.cos(lobes * theta);
                            var px = cx + Math.cos(theta) * rad;
                            var py = cy + Math.sin(theta) * rad;
                            if (i === 0) ctx.moveTo(px, py);
                            else ctx.lineTo(px, py);
                        }
                        ctx.closePath();
                        ctx.fillStyle = clockRoot.matDark.toString();
                        ctx.fill();

                        // Subtle inner tonal highlight ring
                        ctx.strokeStyle = Qt.alpha(clockRoot.matLight, 0.16).toString();
                        ctx.lineWidth = Math.max(1, baseR * 0.018);
                        ctx.stroke();

                        // Minimalist hour markers (4 cardinal pills + subtle dots)
                        var tickR = baseR * 0.77;
                        for (var h = 0; h < 12; h++) {
                            var a = (h * 30 - 90) * Math.PI / 180.0;
                            var isCard = (h % 3 === 0);
                            if (isCard) {
                                var x1 = cx + Math.cos(a) * (tickR - baseR * 0.045);
                                var y1 = cy + Math.sin(a) * (tickR - baseR * 0.045);
                                var x2 = cx + Math.cos(a) * (tickR + baseR * 0.045);
                                var y2 = cy + Math.sin(a) * (tickR + baseR * 0.045);
                                ctx.strokeStyle = Qt.alpha(clockRoot.matLight, 0.55).toString();
                                ctx.lineWidth = Math.max(2, baseR * 0.042);
                                ctx.lineCap = "round";
                                ctx.beginPath();
                                ctx.moveTo(x1, y1);
                                ctx.lineTo(x2, y2);
                                ctx.stroke();
                            } else {
                                ctx.fillStyle = Qt.alpha(clockRoot.matLight, 0.28).toString();
                                ctx.beginPath();
                                ctx.arc(cx + Math.cos(a) * tickR, cy + Math.sin(a) * tickR, Math.max(1.5, baseR * 0.022), 0, Math.PI * 2);
                                ctx.fill();
                            }
                        }

                        function drawPillHand(deg, len, lineW, col) {
                            var rad = (deg - 90) * Math.PI / 180.0;
                            ctx.strokeStyle = col;
                            ctx.lineWidth = lineW;
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.moveTo(cx, cy);
                            ctx.lineTo(cx + Math.cos(rad) * len, cy + Math.sin(rad) * len);
                            ctx.stroke();
                        }

                        // Expressive chunky Material You pill hands
                        drawPillHand(clockRoot.hourAngleDeg, baseR * 0.44, Math.max(4, baseR * 0.135), clockRoot.matLight.toString());
                        drawPillHand(clockRoot.minuteAngleDeg, baseR * 0.64, Math.max(3, baseR * 0.095), clockRoot.inkAccent.toString());

                        // Orbiting circular second bead
                        var secRad = (clockRoot.secondAngleDeg - 90) * Math.PI / 180.0;
                        var secDist = baseR * 0.77;
                        ctx.fillStyle = clockRoot.matLight.toString();
                        ctx.beginPath();
                        ctx.arc(cx + Math.cos(secRad) * secDist, cy + Math.sin(secRad) * secDist, Math.max(3, baseR * 0.062), 0, Math.PI * 2);
                        ctx.fill();

                        // Center pivot dot
                        ctx.fillStyle = clockRoot.matDark.toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, Math.max(2.5, baseR * 0.045), 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }

            // Optional Material You tonal Date chip/block
            Rectangle {
                visible: clockRoot.isVertical && clockRoot.showDate
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: blDateRow.implicitWidth + Math.round(20 * clockRoot.s)
                implicitHeight: Math.max(14, Math.round(26 * clockRoot.s))
                radius: Config.m3PillRadius(implicitHeight)
                color: Qt.alpha(clockRoot.matDark, 0.94)

                Row {
                    id: blDateRow
                    anchors.centerIn: parent
                    spacing: Math.round(6 * clockRoot.s)

                    Text {
                        text: clockRoot.weekdayShort + " · " + clockRoot.monthShort + " " + clockRoot.dayNumText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(6, Math.round(11.5 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9 * clockRoot.s
                        color: clockRoot.matLight
                    }
                }
            }

            Column {
                visible: !clockRoot.isVertical && clockRoot.showDate
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(6 * clockRoot.s)

                Rectangle {
                    width: blWdLbl.implicitWidth + Math.round(16 * clockRoot.s)
                    height: Math.max(14, Math.round(24 * clockRoot.s))
                    radius: Config.m3PillRadius(height)
                    color: clockRoot.matDark

                    Text {
                        id: blWdLbl
                        anchors.centerIn: parent
                        text: clockRoot.weekdayShort
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(6, Math.round(11.5 * clockRoot.s))
                        font.weight: Font.Black
                        font.letterSpacing: 1.1 * clockRoot.s
                        color: clockRoot.matLight
                    }
                }

                Item {
                    width: blSideDateShadow.implicitWidth
                    height: blSideDateShadow.implicitHeight
                    Text {
                        id: blSideDateShadow
                        x: Math.max(1, Math.round(1.5 * clockRoot.s))
                        y: Math.max(1, Math.round(2 * clockRoot.s))
                        text: clockRoot.monthLong + " " + clockRoot.dayNumText
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(8, Math.round(18 * clockRoot.s))
                        font.weight: Font.DemiBold
                        color: clockRoot.shadowTint
                    }
                    Text {
                        text: blSideDateShadow.text
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(8, Math.round(18 * clockRoot.s))
                        font.weight: Font.DemiBold
                        color: clockRoot.inkPrimary
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 6: DOT MATRIX — Retro Nothing-style circular LED dot-matrix numerals
    // =========================================================================
    Item {
        id: dotMatrixView
        visible: clockRoot.clockStyle === "dotmatrix"
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            spacing: Math.round(8 * clockRoot.s)

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(24, Math.round((clockRoot.isVertical ? 186 : 344) * clockRoot.s))
                height: Math.max(24, Math.round((clockRoot.isVertical ? 208 : 92) * clockRoot.s))

                Canvas {
                    id: dotMatrixCanvas
                    anchors.fill: parent
                    antialiasing: true
                    smooth: true
                    renderTarget: Canvas.Image
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 4 || height <= 4)
                            return;
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        // Crisp 5x7 dot-matrix glyphs for digits 0-9
                        var GLYPHS = {
                            "0": ["01110","10001","10011","10101","11001","10001","01110"],
                            "1": ["00100","01100","00100","00100","00100","00100","01110"],
                            "2": ["01110","10001","00001","00110","01000","10000","11111"],
                            "3": ["01110","10001","00001","00110","00001","10001","01110"],
                            "4": ["00010","00110","01010","10010","11111","00010","00010"],
                            "5": ["11111","10000","11110","00001","00001","10001","01110"],
                            "6": ["01110","10000","11110","10001","10001","10001","01110"],
                            "7": ["11111","00001","00010","00100","01000","01000","01000"],
                            "8": ["01110","10001","10001","01110","10001","10001","01110"],
                            "9": ["01110","10001","10001","01111","00001","00010","01100"]
                        };

                        var d0 = clockRoot.hoursText.charAt(0) || "0";
                        var d1 = clockRoot.hoursText.charAt(1) || "0";
                        var d2 = clockRoot.minutesText.charAt(0) || "0";
                        var d3 = clockRoot.minutesText.charAt(1) || "0";

                        var colHr = clockRoot.inkPrimary.toString();
                        var colMin = clockRoot.inkAccent.toString();
                        var colOff = Qt.alpha(clockRoot.inkPrimary, 0.11).toString();
                        var colSh = "rgba(0,0,0,0.34)";

                        function drawGlyph(ch, startX, startY, step, dotR, onCol) {
                            var rows = GLYPHS[ch] || GLYPHS["0"];
                            for (var r = 0; r < 7; r++) {
                                var line = rows[r];
                                for (var c = 0; c < 5; c++) {
                                    var px = startX + c * step + step * 0.5;
                                    var py = startY + r * step + step * 0.5;
                                    if (line.charAt(c) === "1") {
                                        ctx.fillStyle = colSh;
                                        ctx.beginPath();
                                        ctx.arc(px + 1, py + 1.5, dotR, 0, Math.PI * 2);
                                        ctx.fill();
                                        ctx.fillStyle = onCol;
                                    } else {
                                        ctx.fillStyle = colOff;
                                    }
                                    ctx.beginPath();
                                    ctx.arc(px, py, dotR, 0, Math.PI * 2);
                                    ctx.fill();
                                }
                            }
                        }

                        if (!clockRoot.isVertical) {
                            // 5 + 1 + 5 + 1 + 1(colon) + 1 + 5 + 1 + 5 = 25 cols x 7 rows
                            var totalCols = 25;
                            var totalRows = 7;
                            var step = Math.min(width / totalCols, height / totalRows);
                            var dotR = step * 0.37;
                            var ox = (width - totalCols * step) * 0.5;
                            var oy = (height - totalRows * step) * 0.5;

                            drawGlyph(d0, ox + 0 * step, oy, step, dotR, colHr);
                            drawGlyph(d1, ox + 6 * step, oy, step, dotR, colHr);

                            // Colon dots at col 12, rows 2 and 4
                            var cxCol = ox + 12 * step + step * 0.5;
                            for (var cr = 0; cr < 7; cr++) {
                                var cyCol = oy + cr * step + step * 0.5;
                                var activeDot = (cr === 2 || cr === 4);
                                ctx.fillStyle = activeDot ? colMin : colOff;
                                ctx.beginPath();
                                ctx.arc(cxCol, cyCol, dotR, 0, Math.PI * 2);
                                ctx.fill();
                            }

                            drawGlyph(d2, ox + 14 * step, oy, step, dotR, colMin);
                            drawGlyph(d3, ox + 20 * step, oy, step, dotR, colMin);
                        } else {
                            // 2x2 stacked dot-matrix: 11 cols x 15 rows (7 + 1 gap + 7)
                            var vCols = 11;
                            var vRows = 15;
                            var vStep = Math.min(width / vCols, height / vRows);
                            var vDotR = vStep * 0.37;
                            var vox = (width - vCols * vStep) * 0.5;
                            var voy = (height - vRows * vStep) * 0.5;

                            drawGlyph(d0, vox + 0 * vStep, voy + 0 * vStep, vStep, vDotR, colHr);
                            drawGlyph(d1, vox + 6 * vStep, voy + 0 * vStep, vStep, vDotR, colHr);
                            drawGlyph(d2, vox + 0 * vStep, voy + 8 * vStep, vStep, vDotR, colMin);
                            drawGlyph(d3, vox + 6 * vStep, voy + 8 * vStep, vStep, vDotR, colMin);
                        }
                    }
                }
            }

            // Optional crisp tracked mono date & AM/PM strip
            Row {
                visible: clockRoot.showDate || (!clockRoot.use24h && clockRoot.ampmText !== "")
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(8 * clockRoot.s)

                Item {
                    visible: clockRoot.showDate
                    width: dmDateShadow.implicitWidth
                    height: dmDateShadow.implicitHeight
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: dmDateShadow
                        x: Math.max(1, Math.round(1.2 * clockRoot.s))
                        y: Math.max(1, Math.round(1.5 * clockRoot.s))
                        text: clockRoot.weekdayShort + " · " + clockRoot.monthShort + " " + clockRoot.dayNumText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(13 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: 1.6 * clockRoot.s
                        color: clockRoot.shadowTint
                    }
                    Text {
                        text: dmDateShadow.text
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(13 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: 1.6 * clockRoot.s
                        color: Qt.alpha(clockRoot.inkPrimary, 0.92)
                    }
                }

                Rectangle {
                    visible: !clockRoot.use24h && clockRoot.ampmText !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: dmAmpm.implicitWidth + Math.round(10 * clockRoot.s)
                    height: dmAmpm.implicitHeight + Math.round(4 * clockRoot.s)
                    radius: Config.m3PillRadius(height)
                    color: Qt.alpha(Colors.m3SecondaryContainer, 0.85)

                    Text {
                        id: dmAmpm
                        anchors.centerIn: parent
                        text: clockRoot.ampmText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(6, Math.round(10 * clockRoot.s))
                        font.weight: Font.Bold
                        color: clockRoot.inkMuted
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 7: OUTLINE — Hollow editorial outlined display digits
    // =========================================================================
    Item {
        id: outlineView
        visible: clockRoot.clockStyle === "outline"
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            spacing: Math.round(4 * clockRoot.s)

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(24, Math.round((clockRoot.isVertical ? 194 : 332) * clockRoot.s))
                height: Math.max(24, Math.round((clockRoot.isVertical ? 206 : 98) * clockRoot.s))

                Canvas {
                    id: outlineCanvas
                    anchors.fill: parent
                    antialiasing: true
                    smooth: true
                    renderTarget: Canvas.Image
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 4 || height <= 4)
                            return;
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        var hrStr = clockRoot.hoursText;
                        var minStr = clockRoot.minutesText;
                        var strokeHr = clockRoot.inkPrimary.toString();
                        var strokeMin = clockRoot.inkAccent.toString();
                        var fillHr = Qt.alpha(clockRoot.inkPrimary, 0.11).toString();
                        var fillMin = Qt.alpha(clockRoot.inkAccent, 0.14).toString();
                        var shCol = "rgba(0,0,0,0.34)";

                        ctx.textAlign = "center";
                        ctx.textBaseline = "middle";
                        ctx.lineJoin = "round";
                        ctx.lineCap = "round";

                        function drawHollowText(txt, x, y, strokeC, fillC, lw) {
                            ctx.lineWidth = lw;
                            // Subtle drop shadow
                            ctx.strokeStyle = shCol;
                            ctx.strokeText(txt, x + Math.max(1, 1.8 * clockRoot.s), y + Math.max(1, 2.5 * clockRoot.s));
                            // Soft translucent inner glass tint
                            ctx.fillStyle = fillC;
                            ctx.fillText(txt, x, y);
                            // Crisp hollow outline
                            ctx.strokeStyle = strokeC;
                            ctx.strokeText(txt, x, y);
                        }

                        if (!clockRoot.isVertical) {
                            var fSz = Math.max(14, Math.round(Math.min(height * 0.90, width * 0.305)));
                            ctx.font = "900 " + fSz + "px 'Montserrat', 'Google Sans', sans-serif";
                            var lw = Math.max(1.5, fSz * 0.036);
                            var cy = height * 0.54;
                            var cx = width * 0.5;
                            var offset = fSz * 0.84;

                            drawHollowText(hrStr, cx - offset, cy, strokeHr, fillHr, lw);
                            drawHollowText(":", cx, cy - fSz * 0.04, strokeMin, fillMin, lw * 0.9);
                            drawHollowText(minStr, cx + offset, cy, strokeMin, fillMin, lw);
                        } else {
                            var vfSz = Math.max(14, Math.round(Math.min(width * 0.58, height * 0.52)));
                            ctx.font = "900 " + vfSz + "px 'Montserrat', 'Google Sans', sans-serif";
                            var vlw = Math.max(1.5, vfSz * 0.036);
                            var vcx = width * 0.5;
                            var vcy = height * 0.52;
                            var vdy = vfSz * 0.42;

                            drawHollowText(hrStr, vcx, vcy - vdy, strokeHr, fillHr, vlw);
                            drawHollowText(minStr, vcx, vcy + vdy, strokeMin, fillMin, vlw);
                        }
                    }
                }
            }

            Row {
                visible: clockRoot.showDate || (!clockRoot.use24h && clockRoot.ampmText !== "")
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(8 * clockRoot.s)

                Item {
                    visible: clockRoot.showDate
                    width: outDateShadow.implicitWidth
                    height: outDateShadow.implicitHeight
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: outDateShadow
                        x: Math.max(1, Math.round(1.2 * clockRoot.s))
                        y: Math.max(1, Math.round(1.5 * clockRoot.s))
                        text: clockRoot.weekdayShort + "  ·  " + clockRoot.monthShort + " " + clockRoot.dayNumText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(7, Math.round(12.5 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: 1.8 * clockRoot.s
                        color: clockRoot.shadowTint
                    }
                    Text {
                        text: outDateShadow.text
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(7, Math.round(12.5 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: 1.8 * clockRoot.s
                        color: Qt.alpha(clockRoot.inkPrimary, 0.94)
                    }
                }

                Rectangle {
                    visible: !clockRoot.use24h && clockRoot.ampmText !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: outAmpm.implicitWidth + Math.round(10 * clockRoot.s)
                    height: outAmpm.implicitHeight + Math.round(4 * clockRoot.s)
                    radius: Config.m3PillRadius(height)
                    color: "transparent"
                    border.width: Math.max(1, Math.round(1.4 * clockRoot.s))
                    border.color: clockRoot.inkAccent

                    Text {
                        id: outAmpm
                        anchors.centerIn: parent
                        text: clockRoot.ampmText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(6, Math.round(10 * clockRoot.s))
                        font.weight: Font.Bold
                        color: clockRoot.inkAccent
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 8: ORBITAL — Circular seconds progress ring + centered digital time
    // =========================================================================
    Item {
        id: orbitalView
        visible: clockRoot.clockStyle === "orbital"
        anchors.fill: parent

        GridLayout {
            anchors.centerIn: parent
            columns: (!clockRoot.isVertical && clockRoot.showDate) ? 2 : 1
            rowSpacing: Math.round(8 * clockRoot.s)
            columnSpacing: Math.round(16 * clockRoot.s)

            Item {
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                implicitWidth: Math.max(30, Math.round((clockRoot.showDate && !clockRoot.isVertical ? 196 : 206) * clockRoot.s))
                implicitHeight: implicitWidth

                Canvas {
                    id: orbitalCanvas
                    anchors.fill: parent
                    antialiasing: true
                    smooth: true
                    renderTarget: Canvas.Image
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 4 || height <= 4)
                            return;
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        var cx = width * 0.5;
                        var cy = height * 0.5;
                        var r = Math.min(cx, cy) * 0.86;
                        var trackW = Math.max(2, r * 0.055);
                        var startA = -Math.PI * 0.5;
                        var frac = Math.max(0.01, clockRoot.currentSeconds / 60.0);
                        var endA = startA + frac * Math.PI * 2.0;

                        // Subtle translucent inner dial fill
                        ctx.fillStyle = Qt.alpha(Colors.m3SurfaceContainerLowest, 0.36).toString();
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.fill();

                        // Track ring
                        ctx.strokeStyle = Qt.alpha(clockRoot.inkPrimary, 0.18).toString();
                        ctx.lineWidth = trackW;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.stroke();

                        // 12 subtle perimeter ticks
                        for (var t = 0; t < 12; t++) {
                            var ta = (t * 30 - 90) * Math.PI / 180.0;
                            var tr1 = r - trackW * 1.4;
                            var tr2 = r - trackW * 2.3;
                            ctx.strokeStyle = Qt.alpha(clockRoot.inkPrimary, t % 3 === 0 ? 0.38 : 0.18).toString();
                            ctx.lineWidth = Math.max(1, trackW * 0.35);
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.moveTo(cx + Math.cos(ta) * tr1, cy + Math.sin(ta) * tr1);
                            ctx.lineTo(cx + Math.cos(ta) * tr2, cy + Math.sin(ta) * tr2);
                            ctx.stroke();
                        }

                        // Active seconds arc in primary color
                        ctx.strokeStyle = clockRoot.inkAccent.toString();
                        ctx.lineWidth = trackW * 1.15;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, startA, endA, false);
                        ctx.stroke();

                        // Glowing orbiting bead at current second
                        var bx = cx + Math.cos(endA) * r;
                        var by = cy + Math.sin(endA) * r;
                        ctx.fillStyle = Qt.alpha(clockRoot.inkAccent, 0.35).toString();
                        ctx.beginPath();
                        ctx.arc(bx, by, trackW * 1.9, 0, Math.PI * 2);
                        ctx.fill();

                        ctx.fillStyle = clockRoot.inkPrimary.toString();
                        ctx.beginPath();
                        ctx.arc(bx, by, trackW * 0.95, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }

                // Centered digital time inside the orbital ring
                Column {
                    anchors.centerIn: parent
                    spacing: Math.round(clockRoot.isVertical ? -6 * clockRoot.s : 2 * clockRoot.s)

                    // Horizontal inside ring: HH:MM
                    Text {
                        visible: !clockRoot.isVertical
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clockRoot.hoursText + ":" + clockRoot.minutesText
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(10, Math.round(44 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: -1.0 * clockRoot.s
                        color: clockRoot.inkPrimary
                    }

                    // Vertical inside ring: stacked HH over MM
                    Text {
                        visible: clockRoot.isVertical
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clockRoot.hoursText
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(10, Math.round(48 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: -1.5 * clockRoot.s
                        color: clockRoot.inkPrimary
                    }

                    Text {
                        visible: clockRoot.isVertical
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clockRoot.minutesText
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(10, Math.round(48 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: -1.5 * clockRoot.s
                        color: clockRoot.inkAccent
                    }

                    // Seconds or AM/PM subtle subtitle inside ring
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clockRoot.use24h
                            ? (":" + (clockRoot.currentSeconds < 10 ? "0" : "") + clockRoot.currentSeconds)
                            : clockRoot.ampmText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(6, Math.round(12 * clockRoot.s))
                        font.weight: Font.Bold
                        font.letterSpacing: 1.0 * clockRoot.s
                        color: Qt.alpha(clockRoot.inkAccent, 0.92)
                        topPadding: clockRoot.isVertical ? Math.round(6 * clockRoot.s) : 0
                    }
                }
            }

            // Optional Date below (vertical) or right (horizontal)
            Item {
                visible: clockRoot.isVertical && clockRoot.showDate
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: orbVDateShadow.implicitWidth
                implicitHeight: orbVDateShadow.implicitHeight

                Text {
                    id: orbVDateShadow
                    x: Math.max(1, Math.round(1.2 * clockRoot.s))
                    y: Math.max(1, Math.round(1.5 * clockRoot.s))
                    text: clockRoot.weekdayShort + " · " + clockRoot.monthShort + " " + clockRoot.dayNumText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(7, Math.round(14 * clockRoot.s))
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.8 * clockRoot.s
                    color: clockRoot.shadowTint
                }
                Text {
                    text: orbVDateShadow.text
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(7, Math.round(14 * clockRoot.s))
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.8 * clockRoot.s
                    color: clockRoot.inkPrimary
                }
            }

            Column {
                visible: !clockRoot.isVertical && clockRoot.showDate
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(3 * clockRoot.s)

                Item {
                    width: orbSideWdShadow.implicitWidth
                    height: orbSideWdShadow.implicitHeight
                    Text {
                        id: orbSideWdShadow
                        x: Math.max(1, Math.round(1.5 * clockRoot.s))
                        y: Math.max(1, Math.round(2 * clockRoot.s))
                        text: clockRoot.weekdayLong
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(8, Math.round(21 * clockRoot.s))
                        font.weight: Font.Bold
                        color: clockRoot.shadowTint
                    }
                    Text {
                        text: orbSideWdShadow.text
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(8, Math.round(21 * clockRoot.s))
                        font.weight: Font.Bold
                        color: clockRoot.inkPrimary
                    }
                }

                Item {
                    width: orbSideDateShadow.implicitWidth
                    height: orbSideDateShadow.implicitHeight
                    Text {
                        id: orbSideDateShadow
                        x: Math.max(1, Math.round(1.5 * clockRoot.s))
                        y: Math.max(1, Math.round(2 * clockRoot.s))
                        text: clockRoot.monthLong + " " + clockRoot.dayNumText
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(7, Math.round(15 * clockRoot.s))
                        font.weight: Font.Medium
                        color: clockRoot.shadowTint
                    }
                    Text {
                        text: orbSideDateShadow.text
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(7, Math.round(15 * clockRoot.s))
                        font.weight: Font.Medium
                        color: clockRoot.inkAccent
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 9: PIXEL ART — 8-bit chunky square-pixel arcade numerals
    // =========================================================================
    Item {
        id: pixelArtView
        visible: clockRoot.clockStyle === "pixelart"
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            spacing: Math.max(4, Math.round(8 * clockRoot.s))

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(24, Math.round((clockRoot.isVertical ? 156 : 336) * clockRoot.s))
                height: Math.max(24, Math.round((clockRoot.isVertical ? 196 : 86) * clockRoot.s))

                Canvas {
                    id: pixelArtCanvas
                    anchors.fill: parent
                    antialiasing: false
                    smooth: false
                    renderTarget: Canvas.Image
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()

                    readonly property var glyphs: ({
                        "0": ["01110","10001","10011","10101","11001","10001","01110"],
                        "1": ["00100","01100","00100","00100","00100","00100","01110"],
                        "2": ["01110","10001","00001","00110","01000","10000","11111"],
                        "3": ["11110","00001","00001","01110","00001","00001","11110"],
                        "4": ["00010","00110","01010","10010","11111","00010","00010"],
                        "5": ["11111","10000","11110","00001","00001","10001","01110"],
                        "6": ["01110","10000","11110","10001","10001","10001","01110"],
                        "7": ["11111","00001","00010","00100","01000","01000","01000"],
                        "8": ["01110","10001","10001","01110","10001","10001","01110"],
                        "9": ["01110","10001","10001","01111","00001","00010","01100"]
                    })

                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 4 || height <= 4) return;
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        var hrStr = clockRoot.hoursText;
                        var minStr = clockRoot.minutesText;
                        var colHr = clockRoot.inkPrimary.toString();
                        var colMin = clockRoot.inkAccent.toString();
                        var colSh = "rgba(0,0,0,0.52)";
                        var colHi = "rgba(255,255,255,0.22)";

                        function drawPixDigit(ch, ox, oy, px, fillCol) {
                            var g = glyphs[ch] || glyphs["0"];
                            var step = px;
                            var sz = Math.max(1, Math.floor(px * 0.88));
                            var shOff = Math.max(1, Math.round(px * 0.45));
                            for (var r = 0; r < 7; r++) {
                                var row = g[r];
                                for (var c = 0; c < 5; c++) {
                                    if (row.charAt(c) !== "1") continue;
                                    var x = Math.round(ox + c * step);
                                    var y = Math.round(oy + r * step);
                                    ctx.fillStyle = colSh;
                                    ctx.fillRect(x + shOff, y + shOff, sz, sz);
                                }
                            }
                            for (var r2 = 0; r2 < 7; r2++) {
                                var row2 = g[r2];
                                for (var c2 = 0; c2 < 5; c2++) {
                                    if (row2.charAt(c2) !== "1") continue;
                                    var x2 = Math.round(ox + c2 * step);
                                    var y2 = Math.round(oy + r2 * step);
                                    ctx.fillStyle = fillCol;
                                    ctx.fillRect(x2, y2, sz, sz);
                                    ctx.fillStyle = colHi;
                                    ctx.fillRect(x2, y2, sz, Math.max(1, Math.floor(sz * 0.25)));
                                }
                            }
                        }

                        if (!clockRoot.isVertical) {
                            // 5+1+5+1+2+1+5+1+5 = 26 cols, 7 rows
                            var pxH = Math.max(2, Math.floor(Math.min((width - 4) / 26, (height - 4) / 7.6)));
                            var totalW = 26 * pxH;
                            var ox0 = Math.floor((width - totalW) * 0.5);
                            var oy0 = Math.floor((height - 7 * pxH) * 0.5);

                            drawPixDigit(hrStr.charAt(0), ox0, oy0, pxH, colHr);
                            drawPixDigit(hrStr.charAt(1), ox0 + 6 * pxH, oy0, pxH, colHr);

                            // Stepped square pixel colon
                            var cx = Math.round(ox0 + 12.5 * pxH);
                            var csz = Math.max(2, Math.floor(pxH * 0.88));
                            var csh = Math.max(1, Math.round(pxH * 0.45));
                            var cy1 = Math.round(oy0 + 1.5 * pxH);
                            var cy2 = Math.round(oy0 + 4.5 * pxH);
                            ctx.fillStyle = colSh;
                            ctx.fillRect(cx + csh, cy1 + csh, csz, csz);
                            ctx.fillRect(cx + csh, cy2 + csh, csz, csz);
                            ctx.fillStyle = colMin;
                            ctx.fillRect(cx, cy1, csz, csz);
                            ctx.fillRect(cx, cy2, csz, csz);

                            drawPixDigit(minStr.charAt(0), ox0 + 15 * pxH, oy0, pxH, colMin);
                            drawPixDigit(minStr.charAt(1), ox0 + 21 * pxH, oy0, pxH, colMin);
                        } else {
                            // 11 cols, 16 rows (7 + 2 + 7)
                            var pxV = Math.max(2, Math.floor(Math.min((width - 4) / 11.5, (height - 4) / 16.5)));
                            var oxV = Math.floor((width - 11 * pxV) * 0.5);
                            var oyV = Math.floor((height - 16 * pxV) * 0.5);

                            drawPixDigit(hrStr.charAt(0), oxV, oyV, pxV, colHr);
                            drawPixDigit(hrStr.charAt(1), oxV + 6 * pxV, oyV, pxV, colHr);
                            drawPixDigit(minStr.charAt(0), oxV, oyV + 9 * pxV, pxV, colMin);
                            drawPixDigit(minStr.charAt(1), oxV + 6 * pxV, oyV + 9 * pxV, pxV, colMin);
                        }
                    }
                }
            }

            // Crisp 8-bit square-cornered date bar
            Row {
                visible: clockRoot.showDate || clockRoot.ampmText !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.max(4, Math.round(8 * clockRoot.s))

                Rectangle {
                    visible: clockRoot.showDate
                    implicitWidth: pxDateLbl.implicitWidth + Math.max(8, Math.round(14 * clockRoot.s))
                    implicitHeight: Math.max(14, Math.round(22 * clockRoot.s))
                    width: implicitWidth
                    height: implicitHeight
                    radius: 0
                    color: Qt.alpha(clockRoot.inkPrimary, 0.12)
                    border.width: Math.max(1, Math.round(2 * clockRoot.s))
                    border.color: clockRoot.inkAccent

                    Text {
                        id: pxDateLbl
                        anchors.centerIn: parent
                        text: clockRoot.weekdayShort + " " + clockRoot.dayNumText + " " + clockRoot.monthShort
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(11 * clockRoot.s))
                        font.weight: Font.Black
                        font.letterSpacing: Math.max(0.5, 1.5 * clockRoot.s)
                        color: clockRoot.inkPrimary
                    }
                }

                Rectangle {
                    visible: clockRoot.ampmText !== ""
                    implicitWidth: pxAmpmLbl.implicitWidth + Math.max(6, Math.round(10 * clockRoot.s))
                    implicitHeight: Math.max(14, Math.round(22 * clockRoot.s))
                    width: implicitWidth
                    height: implicitHeight
                    radius: 0
                    color: clockRoot.inkAccent

                    Text {
                        id: pxAmpmLbl
                        anchors.centerIn: parent
                        text: clockRoot.ampmText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10 * clockRoot.s))
                        font.weight: Font.Black
                        color: clockRoot.widgetPal.onAccent
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 10: ASCII — Retro terminal block-character ASCII art clock
    // =========================================================================
    Item {
        id: asciiView
        visible: clockRoot.clockStyle === "ascii"
        anchors.fill: parent

        readonly property var asciiFont: ({
            "0": ["█▀█", "█ █", "▀▀▀"],
            "1": ["▄█ ", " █ ", "▀▀▀"],
            "2": ["▀▀█", "▄▀▀", "▀▀▀"],
            "3": ["▀▀█", " ▀█", "▀▀▀"],
            "4": ["█ █", "▀▀█", "  ▀"],
            "5": ["█▀▀", "▀▀█", "▀▀▀"],
            "6": ["█▀▀", "█▀█", "▀▀▀"],
            "7": ["▀▀█", "  █", "  ▀"],
            "8": ["█▀█", "█▀█", "▀▀▀"],
            "9": ["█▀█", "▀▀█", "▀▀▀"],
            ":": [" ▄ ", " ▀ ", "   "]
        })

        function buildAsciiLine(str, rowIdx) {
            var parts = [];
            for (var i = 0; i < str.length; i++) {
                var g = asciiFont[str.charAt(i)] || asciiFont["0"];
                parts.push(g[rowIdx]);
            }
            return parts.join(" ");
        }

        Column {
            anchors.centerIn: parent
            spacing: Math.max(2, Math.round(4 * clockRoot.s))

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: clockRoot.isVertical
                    ? "┌──[ " + (clockRoot.use24h ? "24H" : clockRoot.ampmText) + " ]──┐"
                    : "┌──[ ASURA // " + (clockRoot.use24h ? "24H" : clockRoot.ampmText) + " ]──────┐"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(11 * clockRoot.s))
                font.weight: Font.Bold
                color: clockRoot.inkAccent
            }

            // Horizontal ASCII art time
            Column {
                visible: !clockRoot.isVertical
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0

                Repeater {
                    model: 3
                    delegate: Text {
                        required property int index
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: asciiView.buildAsciiLine(clockRoot.hoursText + ":" + clockRoot.minutesText, index)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(9, Math.round(19 * clockRoot.s))
                        font.weight: Font.Bold
                        lineHeight: 0.92
                        color: clockRoot.inkPrimary
                    }
                }
            }

            // Vertical ASCII art time
            Column {
                visible: clockRoot.isVertical
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.max(2, Math.round(4 * clockRoot.s))

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 0
                    Repeater {
                        model: 3
                        delegate: Text {
                            required property int index
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: asciiView.buildAsciiLine(clockRoot.hoursText, index)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.max(9, Math.round(19 * clockRoot.s))
                            font.weight: Font.Bold
                            lineHeight: 0.92
                            color: clockRoot.inkPrimary
                        }
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 0
                    Repeater {
                        model: 3
                        delegate: Text {
                            required property int index
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: asciiView.buildAsciiLine(clockRoot.minutesText, index)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.max(9, Math.round(19 * clockRoot.s))
                            font.weight: Font.Bold
                            lineHeight: 0.92
                            color: clockRoot.inkAccent
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: clockRoot.showDate
                    ? "└─> " + clockRoot.weekdayShort + " · " + clockRoot.monthShort + " " + clockRoot.dayNumText + " ─┘"
                    : (clockRoot.isVertical ? "└───────────┘" : "└──────────────────────┘")
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(11 * clockRoot.s))
                font.weight: Font.Medium
                color: Qt.alpha(clockRoot.inkPrimary, 0.78)
            }
        }
    }

    // =========================================================================
    // STYLE 11: CYBER — Cyber Brutalism chamfered HUD telemetry clock
    // =========================================================================
    Item {
        id: cyberView
        visible: clockRoot.clockStyle === "cyber"
        anchors.fill: parent

        // Chamfered 45°-cut cyber-brutalist frame with hard offset + corner brackets
        Canvas {
            id: cyberFrameCanvas
            anchors.fill: parent
            antialiasing: true
            renderTarget: Canvas.Image
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                if (!ctx || width <= 8 || height <= 8) return;
                ctx.reset();
                ctx.clearRect(0, 0, width, height);

                var cut = Math.max(6, Math.round(14 * clockRoot.s));
                var off = Math.max(2, Math.round(4 * clockRoot.s));
                var bw = Math.max(1.5, Math.round(2.5 * clockRoot.s));
                var w = width - off - bw;
                var h = height - off - bw;
                var x0 = bw * 0.5;
                var y0 = bw * 0.5;

                function traceChamfer(dx, dy) {
                    ctx.beginPath();
                    ctx.moveTo(x0 + dx + cut, y0 + dy);
                    ctx.lineTo(x0 + dx + w, y0 + dy);
                    ctx.lineTo(x0 + dx + w, y0 + dy + h - cut);
                    ctx.lineTo(x0 + dx + w - cut, y0 + dy + h);
                    ctx.lineTo(x0 + dx, y0 + dy + h);
                    ctx.lineTo(x0 + dx, y0 + dy + cut);
                    ctx.closePath();
                }

                // Hard solid cyber shadow
                traceChamfer(off, off);
                ctx.fillStyle = Qt.alpha(clockRoot.inkAccent, 0.35).toString();
                ctx.fill();

                // Dark translucent HUD chassis
                traceChamfer(0, 0);
                ctx.fillStyle = Qt.alpha(Colors.m3SurfaceContainerLowest, 0.88).toString();
                ctx.fill();
                ctx.lineWidth = bw;
                ctx.strokeStyle = clockRoot.inkAccent.toString();
                ctx.stroke();

                // Top-left slash hazard ticks
                ctx.fillStyle = clockRoot.inkAccent.toString();
                var tickH = Math.max(3, Math.round(5 * clockRoot.s));
                var tickW = Math.max(4, Math.round(8 * clockRoot.s));
                for (var t = 0; t < 3; t++) {
                    var tx = x0 + cut + Math.round(6 * clockRoot.s) + t * (tickW + Math.max(2, Math.round(3 * clockRoot.s)));
                    ctx.beginPath();
                    ctx.moveTo(tx + 3, y0 + bw);
                    ctx.lineTo(tx + tickW + 3, y0 + bw);
                    ctx.lineTo(tx + tickW, y0 + bw + tickH);
                    ctx.lineTo(tx, y0 + bw + tickH);
                    ctx.closePath();
                    ctx.fill();
                }
            }
        }

        Column {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -Math.round(2 * clockRoot.s)
            anchors.verticalCenterOffset: -Math.round(2 * clockRoot.s)
            spacing: Math.max(2, Math.round(4 * clockRoot.s))

            // HUD micro-header
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "SYS.CLK // " + (clockRoot.use24h ? "24H" : clockRoot.ampmText)
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(6, Math.round(9.5 * clockRoot.s))
                font.weight: Font.Black
                font.letterSpacing: Math.max(0.6, 1.8 * clockRoot.s)
                color: clockRoot.inkAccent
            }

            // Horizontal Cyber Digits with chromatic offset slice
            Item {
                visible: !clockRoot.isVertical
                anchors.horizontalCenter: parent.horizontalCenter
                width: cybHMain.implicitWidth + Math.round(4 * clockRoot.s)
                height: cybHMain.implicitHeight

                Text {
                    x: Math.max(2, Math.round(3 * clockRoot.s))
                    y: Math.max(1, Math.round(2 * clockRoot.s))
                    text: clockRoot.hoursText + ":" + clockRoot.minutesText
                    font.family: "Montserrat"
                    font.pixelSize: Math.max(14, Math.round(58 * clockRoot.s))
                    font.weight: Font.Black
                    color: Qt.alpha(clockRoot.inkAccent, 0.55)
                }
                Text {
                    id: cybHMain
                    text: clockRoot.hoursText + ":" + clockRoot.minutesText
                    font.family: "Montserrat"
                    font.pixelSize: Math.max(14, Math.round(58 * clockRoot.s))
                    font.weight: Font.Black
                    color: clockRoot.inkPrimary
                }
            }

            // Vertical Cyber Digits
            Column {
                visible: clockRoot.isVertical
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: -Math.round(8 * clockRoot.s)

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: cybVHr.implicitWidth
                    height: cybVHr.implicitHeight
                    Text {
                        x: Math.max(2, Math.round(3 * clockRoot.s))
                        y: Math.max(1, Math.round(2 * clockRoot.s))
                        text: clockRoot.hoursText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(14, Math.round(62 * clockRoot.s))
                        font.weight: Font.Black
                        color: Qt.alpha(clockRoot.inkAccent, 0.55)
                    }
                    Text {
                        id: cybVHr
                        text: clockRoot.hoursText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(14, Math.round(62 * clockRoot.s))
                        font.weight: Font.Black
                        color: clockRoot.inkPrimary
                    }
                }

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: cybVMin.implicitWidth
                    height: cybVMin.implicitHeight
                    Text {
                        x: Math.max(2, Math.round(3 * clockRoot.s))
                        y: Math.max(1, Math.round(2 * clockRoot.s))
                        text: clockRoot.minutesText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(14, Math.round(62 * clockRoot.s))
                        font.weight: Font.Black
                        color: Qt.alpha(clockRoot.inkPrimary, 0.30)
                    }
                    Text {
                        id: cybVMin
                        text: clockRoot.minutesText
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(14, Math.round(62 * clockRoot.s))
                        font.weight: Font.Black
                        color: clockRoot.inkAccent
                    }
                }
            }

            // Angular date strip
            Rectangle {
                visible: clockRoot.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                implicitWidth: cybDateTxt.implicitWidth + Math.max(10, Math.round(16 * clockRoot.s))
                implicitHeight: Math.max(14, Math.round(20 * clockRoot.s))
                width: implicitWidth
                height: implicitHeight
                radius: 0
                color: clockRoot.inkAccent

                Text {
                    id: cybDateTxt
                    anchors.centerIn: parent
                    text: clockRoot.weekdayShort + " // " + clockRoot.monthShort + " " + clockRoot.dayNumText
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(6, Math.round(10 * clockRoot.s))
                    font.weight: Font.Black
                    font.letterSpacing: Math.max(0.5, 1.4 * clockRoot.s)
                    color: clockRoot.widgetPal.onAccent
                }
            }
        }
    }
}
