import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell.Services.Mpris
import qs.Asura
import qs.Services
import "MediaWidgetConfig.js" as MediaConfig

Item {
    id: mediaRoot

    property string widgetMode: "default"
    property var widgetOptions: ({})
    property real widgetScale: 1.0
    property bool previewMode: false

    readonly property var resolvedConfig: MediaConfig.normalizeMediaOptions(widgetOptions)
    readonly property string mediaStyle: resolvedConfig.style
    readonly property bool isVertical: resolvedConfig.orientation === "vertical"
    readonly property bool showControls: resolvedConfig.showControls
    readonly property bool showProgress: resolvedConfig.showProgress
    readonly property bool hideWhenIdle: resolvedConfig.hideWhenIdle
    readonly property real s: isNaN(widgetScale) ? 1.0 : Math.max(0.15, widgetScale)

    readonly property var player: previewMode ? null : PlayerService.activePlayer
    readonly property bool hasPlayer: previewMode || (player !== null)
    readonly property bool isPlaying: previewMode
        ? true
        : (player ? (player.playbackState === MprisPlaybackState.Playing || Boolean(player.isPlaying)) : false)
    readonly property bool interactive: !previewMode && !DesktopWidgetService.diyModeActive && player !== null

    readonly property string trackTitle: previewMode
        ? qsTr("Midnight Resonance")
        : ((player && player.trackTitle && String(player.trackTitle).trim() !== "")
            ? String(player.trackTitle)
            : (player ? (player.identity || qsTr("Media Player")) : qsTr("Not Playing")))
    readonly property string trackArtist: previewMode
        ? qsTr("Asura Synth")
        : ((player && player.trackArtist && String(player.trackArtist).trim() !== "")
            ? String(player.trackArtist)
            : (player ? (player.identity || qsTr("Active Media")) : qsTr("No active media")))
    readonly property string artUrl: previewMode
        ? ""
        : ((player && player.trackArtUrl) ? String(player.trackArtUrl) : "")

    property real positionSec: 138
    property real lengthSec: 215
    readonly property real progressRatio: lengthSec > 0 ? Math.max(0, Math.min(1, positionSec / lengthSec)) : 0

    readonly property bool shouldHide: !previewMode && !DesktopWidgetService.diyModeActive && hideWhenIdle && !hasPlayer
    opacity: shouldHide ? 0.0 : 1.0
    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    // Material Design 3 mini-palette (driven by widget's chosen colorTone: primary / light / dark)
    readonly property string colorTone: (widgetOptions && widgetOptions.colorTone) ? String(widgetOptions.colorTone) : "primary"
    readonly property var widgetPal: DesktopWidgetService.resolveWidgetPalette(colorTone)
    readonly property color inkPrimary: widgetPal.inkPrimary
    readonly property color inkSecondary: widgetPal.inkSecondary
    readonly property color inkAccent: widgetPal.inkAccent
    readonly property color accent2: widgetPal.accent2
    readonly property color accent3: widgetPal.accent3
    readonly property color accentWarm: widgetPal.accentWarm
    readonly property color accentSuccess: widgetPal.accentSuccess
    readonly property color m3Primary: widgetPal.inkAccent
    readonly property color m3OnSurfaceVariant: widgetPal.inkSecondary
    readonly property color m3PrimaryContainer: widgetPal.inkAccent
    readonly property color m3OnPrimaryContainer: widgetPal.onAccent
    readonly property color m3SecondaryContainer: widgetPal.surfaceContainer
    readonly property color m3OnSecondaryContainer: widgetPal.onSurfaceContainer
    readonly property color paperFaceTop: Qt.tint("#fcf8ec", Qt.alpha(inkAccent, 0.06))
    readonly property color paperFaceBottom: Qt.tint("#f4edd8", Qt.alpha(inkAccent, 0.09))
    readonly property color paperInk: "#17181c"
    readonly property color paperFrame: "#141518"

    // Edge-faded title with smooth hover marquee (replaces abrupt ellipsis clipping)
    component FadeMarqueeText: Item {
        id: fmRoot
        property string text: ""
        property real pixelSize: 16
        property int fontWeight: Font.DemiBold
        property color textColor: mediaRoot.inkPrimary
        property int alignMode: Text.AlignLeft
        readonly property bool overflows: fmLabel.implicitWidth > width + 2
        readonly property real scrollDist: Math.max(0, fmLabel.implicitWidth - width + Math.round(12 * mediaRoot.s))

        implicitHeight: fmLabel.implicitHeight
        clip: true

        Item {
            id: fmClipHost
            anchors.fill: parent
            layer.enabled: fmRoot.overflows && GraphicsInfo.api !== GraphicsInfo.Software
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: fmClipHost.width
                    height: fmClipHost.height
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#ffffffff" }
                        GradientStop { position: 0.84; color: "#ffffffff" }
                        GradientStop { position: 1.0; color: "#00ffffff" }
                    }
                }
            }

            Text {
                id: fmLabel
                property real scrollX: 0
                x: fmRoot.overflows ? -scrollX : (fmRoot.alignMode === Text.AlignHCenter ? Math.round((fmClipHost.width - implicitWidth) * 0.5) : 0)
                anchors.verticalCenter: parent.verticalCenter
                text: fmRoot.text
                font.family: "Google Sans"
                font.pixelSize: fmRoot.pixelSize
                font.weight: fmRoot.fontWeight
                color: fmRoot.textColor

                SequentialAnimation on scrollX {
                    running: fmMa.containsMouse && fmRoot.overflows && mediaRoot.interactive
                    loops: Animation.Infinite
                    PauseAnimation { duration: 350 }
                    NumberAnimation {
                        to: fmRoot.scrollDist
                        duration: Math.max(900, Math.round(fmRoot.scrollDist * 26))
                        easing.type: Easing.InOutSine
                    }
                    PauseAnimation { duration: 750 }
                    NumberAnimation {
                        to: 0
                        duration: Math.max(600, Math.round(fmRoot.scrollDist * 16))
                        easing.type: Easing.InOutSine
                    }
                }

                Behavior on scrollX {
                    enabled: !fmMa.containsMouse
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }
            }
        }

        MouseArea {
            id: fmMa
            anchors.fill: parent
            hoverEnabled: mediaRoot.interactive
            acceptedButtons: Qt.NoButton
        }
    }

    function formatTime(sec) {
        if (!sec || isNaN(sec) || sec < 0) return "0:00";
        var total = Math.floor(sec);
        var h = Math.floor(total / 3600);
        var m = Math.floor((total % 3600) / 60);
        var r = total % 60;
        if (h > 0)
            return h + ":" + (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    function _syncPosition() {
        if (previewMode) {
            positionSec = 138;
            lengthSec = 215;
            return;
        }
        if (!player) {
            positionSec = 0;
            lengthSec = 0;
            return;
        }
        var len = Number(player.length || 0);
        var pos = Number(player.position || 0);
        // Handle microsecond vs second MPRIS implementations
        if (len > 86400) {
            len = len / 1000000.0;
            pos = pos / 1000000.0;
        }
        lengthSec = Math.max(0, len);
        positionSec = Math.max(0, Math.min(lengthSec > 0 ? lengthSec : pos, pos));
    }

    onPlayerChanged: _syncPosition()
    Component.onCompleted: _syncPosition()

    Timer {
        interval: 800
        running: !mediaRoot.previewMode && mediaRoot.visible && mediaRoot.isPlaying
        repeat: true
        onTriggered: {
            if (mediaRoot.player) {
                if (typeof mediaRoot.player.positionChanged === "function")
                    mediaRoot.player.positionChanged();
            }
            mediaRoot._syncPosition();
        }
    }

    // Reusable transport button
    component MediaBtn: Rectangle {
        id: mBtn
        property string glyph: "play_arrow"
        property bool primaryBtn: false
        property bool paperTheme: false
        property real btnSize: Math.max(18, Math.round(30 * mediaRoot.s))
        property real iconSize: Math.max(10, Math.round((primaryBtn ? 18 : 16) * mediaRoot.s))
        signal activated()

        width: btnSize
        height: btnSize
        radius: primaryBtn
            ? (mediaRoot.isPlaying ? Math.round(btnSize * 0.34) : Math.round(btnSize * 0.5))
            : Math.round(btnSize * 0.5)
        color: {
            if (paperTheme) {
                if (primaryBtn) return mBtnMa.containsMouse ? Qt.lighter(mediaRoot.inkAccent, 1.08) : mediaRoot.inkAccent;
                return mBtnMa.containsMouse ? Qt.alpha(mediaRoot.paperInk, 0.14) : Qt.alpha(mediaRoot.paperInk, 0.07);
            }
            if (primaryBtn) {
                return mBtnMa.containsMouse
                    ? Qt.lighter(Colors.m3SecondaryContainer, 1.08)
                    : Colors.m3SecondaryContainer;
            }
            return mBtnMa.containsMouse ? Qt.alpha(mediaRoot.inkPrimary, 0.14) : "transparent";
        }
        Behavior on radius { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 110 } }

        Text {
            anchors.centerIn: parent
            text: mBtn.glyph
            font.family: "Material Symbols Rounded"
            font.pixelSize: mBtn.iconSize
            color: {
                if (mBtn.paperTheme) return mBtn.primaryBtn ? "#15161a" : mediaRoot.paperInk;
                if (mBtn.primaryBtn) return Colors.m3OnSecondaryContainer;
                return mediaRoot.inkPrimary;
            }
        }

        MouseArea {
            id: mBtnMa
            anchors.fill: parent
            hoverEnabled: mediaRoot.interactive
            enabled: mediaRoot.interactive
            cursorShape: Qt.PointingHandCursor
            onClicked: mBtn.activated()
        }
    }

    // Reusable artwork thumbnail (falls back to a crisp M3 tonal vinyl/music graphic)
    component ArtworkBox: Item {
        id: artBox
        property real boxSize: Math.max(24, Math.round(68 * mediaRoot.s))
        property real cornerR: Math.max(6, Math.round(14 * mediaRoot.s))
        width: boxSize
        height: boxSize

        // Stylized tonal gradient art clipped to exact rounded/circular contour
        Canvas {
            id: artFallbackCanvas
            anchors.fill: parent
            visible: artImg.status !== Image.Ready
            antialiasing: true
            renderTarget: Canvas.Image
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: mediaRoot
                function onInkAccentChanged() { artFallbackCanvas.requestPaint(); }
            }
            onPaint: {
                var ctx = getContext("2d");
                if (!ctx || width <= 2 || height <= 2) return;
                ctx.reset();
                var r = Math.min(artBox.cornerR, Math.min(width, height) * 0.5);
                ctx.beginPath();
                ctx.moveTo(r, 0);
                ctx.lineTo(width - r, 0);
                ctx.quadraticCurveTo(width, 0, width, r);
                ctx.lineTo(width, height - r);
                ctx.quadraticCurveTo(width, height, width - r, height);
                ctx.lineTo(r, height);
                ctx.quadraticCurveTo(0, height, 0, height - r);
                ctx.lineTo(0, r);
                ctx.quadraticCurveTo(0, 0, r, 0);
                ctx.closePath();
                ctx.clip();

                var pri = mediaRoot.inkAccent;
                var grad = ctx.createLinearGradient(0, 0, width, height);
                grad.addColorStop(0.0, Qt.rgba(pri.r * 0.65 + 0.12, pri.g * 0.65 + 0.12, pri.b * 0.75 + 0.16, 1.0).toString());
                grad.addColorStop(1.0, Qt.rgba(pri.r * 0.22 + 0.05, pri.g * 0.22 + 0.05, pri.b * 0.30 + 0.08, 1.0).toString());
                ctx.fillStyle = grad;
                ctx.fillRect(0, 0, width, height);

                // Subtle acoustic rings
                ctx.strokeStyle = "rgba(255,255,255,0.16)";
                ctx.lineWidth = Math.max(1, width * 0.025);
                ctx.beginPath();
                ctx.arc(width * 0.72, height * 0.32, width * 0.42, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(width * 0.28, height * 0.78, width * 0.32, 0, Math.PI * 2);
                ctx.stroke();
            }
        }

        Text {
            anchors.centerIn: parent
            visible: artImg.status !== Image.Ready
            text: "music_note"
            font.family: "Material Symbols Rounded"
            font.pixelSize: Math.max(12, Math.round(artBox.boxSize * 0.42))
            color: Qt.alpha("#ffffff", 0.90)
        }

        Image {
            id: artImg
            anchors.fill: parent
            source: mediaRoot.artUrl
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: true
            visible: false
        }

        Rectangle {
            id: artMaskRect
            anchors.fill: parent
            radius: Math.min(artBox.cornerR, Math.min(width, height) * 0.5)
            visible: false
        }

        OpacityMask {
            anchors.fill: parent
            source: artImg
            maskSource: artMaskRect
            visible: artImg.status === Image.Ready
        }
    }

    // =========================================================================
    // STYLE 1: MINIMAL — Borderless floating typography & sleek controls
    // =========================================================================
    Item {
        visible: mediaRoot.mediaStyle === "minimal"
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            width: parent.width - Math.round(12 * mediaRoot.s)
            spacing: Math.max(3, Math.round(6 * mediaRoot.s))

            // Title + Artist
            Column {
                width: parent.width
                spacing: Math.max(1, Math.round(2 * mediaRoot.s))

                Item {
                    width: parent.width
                    height: minTitleTxt.implicitHeight

                    Text {
                        x: Math.max(1, Math.round(1.5 * mediaRoot.s))
                        y: Math.max(1, Math.round(2 * mediaRoot.s))
                        width: parent.width
                        horizontalAlignment: mediaRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                        text: mediaRoot.trackTitle
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(9, Math.round(18 * mediaRoot.s))
                        font.weight: Font.Bold
                        color: Qt.rgba(0, 0, 0, 0.42)
                        elide: Text.ElideRight
                    }
                    Text {
                        id: minTitleTxt
                        width: parent.width
                        horizontalAlignment: mediaRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                        text: mediaRoot.trackTitle
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(9, Math.round(18 * mediaRoot.s))
                        font.weight: Font.Bold
                        color: mediaRoot.inkPrimary
                        elide: Text.ElideRight
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: mediaRoot.isVertical ? Text.AlignHCenter : Text.AlignLeft
                    text: mediaRoot.trackArtist
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(8, Math.round(12 * mediaRoot.s))
                    font.weight: Font.Medium
                    color: Qt.alpha(mediaRoot.inkPrimary, 0.72)
                    elide: Text.ElideRight
                }
            }

            // Progress bar
            Item {
                visible: mediaRoot.showProgress
                width: parent.width
                height: Math.max(8, Math.round(14 * mediaRoot.s))

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: Math.max(2, Math.round(3.5 * mediaRoot.s))
                    radius: height * 0.5
                    color: Qt.alpha(mediaRoot.inkPrimary, 0.22)

                    Rectangle {
                        width: Math.max(height, parent.width * mediaRoot.progressRatio)
                        height: parent.height
                        radius: parent.radius
                        color: mediaRoot.inkAccent
                    }
                }
            }

            // Transport controls
            Row {
                visible: mediaRoot.showControls
                anchors.horizontalCenter: mediaRoot.isVertical ? parent.horizontalCenter : undefined
                spacing: Math.max(4, Math.round(8 * mediaRoot.s))

                MediaBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "skip_previous"
                    btnSize: Math.max(16, Math.round(28 * mediaRoot.s))
                    onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                }
                MediaBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                    primaryBtn: true
                    btnSize: Math.max(18, Math.round(32 * mediaRoot.s))
                    onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                }
                MediaBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "skip_next"
                    btnSize: Math.max(16, Math.round(28 * mediaRoot.s))
                    onActivated: if (mediaRoot.player) mediaRoot.player.next()
                }
            }
        }
    }

    // =========================================================================
    // STYLE 2: VINYL — Control-Panel inspired spinning disc + ring progress + tonearm
    // =========================================================================
    Item {
        visible: mediaRoot.mediaStyle === "vinyl"
        anchors.fill: parent

        component VinylTurntable: Item {
            id: vStage
            property real stageSize: Math.max(54, Math.round(128 * mediaRoot.s))
            readonly property real discSize: Math.round(stageSize * 0.80)
            width: stageSize
            height: stageSize

            // Circular seekable progress ring around the vinyl disc
            Canvas {
                id: vinylRingCanvas
                visible: mediaRoot.showProgress
                anchors.fill: parent
                antialiasing: true
                renderTarget: Canvas.Image
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()

                Connections {
                    target: mediaRoot
                    function onProgressRatioChanged() { vinylRingCanvas.requestPaint(); }
                    function onInkAccentChanged() { vinylRingCanvas.requestPaint(); }
                }

                onPaint: {
                    var ctx = getContext("2d");
                    if (!ctx || width <= 4 || height <= 4) return;
                    ctx.reset();
                    ctx.clearRect(0, 0, width, height);

                    var cx = width * 0.5;
                    var cy = height * 0.5;
                    var ringW = Math.max(2.0, 3.6 * mediaRoot.s);
                    var r = Math.min(cx, cy) - ringW * 1.4;
                    var startA = -Math.PI * 0.5;
                    var endA = startA + Math.PI * 2 * Math.max(0, Math.min(1, mediaRoot.progressRatio));

                    // Track ring
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.strokeStyle = Qt.alpha(mediaRoot.inkPrimary, 0.16).toString();
                    ctx.lineWidth = ringW;
                    ctx.stroke();

                    // Active progress arc
                    if (mediaRoot.progressRatio > 0.005) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, startA, endA);
                        ctx.strokeStyle = mediaRoot.inkAccent.toString();
                        ctx.lineWidth = ringW;
                        ctx.lineCap = "round";
                        ctx.stroke();

                        // Tip bead
                        var bx = cx + Math.cos(endA) * r;
                        var by = cy + Math.sin(endA) * r;
                        ctx.beginPath();
                        ctx.arc(bx, by, ringW * 0.78, 0, Math.PI * 2);
                        ctx.fillStyle = mediaRoot.inkPrimary.toString();
                        ctx.fill();
                    }
                }
            }

            // Interactive circular seek MouseArea on outer ring
            MouseArea {
                anchors.fill: parent
                enabled: mediaRoot.interactive && mediaRoot.showProgress
                cursorShape: Qt.PointingHandCursor
                function _seekRing(mx, my) {
                    if (!mediaRoot.player || !mediaRoot.player.length || mediaRoot.player.length <= 0)
                        return;
                    var cx = width * 0.5, cy = height * 0.5;
                    var dx = mx - cx, dy = my - cy;
                    var dist = Math.sqrt(dx * dx + dy * dy);
                    if (dist < vStage.discSize * 0.36)
                        return;
                    var ang = Math.atan2(dy, dx) + Math.PI * 0.5;
                    if (ang < 0) ang += Math.PI * 2;
                    var frac = Math.max(0, Math.min(1, ang / (Math.PI * 2)));
                    mediaRoot.player.position = frac * mediaRoot.player.length;
                    if (typeof mediaRoot.player.positionChanged === "function")
                        mediaRoot.player.positionChanged();
                    mediaRoot._syncPosition();
                }
                onClicked: (mouse) => _seekRing(mouse.x, mouse.y)
                onPositionChanged: (mouse) => { if (pressed) _seekRing(mouse.x, mouse.y); }
            }

            // Spinning vinyl disc
            Item {
                id: spinGroup
                anchors.centerIn: parent
                width: vStage.discSize
                height: vStage.discSize
                rotation: 0

                NumberAnimation on rotation {
                    from: 0
                    to: 360
                    duration: 8500
                    loops: Animation.Infinite
                    running: (mediaRoot && mediaRoot.visible && mediaRoot.isPlaying && !mediaRoot.previewMode) ? true : false
                }

                Canvas {
                    anchors.fill: parent
                    antialiasing: true
                    renderTarget: Canvas.Image
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d");
                        if (!ctx || width <= 4 || height <= 4) return;
                        ctx.reset();
                        var cx = width * 0.5, cy = height * 0.5, r = Math.min(cx, cy) - 1;

                        // Outer vinyl disc body
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.fillStyle = "#14161a";
                        ctx.fill();

                        // Specular sheen wedge
                        var sheen = ctx.createLinearGradient(0, 0, width, height);
                        sheen.addColorStop(0.0, "rgba(255,255,255,0.16)");
                        sheen.addColorStop(0.45, "rgba(255,255,255,0.00)");
                        sheen.addColorStop(0.55, "rgba(255,255,255,0.00)");
                        sheen.addColorStop(1.0, "rgba(255,255,255,0.12)");
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.fillStyle = sheen;
                        ctx.fill();

                        // Concentric grooves
                        ctx.strokeStyle = "rgba(255,255,255,0.09)";
                        ctx.lineWidth = Math.max(0.75, width * 0.01);
                        var rings = [0.89, 0.79, 0.69, 0.59];
                        for (var i = 0; i < rings.length; i++) {
                            ctx.beginPath();
                            ctx.arc(cx, cy, r * rings[i], 0, Math.PI * 2);
                            ctx.stroke();
                        }

                        // Subtle accent rim
                        ctx.strokeStyle = Qt.alpha(mediaRoot.accent2, 0.38).toString();
                        ctx.lineWidth = Math.max(1, width * 0.014);
                        ctx.beginPath();
                        ctx.arc(cx, cy, r - 1, 0, Math.PI * 2);
                        ctx.stroke();
                    }
                }

                // Circular album art center label
                ArtworkBox {
                    anchors.centerIn: parent
                    boxSize: Math.max(18, Math.round(vStage.discSize * 0.56))
                    cornerR: Math.round(boxSize * 0.5)
                }

                // Spindle hole
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.max(5, Math.round(vStage.discSize * 0.11))
                    height: width
                    radius: width * 0.5
                    color: "#111317"
                    border.width: Math.max(1, Math.round(1.5 * mediaRoot.s))
                    border.color: Qt.alpha("#ffffff", 0.45)
                }
            }

            // Pivot hub + Tonearm needle (matching Control Panel DashboardTab.qml)
            Rectangle {
                id: armPivot
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: Math.round(vStage.stageSize * 0.06)
                anchors.rightMargin: Math.round(vStage.stageSize * 0.06)
                width: Math.max(6, Math.round(vStage.stageSize * 0.095))
                height: width
                radius: width * 0.5
                color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.95)
                border.width: Math.max(1, Math.round(1.5 * mediaRoot.s))
                border.color: Qt.alpha(mediaRoot.inkPrimary, 0.55)
                z: 4
            }

            Rectangle {
                id: toneArm
                x: armPivot.x + armPivot.width * 0.5 - width * 0.5
                y: armPivot.y + armPivot.height * 0.5
                width: Math.max(2, Math.round(3.2 * mediaRoot.s))
                height: Math.round(vStage.stageSize * 0.44)
                radius: width * 0.5
                color: Qt.alpha(mediaRoot.inkPrimary, 0.72)
                transformOrigin: Item.Top
                rotation: mediaRoot.isPlaying ? 24 : 2
                z: 3

                Behavior on rotation {
                    NumberAnimation { duration: 400; easing.type: Easing.OutBack }
                }

                // Cartridge head at tip
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(4, Math.round(6.5 * mediaRoot.s))
                    height: Math.max(5, Math.round(8.5 * mediaRoot.s))
                    radius: Math.max(1, Math.round(1.8 * mediaRoot.s))
                    color: mediaRoot.inkAccent
                }
            }
        }

        // Horizontal Vinyl
        RowLayout {
            visible: !mediaRoot.isVertical
            anchors.fill: parent
            anchors.margins: Math.round(6 * mediaRoot.s)
            spacing: Math.max(8, Math.round(14 * mediaRoot.s))

            VinylTurntable {
                Layout.alignment: Qt.AlignVCenter
                stageSize: Math.max(54, Math.round(130 * mediaRoot.s))
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.max(3, Math.round(6 * mediaRoot.s))

                Text {
                    Layout.fillWidth: true
                    text: mediaRoot.trackTitle
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(9, Math.round(16 * mediaRoot.s))
                    font.weight: Font.Bold
                    color: mediaRoot.inkPrimary
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: mediaRoot.trackArtist
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(8, Math.round(12 * mediaRoot.s))
                    font.weight: Font.Medium
                    color: Qt.alpha(mediaRoot.inkPrimary, 0.72)
                    elide: Text.ElideRight
                }

                Row {
                    visible: mediaRoot.showControls
                    spacing: Math.max(4, Math.round(8 * mediaRoot.s))

                    MediaBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_previous"
                        btnSize: Math.max(16, Math.round(28 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                    }
                    MediaBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                        primaryBtn: true
                        btnSize: Math.max(18, Math.round(32 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                    }
                    MediaBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_next"
                        btnSize: Math.max(16, Math.round(28 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.next()
                    }
                }
            }
        }

        // Vertical Vinyl
        Column {
            visible: mediaRoot.isVertical
            anchors.centerIn: parent
            width: parent.width - Math.round(12 * mediaRoot.s)
            spacing: Math.max(4, Math.round(8 * mediaRoot.s))

            VinylTurntable {
                anchors.horizontalCenter: parent.horizontalCenter
                stageSize: Math.max(60, Math.round(146 * mediaRoot.s))
            }

            Column {
                width: parent.width
                spacing: Math.max(1, Math.round(2 * mediaRoot.s))

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: mediaRoot.trackTitle
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(9, Math.round(15 * mediaRoot.s))
                    font.weight: Font.Bold
                    color: mediaRoot.inkPrimary
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: mediaRoot.trackArtist
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(8, Math.round(11.5 * mediaRoot.s))
                    color: Qt.alpha(mediaRoot.inkPrimary, 0.72)
                    elide: Text.ElideRight
                }
            }

            Row {
                visible: mediaRoot.showControls
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.max(4, Math.round(10 * mediaRoot.s))

                MediaBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "skip_previous"
                    btnSize: Math.max(16, Math.round(28 * mediaRoot.s))
                    onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                }
                MediaBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                    primaryBtn: true
                    btnSize: Math.max(18, Math.round(34 * mediaRoot.s))
                    onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                }
                MediaBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "skip_next"
                    btnSize: Math.max(16, Math.round(28 * mediaRoot.s))
                    onActivated: if (mediaRoot.player) mediaRoot.player.next()
                }
            }
        }
    }

    // Reusable Material 3 Wavy Progress Bar (matching SUPER+P PlayerMenu.qml)
    component WavyProgressBar: ColumnLayout {
        id: wavyRoot
        spacing: Math.max(1, Math.round(3 * mediaRoot.s))

        Item {
            id: waveTrack
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(12, Math.round(20 * mediaRoot.s))

            readonly property real wavelength: Math.max(12, 24 * mediaRoot.s)
            readonly property real maxAmp: Math.max(1.5, 3.0 * mediaRoot.s)
            property real currentAmp: mediaRoot.isPlaying ? maxAmp : 0.0
            Behavior on currentAmp { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

            property real wavePhase: 0.75
            NumberAnimation {
                target: waveTrack
                property: "wavePhase"
                running: !mediaRoot.previewMode && mediaRoot.visible && (mediaRoot.isPlaying || waveTrack.currentAmp > 0.05)
                loops: Animation.Infinite
                from: 0
                to: Math.PI * 2
                duration: 1400
                easing.type: Easing.Linear
            }

            property real dragFrac: 0
            readonly property bool isDragging: waveMa.pressed
            readonly property real effFrac: isDragging ? dragFrac : mediaRoot.progressRatio

            onWavePhaseChanged: wavyCanvas.requestPaint()
            onCurrentAmpChanged: wavyCanvas.requestPaint()
            onEffFracChanged: wavyCanvas.requestPaint()

            Canvas {
                id: wavyCanvas
                anchors.fill: parent
                antialiasing: true
                renderTarget: Canvas.Image
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()

                Connections {
                    target: mediaRoot
                    function onInkAccentChanged() { wavyCanvas.requestPaint(); }
                    function onProgressRatioChanged() { wavyCanvas.requestPaint(); }
                }

                onPaint: {
                    var ctx = getContext("2d");
                    if (!ctx || width <= 4 || height <= 4) return;
                    ctx.reset();
                    ctx.clearRect(0, 0, width, height);

                    var midY = height * 0.5;
                    var w = width;
                    var frac = waveTrack.effFrac;
                    var playedW = Math.max(0, Math.min(w, w * frac));
                    var thick = Math.max(2.0, 3.6 * mediaRoot.s);
                    var halfT = thick * 0.5;

                    // 1. Inactive remaining rail + M3 stop indicator dot at far right
                    var gap = (frac > 0.01 && frac < 0.99) ? Math.max(4, 6 * mediaRoot.s) : 0;
                    var inStart = Math.min(w - halfT, Math.max(playedW + gap, halfT));
                    var inEnd = w - halfT;
                    if (inEnd > inStart) {
                        ctx.lineWidth = thick;
                        ctx.lineCap = "round";
                        ctx.strokeStyle = Qt.alpha(mediaRoot.inkPrimary, 0.16).toString();
                        ctx.beginPath();
                        ctx.moveTo(inStart, midY);
                        ctx.lineTo(inEnd, midY);
                        ctx.stroke();

                        // M3 Expressive stop indicator dot
                        ctx.fillStyle = Qt.alpha(mediaRoot.m3Primary, 0.85).toString();
                        ctx.beginPath();
                        ctx.arc(w - Math.max(2, 2.6 * mediaRoot.s), midY, Math.max(1.6, 2.2 * mediaRoot.s), 0, Math.PI * 2);
                        ctx.fill();
                    }

                    // 2. Active played wavy rail with smooth cosine taper at ends
                    if (playedW > halfT + gap) {
                        var startX = halfT;
                        var endX = Math.max(startX + 0.2, playedW - gap);
                        var activeLen = endX - startX;

                        ctx.lineWidth = thick;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        ctx.strokeStyle = mediaRoot.m3Primary.toString();
                        ctx.beginPath();

                        var amp = waveTrack.currentAmp;
                        if (amp > 0.1) {
                            var k = (2 * Math.PI) / waveTrack.wavelength;
                            var ph = waveTrack.wavePhase;
                            var taper = Math.min(18 * mediaRoot.s, activeLen * 0.42);
                            var first = true;
                            var step = Math.max(0.8, 1.0 * mediaRoot.s);
                            for (var px = startX; px <= endX; px += step) {
                                var env = 1.0;
                                if (taper > 0.2) {
                                    if (px - startX < taper) {
                                        var t0 = (px - startX) / taper;
                                        env = 0.5 * (1 - Math.cos(Math.PI * t0));
                                    } else if (endX - px < taper) {
                                        var t1 = (endX - px) / taper;
                                        env = 0.5 * (1 - Math.cos(Math.PI * t1));
                                    }
                                }
                                var py = midY + amp * env * Math.sin((px - startX) * k - ph);
                                if (first) {
                                    ctx.moveTo(px, py);
                                    first = false;
                                } else {
                                    ctx.lineTo(px, py);
                                }
                            }
                            ctx.lineTo(endX, midY);
                        } else {
                            ctx.moveTo(startX, midY);
                            ctx.lineTo(endX, midY);
                        }
                        ctx.stroke();
                    }
                }
            }

            // M3 Expressive vertical pill thumb handle
            Rectangle {
                x: Math.max(0, Math.min(parent.width - width, parent.width * waveTrack.effFrac - width * 0.5))
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(3, Math.round((waveMa.pressed ? 5.5 : 4.2) * mediaRoot.s))
                height: Math.max(10, Math.round((waveMa.pressed ? 18 : 15) * mediaRoot.s))
                radius: width * 0.5
                color: mediaRoot.m3Primary
                Behavior on width { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            }

            MouseArea {
                id: waveMa
                anchors.fill: parent
                anchors.topMargin: -4
                anchors.bottomMargin: -4
                hoverEnabled: mediaRoot.interactive
                enabled: mediaRoot.interactive
                cursorShape: Qt.PointingHandCursor
                preventStealing: true

                function _seek(mx) {
                    if (mediaRoot.player && mediaRoot.player.length && mediaRoot.player.length > 0) {
                        var f = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                        waveTrack.dragFrac = f;
                        mediaRoot.player.position = f * mediaRoot.player.length;
                        if (typeof mediaRoot.player.positionChanged === "function")
                            mediaRoot.player.positionChanged();
                        mediaRoot._syncPosition();
                    }
                }
                onPressed: (mouse) => _seek(mouse.x)
                onPositionChanged: (mouse) => { if (pressed) _seek(mouse.x); }
            }
        }

        // Elapsed / Total Timestamps (labelMedium, tabular numerals)
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: waveTrack.isDragging
                    ? mediaRoot.formatTime(waveTrack.dragFrac * mediaRoot.lengthSec)
                    : mediaRoot.formatTime(mediaRoot.positionSec)
                font.family: "Google Sans"
                font.pixelSize: Math.max(8, Math.round(11 * mediaRoot.s))
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
                color: waveTrack.isDragging ? mediaRoot.m3Primary : mediaRoot.m3OnSurfaceVariant
            }

            Item { Layout.fillWidth: true }

            Text {
                text: mediaRoot.formatTime(mediaRoot.lengthSec)
                font.family: "Google Sans"
                font.pixelSize: Math.max(8, Math.round(11 * mediaRoot.s))
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
                color: Qt.alpha(mediaRoot.inkPrimary, 0.56)
            }
        }
    }

    // =========================================================================
    // STYLE 3: MATERIAL — Strict Material Design 3 Dark-Theme Dynamic Media Card
    // (Borderless by default; gets cohesive M3 dark surface via universal Bg toggle)
    // =========================================================================
    Item {
        visible: mediaRoot.mediaStyle === "material"
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.max(2, Math.round(4 * mediaRoot.s))
            spacing: Math.max(6, Math.round(10 * mediaRoot.s))

                // Horizontal Top: 18px-rounded Artwork + Status pill / Title / Artist
                RowLayout {
                    visible: !mediaRoot.isVertical
                    Layout.fillWidth: true
                    spacing: Math.max(8, Math.round(14 * mediaRoot.s))

                    ArtworkBox {
                        Layout.alignment: Qt.AlignVCenter
                        boxSize: Math.max(40, Math.round(70 * mediaRoot.s))
                        cornerR: Math.max(9, Math.round(18 * mediaRoot.s))
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Math.max(2, Math.round(3 * mediaRoot.s))

                        // M3 secondaryContainer / onSecondaryContainer status pill
                        Rectangle {
                            implicitWidth: matStatusRow.implicitWidth + Math.max(10, Math.round(14 * mediaRoot.s))
                            implicitHeight: Math.max(16, Math.round(22 * mediaRoot.s))
                            radius: implicitHeight * 0.5
                            color: mediaRoot.isPlaying
                                ? mediaRoot.m3SecondaryContainer
                                : Qt.alpha(mediaRoot.inkPrimary, 0.09)

                            Row {
                                id: matStatusRow
                                anchors.centerIn: parent
                                spacing: Math.max(3, Math.round(4 * mediaRoot.s))

                                Text {
                                    visible: mediaRoot.isPlaying
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "graphic_eq"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: Math.max(9, Math.round(13 * mediaRoot.s))
                                    color: mediaRoot.m3OnSecondaryContainer
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mediaRoot.isPlaying ? qsTr("Playing") : qsTr("Paused")
                                    font.family: "Google Sans"
                                    font.pixelSize: Math.max(8, Math.round(11 * mediaRoot.s))
                                    font.weight: Font.Medium
                                    color: mediaRoot.isPlaying ? mediaRoot.m3OnSecondaryContainer : mediaRoot.m3OnSurfaceVariant
                                }
                            }
                        }

                        // titleMedium with edge-fade mask + hover marquee
                        FadeMarqueeText {
                            Layout.fillWidth: true
                            text: mediaRoot.trackTitle
                            pixelSize: Math.max(10, Math.round(16 * mediaRoot.s))
                            fontWeight: Font.DemiBold
                            textColor: mediaRoot.inkPrimary
                        }

                        // bodyMedium with onSurfaceVariant
                        Text {
                            Layout.fillWidth: true
                            text: mediaRoot.trackArtist
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(8, Math.round(13 * mediaRoot.s))
                            font.weight: Font.Normal
                            color: mediaRoot.m3OnSurfaceVariant
                            elide: Text.ElideRight
                        }
                    }
                }

                // Vertical Top: Large 18px-rounded Artwork + centered Title/Artist
                ColumnLayout {
                    visible: mediaRoot.isVertical
                    Layout.fillWidth: true
                    spacing: Math.max(4, Math.round(8 * mediaRoot.s))

                    ArtworkBox {
                        Layout.alignment: Qt.AlignHCenter
                        boxSize: Math.max(48, Math.round(116 * mediaRoot.s))
                        cornerR: Math.max(10, Math.round(20 * mediaRoot.s))
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: Math.max(1, Math.round(2 * mediaRoot.s))

                        FadeMarqueeText {
                            width: parent.width
                            text: mediaRoot.trackTitle
                            pixelSize: Math.max(10, Math.round(15.5 * mediaRoot.s))
                            fontWeight: Font.DemiBold
                            textColor: mediaRoot.inkPrimary
                            alignMode: Text.AlignHCenter
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: mediaRoot.trackArtist
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(8, Math.round(12.5 * mediaRoot.s))
                            color: mediaRoot.m3OnSurfaceVariant
                            elide: Text.ElideRight
                        }
                    }
                }

                // Signature M3 Expressive Wavy Progress Slider + Tabular Timestamps
                WavyProgressBar {
                    visible: mediaRoot.showProgress
                    Layout.fillWidth: true
                }

                // Centered M3 Transport Controls (state layers + primaryContainer press morph)
                Row {
                    visible: mediaRoot.showControls
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Math.max(8, Math.round(14 * mediaRoot.s))

                    // Previous — M3 IconButton with onSurface state layers
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(24, Math.round(40 * mediaRoot.s))
                        height: width
                        radius: Math.max(8, Math.round(14 * mediaRoot.s))
                        color: matPrevMa.pressed
                            ? Qt.alpha(mediaRoot.inkPrimary, 0.14)
                            : (matPrevMa.containsMouse ? Qt.alpha(mediaRoot.inkPrimary, 0.08) : Qt.alpha(mediaRoot.inkPrimary, 0.04))
                        scale: matPrevMa.pressed ? 0.92 : 1.0
                        Behavior on color { ColorAnimation { duration: 110 } }
                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "skip_previous"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Math.max(12, Math.round(21 * mediaRoot.s))
                            color: mediaRoot.inkPrimary
                        }
                        MouseArea {
                            id: matPrevMa
                            anchors.fill: parent
                            hoverEnabled: mediaRoot.interactive
                            enabled: mediaRoot.interactive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (mediaRoot.player) mediaRoot.player.previous()
                        }
                    }

                    // Center Play/Pause — High-contrast primaryContainer / onPrimaryContainer with shape & press morph
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(32, Math.round(54 * mediaRoot.s))
                        height: Math.max(24, Math.round(40 * mediaRoot.s))
                        radius: matPlayMa.pressed
                            ? Math.max(6, Math.round(10 * mediaRoot.s))
                            : (mediaRoot.isPlaying ? Math.max(8, Math.round(14 * mediaRoot.s)) : height * 0.5)
                        color: mediaRoot.m3PrimaryContainer
                        scale: matPlayMa.pressed ? 0.94 : 1.0
                        Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                        // M3 State Layer overlay
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: matPlayMa.pressed
                                ? Qt.alpha(mediaRoot.m3OnPrimaryContainer, 0.14)
                                : (matPlayMa.containsMouse ? Qt.alpha(mediaRoot.m3OnPrimaryContainer, 0.08) : "transparent")
                            Behavior on color { ColorAnimation { duration: 110 } }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: mediaRoot.isPlaying ? "pause" : "play_arrow"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Math.max(14, Math.round(23 * mediaRoot.s))
                            color: mediaRoot.m3OnPrimaryContainer
                        }
                        MouseArea {
                            id: matPlayMa
                            anchors.fill: parent
                            hoverEnabled: mediaRoot.interactive
                            enabled: mediaRoot.interactive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                        }
                    }

                    // Next — M3 IconButton with onSurface state layers
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(24, Math.round(40 * mediaRoot.s))
                        height: width
                        radius: Math.max(8, Math.round(14 * mediaRoot.s))
                        color: matNextMa.pressed
                            ? Qt.alpha(mediaRoot.inkPrimary, 0.14)
                            : (matNextMa.containsMouse ? Qt.alpha(mediaRoot.inkPrimary, 0.08) : Qt.alpha(mediaRoot.inkPrimary, 0.04))
                        scale: matNextMa.pressed ? 0.92 : 1.0
                        Behavior on color { ColorAnimation { duration: 110 } }
                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "skip_next"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Math.max(12, Math.round(21 * mediaRoot.s))
                            color: mediaRoot.inkPrimary
                        }
                        MouseArea {
                            id: matNextMa
                            anchors.fill: parent
                            hoverEnabled: mediaRoot.interactive
                            enabled: mediaRoot.interactive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (mediaRoot.player) mediaRoot.player.next()
                        }
                    }
                }
            }
    }

    // =========================================================================
    // STYLE 4: PAPER — Bold Neobrutalist card (adaptive Dark/Light M3 surfaces)
    // =========================================================================
    Item {
        visible: mediaRoot.mediaStyle === "paper"
        anchors.fill: parent

        readonly property real nbOff: Math.max(3, Math.round(5 * mediaRoot.s))
        readonly property real nbBorder: Math.max(2, Math.round(3 * mediaRoot.s))
        readonly property real nbRadius: Math.max(2, Math.round(4 * mediaRoot.s))
        readonly property color nbCardBg: mediaRoot.colorTone === "dark" ? Colors.cfg.textBright : Colors.m3SurfaceContainerHigh
        readonly property color nbTrackBg: mediaRoot.colorTone === "dark" ? Qt.alpha(Colors.m3SurfaceContainerLowest, 0.14) : Colors.m3SurfaceContainer
        readonly property color nbInk: mediaRoot.inkPrimary
        readonly property color nbShadow: "#090a0d"
        readonly property color nbBorderCol: Qt.alpha(mediaRoot.inkPrimary, 0.86)
        readonly property color nbOnAccent: mediaRoot.m3OnPrimaryContainer

        component BrutalBtn: Item {
            id: bBtn
            property string glyph: "play_arrow"
            property bool accent: false
            property real sz: Math.max(18, Math.round(32 * mediaRoot.s))
            signal activated()

            width: sz
            height: sz

            Rectangle {
                x: Math.max(2, Math.round(3 * mediaRoot.s))
                y: Math.max(2, Math.round(3 * mediaRoot.s))
                width: bBtn.sz
                height: bBtn.sz
                radius: Math.max(2, Math.round(3 * mediaRoot.s))
                color: paperRoot.nbShadow
            }

            Rectangle {
                x: bMa.pressed ? Math.max(2, Math.round(3 * mediaRoot.s)) : (bMa.containsMouse ? Math.max(1, Math.round(1.5 * mediaRoot.s)) : 0)
                y: x
                width: bBtn.sz
                height: bBtn.sz
                radius: Math.max(2, Math.round(3 * mediaRoot.s))
                color: bBtn.accent ? mediaRoot.inkAccent : paperRoot.nbTrackBg
                border.width: Math.max(1.5, Math.round(2.5 * mediaRoot.s))
                border.color: paperRoot.nbBorderCol

                Behavior on x { NumberAnimation { duration: 75 } }

                Text {
                    anchors.centerIn: parent
                    text: bBtn.glyph
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: Math.max(11, Math.round(bBtn.sz * 0.56))
                    color: bBtn.accent ? paperRoot.nbOnAccent : paperRoot.nbInk
                }
            }

            MouseArea {
                id: bMa
                anchors.fill: parent
                hoverEnabled: mediaRoot.interactive
                enabled: mediaRoot.interactive
                cursorShape: Qt.PointingHandCursor
                onClicked: bBtn.activated()
            }
        }

        id: paperRoot

        // Hard solid offset shadow (Neobrutalist signature)
        Rectangle {
            x: parent.nbOff
            y: parent.nbOff
            width: parent.width - parent.nbOff
            height: parent.height - parent.nbOff
            radius: parent.nbRadius
            color: parent.nbShadow
        }

        // Main bold-bordered card (adapts automatically to Dark/Light theme)
        Rectangle {
            x: 0
            y: 0
            width: parent.width - parent.nbOff
            height: parent.height - parent.nbOff
            radius: parent.nbRadius
            color: parent.nbCardBg
            border.width: parent.nbBorder
            border.color: parent.nbBorderCol

            // Color-blocked brutalist header strip with thick divider
            Rectangle {
                id: nbHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: parent.border.width
                anchors.leftMargin: parent.border.width
                anchors.rightMargin: parent.border.width
                height: Math.max(16, Math.round(26 * mediaRoot.s))
                color: mediaRoot.inkAccent

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: Math.max(2, Math.round(2.5 * mediaRoot.s))
                    color: paperRoot.nbBorderCol
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.max(6, Math.round(10 * mediaRoot.s))
                    anchors.rightMargin: Math.max(6, Math.round(10 * mediaRoot.s))
                    anchors.bottomMargin: Math.max(2, Math.round(2.5 * mediaRoot.s))

                    Rectangle {
                        Layout.preferredWidth: Math.max(5, Math.round(8 * mediaRoot.s))
                        Layout.preferredHeight: Layout.preferredWidth
                        color: paperRoot.nbOnAccent
                    }

                    Text {
                        Layout.fillWidth: true
                        text: mediaRoot.isPlaying ? qsTr("NOW PLAYING") : qsTr("PAUSED")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10.5 * mediaRoot.s))
                        font.weight: Font.Black
                        font.letterSpacing: Math.max(0.5, 1.2 * mediaRoot.s)
                        color: paperRoot.nbOnAccent
                    }

                    Text {
                        text: mediaRoot.formatTime(mediaRoot.positionSec)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10 * mediaRoot.s))
                        font.weight: Font.Bold
                        color: paperRoot.nbOnAccent
                    }
                }
            }

            // Horizontal Neobrutalist Body
            RowLayout {
                visible: !mediaRoot.isVertical
                anchors.top: nbHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Math.max(6, Math.round(11 * mediaRoot.s))
                spacing: Math.max(8, Math.round(12 * mediaRoot.s))

                Item {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: Math.max(34, Math.round(68 * mediaRoot.s))
                    Layout.preferredHeight: Layout.preferredWidth

                    Rectangle {
                        x: Math.max(2, Math.round(3 * mediaRoot.s))
                        y: Math.max(2, Math.round(3 * mediaRoot.s))
                        width: parent.width - x
                        height: parent.height - y
                        color: paperRoot.nbShadow
                    }
                    Rectangle {
                        width: parent.width - Math.max(2, Math.round(3 * mediaRoot.s))
                        height: parent.height - Math.max(2, Math.round(3 * mediaRoot.s))
                        color: paperRoot.nbTrackBg
                        border.width: Math.max(1.5, Math.round(2.5 * mediaRoot.s))
                        border.color: paperRoot.nbBorderCol

                        ArtworkBox {
                            anchors.fill: parent
                            anchors.margins: parent.border.width
                            boxSize: width
                            cornerR: 0
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.max(3, Math.round(6 * mediaRoot.s))

                    Text {
                        Layout.fillWidth: true
                        text: mediaRoot.trackTitle.toUpperCase()
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(8, Math.round(13 * mediaRoot.s))
                        font.weight: Font.Black
                        color: paperRoot.nbInk
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: mediaRoot.trackArtist
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10.5 * mediaRoot.s))
                        font.weight: Font.Medium
                        color: Qt.alpha(paperRoot.nbInk, 0.72)
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: mediaRoot.showProgress
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(6, Math.round(10 * mediaRoot.s))
                        color: paperRoot.nbTrackBg
                        border.width: Math.max(1.5, Math.round(2 * mediaRoot.s))
                        border.color: paperRoot.nbBorderCol

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: parent.border.width
                            width: Math.max(2, (parent.width - parent.border.width * 2) * mediaRoot.progressRatio)
                            color: mediaRoot.inkAccent
                        }
                    }
                }

                Row {
                    visible: mediaRoot.showControls
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.max(5, Math.round(8 * mediaRoot.s))

                    BrutalBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_previous"
                        sz: Math.max(18, Math.round(28 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                    }
                    BrutalBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                        accent: true
                        sz: Math.max(20, Math.round(32 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                    }
                    BrutalBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_next"
                        sz: Math.max(18, Math.round(28 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.next()
                    }
                }
            }

            // Vertical Neobrutalist Body
            ColumnLayout {
                visible: mediaRoot.isVertical
                anchors.top: nbHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Math.max(6, Math.round(11 * mediaRoot.s))
                spacing: Math.max(4, Math.round(8 * mediaRoot.s))

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.max(44, Math.round(104 * mediaRoot.s))
                    Layout.preferredHeight: Layout.preferredWidth

                    Rectangle {
                        x: Math.max(2, Math.round(4 * mediaRoot.s))
                        y: Math.max(2, Math.round(4 * mediaRoot.s))
                        width: parent.width - x
                        height: parent.height - y
                        color: paperRoot.nbShadow
                    }
                    Rectangle {
                        width: parent.width - Math.max(2, Math.round(4 * mediaRoot.s))
                        height: parent.height - Math.max(2, Math.round(4 * mediaRoot.s))
                        color: paperRoot.nbTrackBg
                        border.width: Math.max(1.5, Math.round(2.5 * mediaRoot.s))
                        border.color: paperRoot.nbBorderCol

                        ArtworkBox {
                            anchors.fill: parent
                            anchors.margins: parent.border.width
                            boxSize: width
                            cornerR: 0
                        }
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: Math.max(1, Math.round(2 * mediaRoot.s))

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: mediaRoot.trackTitle.toUpperCase()
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(8, Math.round(12.5 * mediaRoot.s))
                        font.weight: Font.Black
                        color: paperRoot.nbInk
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: mediaRoot.trackArtist
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10 * mediaRoot.s))
                        color: Qt.alpha(paperRoot.nbInk, 0.72)
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    visible: mediaRoot.showProgress
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(6, Math.round(10 * mediaRoot.s))
                    color: paperRoot.nbTrackBg
                    border.width: Math.max(1.5, Math.round(2 * mediaRoot.s))
                    border.color: paperRoot.nbBorderCol

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: parent.border.width
                        width: Math.max(2, (parent.width - parent.border.width * 2) * mediaRoot.progressRatio)
                        color: mediaRoot.inkAccent
                    }
                }

                Row {
                    visible: mediaRoot.showControls
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Math.max(6, Math.round(10 * mediaRoot.s))

                    BrutalBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_previous"
                        sz: Math.max(18, Math.round(28 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                    }
                    BrutalBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                        accent: true
                        sz: Math.max(20, Math.round(34 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                    }
                    BrutalBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_next"
                        sz: Math.max(18, Math.round(28 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.next()
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 5: PIXEL ART — 8-bit chunky arcade cassette player with bitmap font
    // =========================================================================
    Item {
        visible: mediaRoot.mediaStyle === "pixelart"
        anchors.fill: parent

        readonly property real pxUnit: Math.max(2, Math.round(3 * mediaRoot.s))

        // Authentic 5x7 bitmap pixel-art text renderer (zero font dependency, true square pixels)
        component PixelBitmapText: Canvas {
            id: pxBmp
            property string text: ""
            property real pixelSize: Math.max(1, Math.round(2 * mediaRoot.s))
            property color textColor: mediaRoot.inkPrimary
            property bool centered: false
            property bool dropShadow: true

            implicitHeight: Math.max(7, Math.round(7 * pixelSize + (dropShadow ? pixelSize : 0)))
            antialiasing: false
            smooth: false
            renderTarget: Canvas.Image
            onTextChanged: requestPaint()
            onPixelSizeChanged: requestPaint()
            onTextColorChanged: requestPaint()
            onCenteredChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            readonly property var font5x7: ({
                "A": ["01110","10001","10001","11111","10001","10001","10001"],
                "B": ["11110","10001","10001","11110","10001","10001","11110"],
                "C": ["01110","10001","10000","10000","10000","10001","01110"],
                "D": ["11110","10001","10001","10001","10001","10001","11110"],
                "E": ["11111","10000","10000","11110","10000","10000","11111"],
                "F": ["11111","10000","10000","11110","10000","10000","10000"],
                "G": ["01110","10001","10000","10111","10001","10001","01110"],
                "H": ["10001","10001","10001","11111","10001","10001","10001"],
                "I": ["01110","00100","00100","00100","00100","00100","01110"],
                "J": ["00111","00010","00010","00010","10010","10010","01100"],
                "K": ["10001","10010","10100","11000","10100","10010","10001"],
                "L": ["10000","10000","10000","10000","10000","10000","11111"],
                "M": ["10001","11011","10101","10101","10001","10001","10001"],
                "N": ["10001","11001","10101","10011","10001","10001","10001"],
                "O": ["01110","10001","10001","10001","10001","10001","01110"],
                "P": ["11110","10001","10001","11110","10000","10000","10000"],
                "Q": ["01110","10001","10001","10001","10101","10010","01101"],
                "R": ["11110","10001","10001","11110","10100","10010","10001"],
                "S": ["01111","10000","10000","01110","00001","00001","11110"],
                "T": ["11111","00100","00100","00100","00100","00100","00100"],
                "U": ["10001","10001","10001","10001","10001","10001","01110"],
                "V": ["10001","10001","10001","10001","10001","01010","00100"],
                "W": ["10001","10001","10001","10101","10101","11011","10001"],
                "X": ["10001","10001","01010","00100","01010","10001","10001"],
                "Y": ["10001","10001","01010","00100","00100","00100","00100"],
                "Z": ["11111","00001","00010","00100","01000","10000","11111"],
                "0": ["01110","10001","10011","10101","11001","10001","01110"],
                "1": ["00100","01100","00100","00100","00100","00100","01110"],
                "2": ["01110","10001","00001","00110","01000","10000","11111"],
                "3": ["11110","00001","00001","01110","00001","00001","11110"],
                "4": ["00010","00110","01010","10010","11111","00010","00010"],
                "5": ["11111","10000","11110","00001","00001","10001","01110"],
                "6": ["01110","10000","11110","10001","10001","10001","01110"],
                "7": ["11111","00001","00010","00100","01000","01000","01000"],
                "8": ["01110","10001","10001","01110","10001","10001","01110"],
                "9": ["01110","10001","10001","01111","00001","00010","01100"],
                "-": ["00000","00000","00000","11111","00000","00000","00000"],
                ":": ["00000","00100","00100","00000","00100","00100","00000"],
                ".": ["00000","00000","00000","00000","00000","01100","01100"],
                "/": ["00001","00010","00010","00100","01000","01000","10000"],
                "&": ["01100","10010","10100","01000","10101","10010","01101"],
                "!": ["00100","00100","00100","00100","00100","00000","00100"],
                "(": ["00010","00100","01000","01000","01000","00100","00010"],
                ")": ["01000","00100","00010","00010","00010","00100","01000"],
                "'": ["00100","00100","00000","00000","00000","00000","00000"],
                " ": ["00000","00000","00000","00000","00000","00000","00000"]
            })

            function _normalizeAscii(str) {
                var up = String(str || "").toUpperCase();
                if (typeof up.normalize === "function")
                    up = up.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
                return up;
            }

            onPaint: {
                var ctx = getContext("2d");
                if (!ctx || width <= 2 || height <= 2) return;
                ctx.reset();
                ctx.clearRect(0, 0, width, height);

                var px = Math.max(1, Math.floor(pxBmp.pixelSize));
                var charStep = 6 * px;
                var maxChars = Math.max(1, Math.floor((width + px) / charStep));
                var s = _normalizeAscii(pxBmp.text);
                if (s.length > maxChars) {
                    s = maxChars > 2 ? (s.substring(0, maxChars - 2) + "..") : s.substring(0, maxChars);
                }

                var totalW = Math.max(0, s.length * charStep - px);
                var ox = pxBmp.centered ? Math.max(0, Math.floor((width - totalW) * 0.5)) : 0;
                var oy = Math.max(0, Math.floor((height - 7 * px) * 0.5));
                var fg = pxBmp.textColor.toString();

                for (var i = 0; i < s.length; i++) {
                    var ch = s.charAt(i);
                    var g = font5x7[ch] || font5x7[" "];
                    var cx = ox + i * charStep;
                    for (var r = 0; r < 7; r++) {
                        var row = g[r];
                        for (var c = 0; c < 5; c++) {
                            if (row.charAt(c) !== "1") continue;
                            var x = cx + c * px;
                            var y = oy + r * px;
                            if (pxBmp.dropShadow) {
                                ctx.fillStyle = "rgba(0,0,0,0.55)";
                                ctx.fillRect(x + px, y + px, px, px);
                            }
                            ctx.fillStyle = fg;
                            ctx.fillRect(x, y, px, px);
                        }
                    }
                }
            }
        }

        // True 1:1 square stepped 8-bit progress bar (never stretches into rectangles!)
        component PixelProgress: Item {
            id: pxProgHost
            property real cellSz: Math.max(6, Math.round(10 * mediaRoot.s))
            property real gap: Math.max(2, Math.round(3 * mediaRoot.s))
            readonly property int cells: Math.max(6, Math.floor((width + gap) / (cellSz + gap)))
            readonly property int filled: Math.round(mediaRoot.progressRatio * cells)
            implicitHeight: cellSz

            Row {
                anchors.centerIn: parent
                spacing: pxProgHost.gap

                Repeater {
                    model: pxProgHost.cells
                    delegate: Rectangle {
                        required property int index
                        width: pxProgHost.cellSz
                        height: pxProgHost.cellSz
                        radius: 0
                        color: index < pxProgHost.filled ? (index % 2 === 0 ? mediaRoot.inkAccent : mediaRoot.accent2) : Qt.alpha(mediaRoot.inkPrimary, 0.16)
                        border.width: Math.max(1, Math.round(1.5 * mediaRoot.s))
                        border.color: Qt.alpha(mediaRoot.inkPrimary, 0.38)
                    }
                }
            }
        }

        component PixelBtn: Rectangle {
            id: pBtn
            property string glyph: "play_arrow"
            property bool accent: false
            property real sz: Math.max(18, Math.round(30 * mediaRoot.s))
            signal activated()

            width: sz
            height: sz
            radius: 0
            color: accent
                ? (pBtnMa.containsMouse ? Qt.lighter(mediaRoot.inkAccent, 1.1) : mediaRoot.inkAccent)
                : (pBtnMa.containsMouse ? Qt.alpha(mediaRoot.inkPrimary, 0.20) : Qt.alpha(mediaRoot.inkPrimary, 0.08))
            border.width: Math.max(1.5, Math.round(2 * mediaRoot.s))
            border.color: accent ? mediaRoot.inkPrimary : Qt.alpha(mediaRoot.inkPrimary, 0.55)

            Text {
                anchors.centerIn: parent
                text: pBtn.glyph
                font.family: "Material Symbols Rounded"
                font.pixelSize: Math.max(10, Math.round(pBtn.sz * 0.58))
                color: pBtn.accent ? mediaRoot.m3OnPrimaryContainer : mediaRoot.inkPrimary
            }

            MouseArea {
                id: pBtnMa
                anchors.fill: parent
                hoverEnabled: mediaRoot.interactive
                enabled: mediaRoot.interactive
                cursorShape: Qt.PointingHandCursor
                onClicked: pBtn.activated()
            }
        }

        // Stepped pixel shadow
        Rectangle {
            x: parent.pxUnit * 1.5
            y: parent.pxUnit * 1.5
            width: parent.width - x
            height: parent.height - y
            radius: 0
            color: Qt.rgba(0, 0, 0, 0.50)
        }

        // 8-bit frame
        Rectangle {
            width: parent.width - parent.pxUnit * 1.5
            height: parent.height - parent.pxUnit * 1.5
            radius: 0
            color: Qt.alpha(Colors.m3SurfaceContainerLowest, 0.90)
            border.width: parent.pxUnit
            border.color: mediaRoot.inkAccent

            // Horizontal Pixel Art
            RowLayout {
                visible: !mediaRoot.isVertical
                anchors.fill: parent
                anchors.margins: Math.max(6, Math.round(12 * mediaRoot.s))
                spacing: Math.max(8, Math.round(12 * mediaRoot.s))

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: Math.max(36, Math.round(68 * mediaRoot.s))
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: 0
                    color: Qt.alpha(mediaRoot.inkAccent, 0.16)
                    border.width: Math.max(1.5, Math.round(2 * mediaRoot.s))
                    border.color: mediaRoot.inkPrimary

                    ArtworkBox {
                        anchors.fill: parent
                        anchors.margins: parent.border.width
                        boxSize: width
                        cornerR: 0
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.max(4, Math.round(7 * mediaRoot.s))

                    PixelBitmapText {
                        Layout.fillWidth: true
                        text: mediaRoot.trackTitle
                        pixelSize: Math.max(1, Math.round(2 * mediaRoot.s))
                        textColor: mediaRoot.inkPrimary
                    }
                    PixelBitmapText {
                        Layout.fillWidth: true
                        text: mediaRoot.trackArtist
                        pixelSize: Math.max(1, Math.round(1.5 * mediaRoot.s))
                        textColor: mediaRoot.inkAccent
                        dropShadow: false
                    }
                    PixelProgress {
                        visible: mediaRoot.showProgress
                        Layout.fillWidth: true
                    }
                }

                Row {
                    visible: mediaRoot.showControls
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.max(4, Math.round(6 * mediaRoot.s))

                    PixelBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_previous"
                        sz: Math.max(18, Math.round(26 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                    }
                    PixelBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                        accent: true
                        sz: Math.max(20, Math.round(32 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                    }
                    PixelBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_next"
                        sz: Math.max(18, Math.round(26 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.next()
                    }
                }
            }

            // Vertical Pixel Art
            ColumnLayout {
                visible: mediaRoot.isVertical
                anchors.fill: parent
                anchors.margins: Math.max(6, Math.round(12 * mediaRoot.s))
                spacing: Math.max(5, Math.round(8 * mediaRoot.s))

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.max(44, Math.round(104 * mediaRoot.s))
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: 0
                    color: Qt.alpha(mediaRoot.inkAccent, 0.16)
                    border.width: Math.max(1.5, Math.round(2 * mediaRoot.s))
                    border.color: mediaRoot.inkPrimary

                    ArtworkBox {
                        anchors.fill: parent
                        anchors.margins: parent.border.width
                        boxSize: width
                        cornerR: 0
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: Math.max(3, Math.round(5 * mediaRoot.s))

                    PixelBitmapText {
                        width: parent.width
                        text: mediaRoot.trackTitle
                        pixelSize: Math.max(1, Math.round(2 * mediaRoot.s))
                        textColor: mediaRoot.inkPrimary
                        centered: true
                    }
                    PixelBitmapText {
                        width: parent.width
                        text: mediaRoot.trackArtist
                        pixelSize: Math.max(1, Math.round(1.5 * mediaRoot.s))
                        textColor: mediaRoot.inkAccent
                        centered: true
                        dropShadow: false
                    }
                }

                PixelProgress {
                    visible: mediaRoot.showProgress
                    Layout.fillWidth: true
                }

                Row {
                    visible: mediaRoot.showControls
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Math.max(5, Math.round(8 * mediaRoot.s))

                    PixelBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_previous"
                        sz: Math.max(18, Math.round(26 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                    }
                    PixelBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                        accent: true
                        sz: Math.max(20, Math.round(32 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                    }
                    PixelBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_next"
                        sz: Math.max(18, Math.round(26 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.next()
                    }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 6: ASCII — Distinct Horizontal 2-Col TUI & Vertical Portrait Cassette TUI
    // =========================================================================
    Item {
        id: asciiMediaView
        visible: mediaRoot.mediaStyle === "ascii"
        anchors.fill: parent

        function _asciiBar(slots) {
            var n = Math.max(6, slots);
            var fill = Math.round(mediaRoot.progressRatio * n);
            var out = "[";
            for (var i = 0; i < n; i++) out += (i < fill ? "█" : "░");
            return out + "]";
        }

        component AsciiControlsRow: Row {
            spacing: Math.max(5, Math.round(8 * mediaRoot.s))

            Repeater {
                model: [
                    { "lbl": "[<<]", "act": "prev", "hi": false },
                    { "lbl": mediaRoot.isPlaying ? "[ || ]" : "[ |> ]", "act": "toggle", "hi": true },
                    { "lbl": "[>>]", "act": "next", "hi": false }
                ]
                delegate: Rectangle {
                    id: ascBtn
                    required property var modelData
                    implicitWidth: ascBtnTxt.implicitWidth + Math.max(4, Math.round(6 * mediaRoot.s))
                    implicitHeight: ascBtnTxt.implicitHeight + Math.max(2, Math.round(4 * mediaRoot.s))
                    width: implicitWidth
                    height: implicitHeight
                    radius: 0
                    color: ascBtnMa.containsMouse
                        ? Qt.alpha(mediaRoot.inkAccent, 0.28)
                        : (modelData.hi ? Qt.alpha(mediaRoot.inkAccent, 0.16) : "transparent")

                    Text {
                        id: ascBtnTxt
                        anchors.centerIn: parent
                        text: ascBtn.modelData.lbl
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(8, Math.round(11.5 * mediaRoot.s))
                        font.weight: ascBtn.modelData.hi ? Font.Black : Font.Bold
                        color: ascBtn.modelData.hi ? mediaRoot.accentSuccess : mediaRoot.accent2
                    }

                    MouseArea {
                        id: ascBtnMa
                        anchors.fill: parent
                        hoverEnabled: mediaRoot.interactive
                        enabled: mediaRoot.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!mediaRoot.player) return;
                            if (ascBtn.modelData.act === "prev") mediaRoot.player.previous();
                            else if (ascBtn.modelData.act === "next") mediaRoot.player.next();
                            else mediaRoot.player.togglePlaying();
                        }
                    }
                }
            }
        }

        // HORIZONTAL ASCII: Wide 2-column terminal deck (ASCII disc art on left + info/bar/controls on right)
        RowLayout {
            visible: !mediaRoot.isVertical
            anchors.fill: parent
            anchors.margins: Math.max(4, Math.round(8 * mediaRoot.s))
            spacing: Math.max(8, Math.round(12 * mediaRoot.s))

            // Left ASCII Art Vinyl/Cassette Box
            Column {
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                Repeater {
                    model: mediaRoot.isPlaying
                        ? ["┌───────┐", "│ ╭───╮ │", "│ │ ◉ │ │", "│ ╰───╯ │", "└─[♫ ♪]─┘"]
                        : ["┌───────┐", "│ ╭───╮ │", "│ │ ○ │ │", "│ ╰───╯ │", "└─[❚ ❚]─┘"]
                    delegate: Text {
                        required property string modelData
                        text: modelData
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(11 * mediaRoot.s))
                        font.weight: Font.Bold
                        lineHeight: 0.96
                        color: mediaRoot.inkAccent
                    }
                }
            }

            // Right full-width terminal telemetry + bar + controls
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.max(2, Math.round(4 * mediaRoot.s))

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "┌─[ " + (mediaRoot.isPlaying ? "▶ PLAYING" : "❚❚ PAUSED") + " ]"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10.5 * mediaRoot.s))
                        font.weight: Font.Bold
                        color: mediaRoot.inkAccent
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: mediaRoot.formatTime(mediaRoot.positionSec) + " / " + mediaRoot.formatTime(mediaRoot.lengthSec)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10 * mediaRoot.s))
                        color: mediaRoot.m3OnSurfaceVariant
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "> " + mediaRoot.trackTitle
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(8, Math.round(13 * mediaRoot.s))
                    font.weight: Font.Bold
                    color: mediaRoot.inkPrimary
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: "  " + mediaRoot.trackArtist
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(7, Math.round(10.5 * mediaRoot.s))
                    color: mediaRoot.m3OnSurfaceVariant
                    elide: Text.ElideRight
                }

                Text {
                    visible: mediaRoot.showProgress
                    Layout.fillWidth: true
                    text: asciiMediaView._asciiBar(20) + " " + Math.round(mediaRoot.progressRatio * 100) + "%"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(7, Math.round(10.5 * mediaRoot.s))
                    font.weight: Font.Medium
                    color: mediaRoot.inkAccent
                    elide: Text.ElideRight
                }

                AsciiControlsRow {
                    visible: mediaRoot.showControls
                }
            }
        }

        // VERTICAL ASCII: Tall centered portrait TUI cassette deck
        Column {
            visible: mediaRoot.isVertical
            anchors.centerIn: parent
            width: parent.width - Math.round(12 * mediaRoot.s)
            spacing: Math.max(3, Math.round(5 * mediaRoot.s))

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "┌─[ " + (mediaRoot.isPlaying ? "▶ PLAY" : "❚❚ HOLD") + " ]──────┐"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(10.5 * mediaRoot.s))
                font.weight: Font.Bold
                color: mediaRoot.inkAccent
            }

            // Centered ASCII Cassette Deck Art
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0
                Repeater {
                    model: mediaRoot.isPlaying
                        ? ["╭─────────────╮", "│  (◉)═══(◉)  │", "│   ♫  ♪  ♫   │", "╰─────────────╯"]
                        : ["╭─────────────╮", "│  (○)───(○)  │", "│    PAUSED   │", "╰─────────────╯"]
                    delegate: Text {
                        required property string modelData
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(11 * mediaRoot.s))
                        font.weight: Font.Bold
                        lineHeight: 0.96
                        color: mediaRoot.inkAccent
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: mediaRoot.trackTitle
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(8, Math.round(12.5 * mediaRoot.s))
                font.weight: Font.Bold
                color: mediaRoot.inkPrimary
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: mediaRoot.trackArtist
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(10 * mediaRoot.s))
                color: mediaRoot.m3OnSurfaceVariant
                elide: Text.ElideRight
            }

            Column {
                visible: mediaRoot.showProgress
                width: parent.width
                spacing: Math.max(1, Math.round(2 * mediaRoot.s))

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: asciiMediaView._asciiBar(15)
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(7, Math.round(10.5 * mediaRoot.s))
                    color: mediaRoot.inkAccent
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: mediaRoot.formatTime(mediaRoot.positionSec) + " / " + mediaRoot.formatTime(mediaRoot.lengthSec)
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(7, Math.round(9.5 * mediaRoot.s))
                    color: mediaRoot.m3OnSurfaceVariant
                }
            }

            AsciiControlsRow {
                visible: mediaRoot.showControls
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "└───────────────────┘"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(10.5 * mediaRoot.s))
                color: Qt.alpha(mediaRoot.inkPrimary, 0.45)
            }
        }
    }

    // =========================================================================
    // STYLE 7: CYBER — Cyber Brutalism chamfered HUD media deck
    // =========================================================================
    Item {
        visible: mediaRoot.mediaStyle === "cyber"
        anchors.fill: parent

        Canvas {
            id: cyberMediaFrame
            anchors.fill: parent
            antialiasing: true
            renderTarget: Canvas.Image
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            Connections {
                target: mediaRoot
                function onInkAccentChanged() { cyberMediaFrame.requestPaint(); }
            }

            onPaint: {
                var ctx = getContext("2d");
                if (!ctx || width <= 8 || height <= 8) return;
                ctx.reset();
                ctx.clearRect(0, 0, width, height);

                var cut = Math.max(6, Math.round(14 * mediaRoot.s));
                var off = Math.max(2, Math.round(4 * mediaRoot.s));
                var bw = Math.max(1.5, Math.round(2.5 * mediaRoot.s));
                var w = width - off - bw;
                var h = height - off - bw;
                var x0 = bw * 0.5;
                var y0 = bw * 0.5;

                function traceHud(dx, dy) {
                    ctx.beginPath();
                    ctx.moveTo(x0 + dx + cut, y0 + dy);
                    ctx.lineTo(x0 + dx + w, y0 + dy);
                    ctx.lineTo(x0 + dx + w, y0 + dy + h - cut);
                    ctx.lineTo(x0 + dx + w - cut, y0 + dy + h);
                    ctx.lineTo(x0 + dx, y0 + dy + h);
                    ctx.lineTo(x0 + dx, y0 + dy + cut);
                    ctx.closePath();
                }

                traceHud(off, off);
                ctx.fillStyle = Qt.alpha(mediaRoot.inkAccent, 0.35).toString();
                ctx.fill();

                traceHud(0, 0);
                ctx.fillStyle = Qt.alpha(Colors.m3SurfaceContainerLowest, 0.90).toString();
                ctx.fill();
                ctx.lineWidth = bw;
                ctx.strokeStyle = mediaRoot.inkAccent.toString();
                ctx.stroke();
            }
        }

        // Slanted Cyber segmented progress bar
        component CyberProgress: Canvas {
            id: cybProgCanvas
            height: Math.max(6, Math.round(10 * mediaRoot.s))
            antialiasing: true
            renderTarget: Canvas.Image
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: mediaRoot
                function onProgressRatioChanged() { cybProgCanvas.requestPaint(); }
                function onInkAccentChanged() { cybProgCanvas.requestPaint(); }
            }
            onPaint: {
                var ctx = getContext("2d");
                if (!ctx || width <= 6 || height <= 2) return;
                ctx.reset();
                var segs = 16;
                var gap = Math.max(2, Math.round(3 * mediaRoot.s));
                var skew = Math.max(2, Math.round(4 * mediaRoot.s));
                var sw = Math.max(2, (width - skew - gap * (segs - 1)) / segs);
                var lit = Math.round(mediaRoot.progressRatio * segs);
                for (var i = 0; i < segs; i++) {
                    var sx = i * (sw + gap);
                    ctx.beginPath();
                    ctx.moveTo(sx + skew, 0);
                    ctx.lineTo(sx + sw + skew, 0);
                    ctx.lineTo(sx + sw, height);
                    ctx.lineTo(sx, height);
                    ctx.closePath();
                    ctx.fillStyle = (i < lit ? mediaRoot.inkAccent : Qt.alpha(mediaRoot.inkPrimary, 0.16)).toString();
                    ctx.fill();
                }
            }
        }

        component CyberBtn: Rectangle {
            id: cBtn
            property string glyph: "play_arrow"
            property bool accent: false
            property real sz: Math.max(18, Math.round(30 * mediaRoot.s))
            signal activated()

            width: accent ? Math.round(sz * 1.25) : sz
            height: sz
            radius: 0
            color: accent
                ? (cBtnMa.containsMouse ? Qt.lighter(mediaRoot.inkAccent, 1.1) : mediaRoot.inkAccent)
                : (cBtnMa.containsMouse ? Qt.alpha(mediaRoot.inkAccent, 0.22) : Qt.alpha(mediaRoot.inkPrimary, 0.08))
            border.width: Math.max(1.5, Math.round(2 * mediaRoot.s))
            border.color: mediaRoot.inkAccent

            Text {
                anchors.centerIn: parent
                text: cBtn.glyph
                font.family: "Material Symbols Rounded"
                font.pixelSize: Math.max(10, Math.round(cBtn.sz * 0.56))
                color: cBtn.accent ? mediaRoot.m3OnPrimaryContainer : mediaRoot.inkPrimary
            }

            MouseArea {
                id: cBtnMa
                anchors.fill: parent
                hoverEnabled: mediaRoot.interactive
                enabled: mediaRoot.interactive
                cursorShape: Qt.PointingHandCursor
                onClicked: cBtn.activated()
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.max(8, Math.round(14 * mediaRoot.s))
            anchors.rightMargin: Math.max(10, Math.round(18 * mediaRoot.s))
            anchors.bottomMargin: Math.max(10, Math.round(18 * mediaRoot.s))
            spacing: Math.max(4, Math.round(8 * mediaRoot.s))

            // HUD micro-header
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "MEDIA.DECK // " + (mediaRoot.isPlaying ? "LIVE" : "HOLD")
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(6, Math.round(9.5 * mediaRoot.s))
                    font.weight: Font.Black
                    font.letterSpacing: Math.max(0.6, 1.6 * mediaRoot.s)
                    color: mediaRoot.inkAccent
                }
                Text {
                    text: mediaRoot.formatTime(mediaRoot.positionSec) + "/" + mediaRoot.formatTime(mediaRoot.lengthSec)
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: Math.max(6, Math.round(9.5 * mediaRoot.s))
                    font.weight: Font.Bold
                    color: Qt.alpha(mediaRoot.inkPrimary, 0.72)
                }
            }

            // Horizontal Cyber Body
            RowLayout {
                visible: !mediaRoot.isVertical
                Layout.fillWidth: true
                spacing: Math.max(8, Math.round(12 * mediaRoot.s))

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: Math.max(34, Math.round(60 * mediaRoot.s))
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: 0
                    color: "transparent"
                    border.width: Math.max(1.5, Math.round(2 * mediaRoot.s))
                    border.color: mediaRoot.inkAccent
                    ArtworkBox {
                        anchors.fill: parent
                        anchors.margins: parent.border.width
                        boxSize: width
                        cornerR: 0
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.max(2, Math.round(4 * mediaRoot.s))

                    Text {
                        Layout.fillWidth: true
                        text: mediaRoot.trackTitle.toUpperCase()
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(8, Math.round(14 * mediaRoot.s))
                        font.weight: Font.Black
                        color: mediaRoot.inkPrimary
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: mediaRoot.trackArtist
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10 * mediaRoot.s))
                        color: mediaRoot.m3OnSurfaceVariant
                        elide: Text.ElideRight
                    }
                    CyberProgress {
                        visible: mediaRoot.showProgress
                        Layout.fillWidth: true
                    }
                }

                Row {
                    visible: mediaRoot.showControls
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.max(4, Math.round(6 * mediaRoot.s))

                    CyberBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_previous"
                        sz: Math.max(18, Math.round(26 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                    }
                    CyberBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                        accent: true
                        sz: Math.max(20, Math.round(30 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                    }
                    CyberBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_next"
                        sz: Math.max(18, Math.round(26 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.next()
                    }
                }
            }

            // Vertical Cyber Body
            ColumnLayout {
                visible: mediaRoot.isVertical
                Layout.fillWidth: true
                spacing: Math.max(4, Math.round(8 * mediaRoot.s))

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.max(42, Math.round(102 * mediaRoot.s))
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: 0
                    color: "transparent"
                    border.width: Math.max(1.5, Math.round(2 * mediaRoot.s))
                    border.color: mediaRoot.inkAccent
                    ArtworkBox {
                        anchors.fill: parent
                        anchors.margins: parent.border.width
                        boxSize: width
                        cornerR: 0
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: Math.max(1, Math.round(2 * mediaRoot.s))
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: mediaRoot.trackTitle.toUpperCase()
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(8, Math.round(13.5 * mediaRoot.s))
                        font.weight: Font.Black
                        color: mediaRoot.inkPrimary
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: mediaRoot.trackArtist
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(7, Math.round(10 * mediaRoot.s))
                        color: mediaRoot.m3OnSurfaceVariant
                        elide: Text.ElideRight
                    }
                }

                CyberProgress {
                    visible: mediaRoot.showProgress
                    Layout.fillWidth: true
                }

                Row {
                    visible: mediaRoot.showControls
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Math.max(5, Math.round(8 * mediaRoot.s))

                    CyberBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_previous"
                        sz: Math.max(18, Math.round(26 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.previous()
                    }
                    CyberBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: mediaRoot.isPlaying ? "pause" : "play_arrow"
                        accent: true
                        sz: Math.max(20, Math.round(32 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.togglePlaying()
                    }
                    CyberBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "skip_next"
                        sz: Math.max(18, Math.round(26 * mediaRoot.s))
                        onActivated: if (mediaRoot.player) mediaRoot.player.next()
                    }
                }
            }
        }
    }
}
