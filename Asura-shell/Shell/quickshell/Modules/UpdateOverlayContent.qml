import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.Animations
import qs.Asura

Item {
    id: contentRoot

    property string overlayPhase: "idle" // "idle" | "entering" | "running" | "completing" | "exiting" | "error"
    property string operationKind: "update" // "update" | "rollback" | "preview"
    property real progress: 0.0
    property string stageId: "preparing"
    property string stageMessage: ""
    property string errorMessage: ""
    property string currentVersion: "v1.1.1"
    property string targetVersion: "v1.1.1"
    property string updateBranch: "main"
    property bool isPrimaryMonitor: true
    property real previewStaticCurtain: -1.0

    signal curtainExited()
    signal dismissRequested()
    signal retryRequested()

    readonly property bool isComplete: overlayPhase === "completing" || stageId === "complete"
    readonly property bool isError: overlayPhase === "error" || stageId === "error"
    readonly property bool isActiveMotion: overlayPhase !== "idle" && !Motion.reduce && previewStaticCurtain < 0
    readonly property real uiScale: Math.max(0.56, Math.min(1.22, Math.min(width / 1120.0, height / 640.0)))

    readonly property string asuraLogoPath: {
        if (typeof Quickshell !== "undefined" && typeof Quickshell.shellPath === "function") {
            var p = Quickshell.shellPath("Assets/ASURA-LOGO.svg");
            if (p)
                return p.toString();
        }
        return Qt.resolvedUrl("../Assets/ASURA-LOGO.svg").toString();
    }

    readonly property color activeAccent: isError
        ? Colors.cfg.error
        : (isComplete ? Colors.cfg.success : Colors.cfg.primary)

    property real curtainProgress: previewStaticCurtain >= 0
        ? previewStaticCurtain
        : (overlayPhase === "exiting" ? 1.0 : 0.0)
    property real flowDir: overlayPhase === "exiting" ? -1.0 : 1.0
    property real shaderTime: 1.2

    property real animatedProgress: progress
    Behavior on animatedProgress {
        enabled: contentRoot.previewStaticCurtain < 0
        NumberAnimation {
            duration: Motion.dur(360)
            easing.type: Easing.OutCubic
        }
    }

    property real statusMix: (isComplete || isError) ? 1.0 : 0.0
    Behavior on statusMix {
        enabled: contentRoot.previewStaticCurtain < 0
        NumberAnimation { duration: Motion.dur(320); easing.type: Easing.OutCubic }
    }

    // Continuous GPU time for liquid curtain & progress waves
    FrameAnimation {
        running: contentRoot.visible && contentRoot.isActiveMotion
        onTriggered: {
            var dt = Math.min(0.05, Math.max(0.001, frameTime));
            contentRoot.shaderTime = (contentRoot.shaderTime + dt) % 628.3185;
        }
    }

    NumberAnimation {
        id: curtainEnterAnim
        target: contentRoot
        property: "curtainProgress"
        to: 1.0
        duration: Motion.reduce ? 180 : Motion.dur(580)
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: curtainExitAnim
        target: contentRoot
        property: "curtainProgress"
        to: 0.0
        duration: Motion.reduce ? 180 : Motion.dur(640)
        easing.type: Easing.InOutCubic
        onFinished: {
            if (contentRoot.overlayPhase === "exiting") {
                contentRoot.curtainExited();
            }
        }
    }

    Timer {
        id: postReloadDrainDelay
        interval: 90
        repeat: false
        onTriggered: {
            if (contentRoot.overlayPhase === "exiting" && contentRoot.previewStaticCurtain < 0) {
                contentRoot.flowDir = -1.0;
                curtainExitAnim.restart();
            }
        }
    }

    function _syncPhase() {
        if (previewStaticCurtain >= 0) {
            curtainProgress = previewStaticCurtain;
            return;
        }
        if (overlayPhase === "entering" || overlayPhase === "running" || overlayPhase === "completing" || overlayPhase === "error") {
            curtainExitAnim.stop();
            postReloadDrainDelay.stop();
            flowDir = 1.0;
            if (curtainProgress < 0.999 && !curtainEnterAnim.running) {
                curtainEnterAnim.restart();
            }
        } else if (overlayPhase === "exiting") {
            curtainEnterAnim.stop();
            flowDir = -1.0;
            if (curtainProgress <= 0.001) {
                curtainProgress = 1.0;
            }
            postReloadDrainDelay.restart();
        } else {
            curtainEnterAnim.stop();
            curtainExitAnim.stop();
            postReloadDrainDelay.stop();
            curtainProgress = 0.0;
        }
    }

    onOverlayPhaseChanged: _syncPhase()
    Component.onCompleted: _syncPhase()

    // =========================================================================
    // 1. Fullscreen GPU Liquid Curtain Shader (runs on ALL monitors)
    // =========================================================================
    ShaderEffect {
        id: curtainShader
        anchors.fill: parent
        visible: contentRoot.curtainProgress > 0.001 && status === ShaderEffect.Ready

        readonly property color bgColor: Qt.alpha(Colors.m3SurfaceContainerLowest, 0.96)
        readonly property color accentPrimary: Colors.cfg.primary
        readonly property color accentSecondary: Colors.cfg.secondary
        readonly property color accentTertiary: Colors.cfg.tertiary
        readonly property color statusColor: contentRoot.isError ? Colors.cfg.error : Colors.cfg.success
        readonly property vector4d params0: Qt.vector4d(
            Math.max(1, width),
            Math.max(1, height),
            contentRoot.curtainProgress,
            contentRoot.shaderTime
        )
        readonly property vector4d params1: Qt.vector4d(
            contentRoot.flowDir,
            contentRoot.statusMix,
            Motion.reduce ? 1.0 : 0.0,
            0.0
        )

        fragmentShader: Qt.resolvedUrl("../Shaders/liquid_update_curtain.frag.qsb")
    }

    // Crisp Canvas liquid curtain fallback when ShaderEffect is not ready (e.g. software/offscreen)
    Canvas {
        id: curtainFallbackCanvas
        anchors.fill: parent
        visible: contentRoot.curtainProgress > 0.001 && curtainShader.status !== ShaderEffect.Ready
        antialiasing: true
        renderTarget: Canvas.Image

        property real prog: contentRoot.curtainProgress
        property real t: contentRoot.shaderTime
        property real dir: contentRoot.flowDir
        property color bgC: Colors.m3SurfaceContainerLowest
        property color accC: contentRoot.activeAccent
        property color secC: Colors.cfg.secondary
        onProgChanged: requestPaint()
        onTChanged: requestPaint()
        onBgCChanged: requestPaint()
        onAccCChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d");
            if (!ctx || width <= 4 || height <= 4) return;
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            var p = Math.max(0.0, Math.min(1.0, prog));
            if (p <= 0.001) return;

            var edgeFade = Math.min(1.0, Math.min(p / 0.14, (1.0 - p) / 0.14));
            var baseY = (-0.06 + 1.12 * p) * height;
            var amp = height * 0.036 * Math.max(0.0, edgeFade);

            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(width, 0);
            for (var x = width; x >= 0; x -= 6) {
                var nx = x / Math.max(1, width);
                var wy = baseY + (Math.sin(nx * Math.PI * 2.7 + t * 2.1 * dir) * 0.7 + Math.sin(nx * Math.PI * 5.2 - t * 2.8 * dir) * 0.3) * amp;
                ctx.lineTo(x, wy);
            }
            ctx.closePath();

            var grad = ctx.createRadialGradient(width * 0.5, height * 0.44, 16, width * 0.5, height * 0.5, Math.max(width, height) * 0.65);
            grad.addColorStop(0.0, Qt.tint(bgC, Qt.alpha(accC, 0.16)).toString());
            grad.addColorStop(0.55, Qt.tint(bgC, Qt.alpha(secC, 0.08)).toString());
            grad.addColorStop(1.0, Qt.alpha(bgC, 0.97).toString());
            ctx.fillStyle = grad;
            ctx.fill();

            if (edgeFade > 0.02) {
                ctx.beginPath();
                for (var wx = 0; wx <= width; wx += 6) {
                    var wnx = wx / Math.max(1, width);
                    var wwy = baseY + (Math.sin(wnx * Math.PI * 2.7 + t * 2.1 * dir) * 0.7 + Math.sin(wnx * Math.PI * 5.2 - t * 2.8 * dir) * 0.3) * amp;
                    if (wx === 0) ctx.moveTo(wx, wwy);
                    else ctx.lineTo(wx, wwy);
                }
                ctx.strokeStyle = Qt.alpha(accC, 0.75 * edgeFade).toString();
                ctx.lineWidth = 3.0;
                ctx.stroke();
            }
        }
    }

    // =========================================================================
    // 2. Centered ASURA Liquid Progress Experience (Primary/Focused Monitor only)
    // =========================================================================
    readonly property real centerReveal: {
        if (!isPrimaryMonitor) return 0.0;
        if (overlayPhase === "exiting") {
            return Math.max(0.0, Math.min(1.0, (curtainProgress - 0.52) / 0.38));
        }
        return Math.max(0.0, Math.min(1.0, (curtainProgress - 0.38) / 0.45));
    }

    ColumnLayout {
        id: centerCol
        visible: contentRoot.isPrimaryMonitor && contentRoot.centerReveal > 0.01
        anchors.centerIn: parent
        width: Math.min(Math.round(620 * contentRoot.uiScale), Math.max(280, parent.width * 0.62))
        spacing: Math.round(28 * contentRoot.uiScale)
        opacity: contentRoot.centerReveal
        scale: 0.94 + 0.06 * contentRoot.centerReveal

        // ── Large ASURA Brand Emblem with Breathing Liquid Halo ──
        Item {
            id: logoStage
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.round(216 * contentRoot.uiScale)
            Layout.preferredHeight: Math.round(216 * contentRoot.uiScale)
            implicitWidth: Layout.preferredWidth
            implicitHeight: Layout.preferredHeight

            // Soft tonal ambient halo behind the ASURA logo
            Rectangle {
                anchors.centerIn: parent
                width: Math.round(212 * contentRoot.uiScale)
                height: width
                radius: width * 0.5
                color: Qt.alpha(contentRoot.activeAccent, 0.14)
                scale: contentRoot.isActiveMotion ? (0.95 + 0.06 * Math.sin(contentRoot.shaderTime * 1.6)) : 1.0
            }

            Rectangle {
                anchors.centerIn: parent
                width: Math.round(166 * contentRoot.uiScale)
                height: width
                radius: width * 0.5
                color: Qt.alpha(contentRoot.activeAccent, 0.10)
                scale: contentRoot.isActiveMotion ? (1.03 - 0.05 * Math.sin(contentRoot.shaderTime * 1.6)) : 1.0
            }

            // Official ASURA SVG Logo colorized dynamically with theme accent
            Image {
                id: asuraLogoImg
                anchors.centerIn: parent
                height: Math.round(142 * contentRoot.uiScale)
                width: Math.round(height * (710.0 / 790.0))
                source: contentRoot.asuraLogoPath
                sourceSize.width: 512
                sourceSize.height: 512
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                asynchronous: false
                visible: status === Image.Ready
                scale: contentRoot.isActiveMotion && !contentRoot.isComplete && !contentRoot.isError
                    ? (0.98 + 0.03 * Math.sin(contentRoot.shaderTime * 1.9))
                    : 1.0

                layer.enabled: visible && curtainShader.status === ShaderEffect.Ready
                layer.textureSize: Qt.size(512, 512)
                layer.smooth: true
                layer.mipmap: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: contentRoot.activeAccent
                }
            }

            // Fallback glyph if SVG failed to load
            Text {
                visible: asuraLogoImg.status !== Image.Ready
                anchors.centerIn: parent
                text: "󰀻"
                font.family: "GeistMono Nerd Font Propo"
                font.pixelSize: Math.round(120 * contentRoot.uiScale)
                color: contentRoot.activeAccent
            }

            // Floating completion / error status crest at bottom-right of logo
            Rectangle {
                visible: contentRoot.isComplete || contentRoot.isError
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: Math.round(8 * contentRoot.uiScale)
                anchors.bottomMargin: Math.round(6 * contentRoot.uiScale)
                width: Math.round(44 * contentRoot.uiScale)
                height: width
                radius: width * 0.5
                color: contentRoot.activeAccent
                border.width: Math.max(2, Math.round(3 * contentRoot.uiScale))
                border.color: Colors.m3SurfaceContainerLowest

                Text {
                    anchors.centerIn: parent
                    text: contentRoot.isError ? "priority_high" : "check"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: Math.round(24 * contentRoot.uiScale)
                    font.weight: Font.Bold
                    color: Colors.m3SurfaceContainerLowest
                }
            }
        }

        // ── Title & Version Transition Pill ──
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(14 * contentRoot.uiScale)

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: {
                    if (contentRoot.isError)
                        return contentRoot.operationKind === "rollback" ? qsTr("Rollback Failed") : qsTr("Update Failed");
                    if (contentRoot.isComplete)
                        return contentRoot.operationKind === "rollback" ? qsTr("Rollback Complete") : qsTr("Asura Updated");
                    return contentRoot.operationKind === "rollback"
                        ? qsTr("Restoring Asura Shell")
                        : qsTr("Updating Asura Shell");
                }
                font.family: "Montserrat"
                font.pixelSize: Math.max(18, Math.round(38 * contentRoot.uiScale))
                font.weight: Font.Bold
                font.letterSpacing: -0.6
                color: Colors.cfg.textBright
            }

            // Version & Branch Pill
            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(10 * contentRoot.uiScale)

                Rectangle {
                    implicitWidth: verRow.implicitWidth + Math.round(28 * contentRoot.uiScale)
                    implicitHeight: Math.max(24, Math.round(36 * contentRoot.uiScale))
                    width: implicitWidth
                    height: implicitHeight
                    radius: height * 0.5
                    color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.85)
                    border.width: 1
                    border.color: Qt.alpha(Colors.cfg.outlineVariant, 0.24)

                    Row {
                        id: verRow
                        anchors.centerIn: parent
                        spacing: Math.round(8 * contentRoot.uiScale)

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: contentRoot.currentVersion
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(11, Math.round(15 * contentRoot.uiScale))
                            font.weight: Font.Medium
                            font.features: ({ "tnum": 1 })
                            color: Colors.cfg.textSecondary
                        }
                        Text {
                            visible: contentRoot.targetVersion !== "" && contentRoot.targetVersion !== contentRoot.currentVersion
                            anchors.verticalCenter: parent.verticalCenter
                            text: "arrow_forward"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Math.max(12, Math.round(16 * contentRoot.uiScale))
                            color: contentRoot.activeAccent
                        }
                        Text {
                            visible: contentRoot.targetVersion !== "" && contentRoot.targetVersion !== contentRoot.currentVersion
                            anchors.verticalCenter: parent.verticalCenter
                            text: contentRoot.targetVersion
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(11, Math.round(15 * contentRoot.uiScale))
                            font.weight: Font.Bold
                            font.features: ({ "tnum": 1 })
                            color: Colors.cfg.textBright
                        }
                    }
                }

                Rectangle {
                    visible: contentRoot.updateBranch !== "" && contentRoot.updateBranch !== "main"
                    implicitWidth: branchTxt.implicitWidth + Math.round(22 * contentRoot.uiScale)
                    implicitHeight: Math.max(24, Math.round(36 * contentRoot.uiScale))
                    width: implicitWidth
                    height: implicitHeight
                    radius: height * 0.5
                    color: Qt.alpha(Colors.cfg.secondary, 0.22)
                    border.width: 1
                    border.color: Qt.alpha(Colors.cfg.secondary, 0.42)

                    Text {
                        id: branchTxt
                        anchors.centerIn: parent
                        text: contentRoot.updateBranch
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(10, Math.round(14 * contentRoot.uiScale))
                        font.weight: Font.Bold
                        color: Colors.cfg.secondary
                    }
                }
            }
        }

        // ── Large GPU Liquid Progress Capsule (powered by liquid_battery.frag.qsb) ──
        Item {
            id: progressBarBox
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(Math.round(540 * contentRoot.uiScale), centerCol.width)
            Layout.preferredHeight: Math.max(32, Math.round(54 * contentRoot.uiScale))

            readonly property real displayProg: Math.max(0.04, Math.min(1.0, contentRoot.animatedProgress))

            ShaderEffect {
                id: liquidProgressShader
                anchors.fill: parent
                visible: status === ShaderEffect.Ready

                readonly property color fillColor: contentRoot.activeAccent
                readonly property color trackColor: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.88)
                readonly property color highlightColor: Qt.lighter(contentRoot.activeAccent, 1.32)
                readonly property vector4d params0: Qt.vector4d(
                    Math.max(1, width),
                    Math.max(1, height),
                    height * 0.5,
                    progressBarBox.displayProg
                )
                readonly property vector4d params1: Qt.vector4d(
                    contentRoot.shaderTime * 1.9,
                    (contentRoot.isError || Motion.reduce) ? 0.0 : 0.92,
                    0.0,
                    0.0
                )

                fragmentShader: Qt.resolvedUrl("../Shaders/liquid_battery.frag.qsb")
            }

            // Liquid Canvas fallback when ShaderEffect is not ready
            Canvas {
                anchors.fill: parent
                visible: liquidProgressShader.status !== ShaderEffect.Ready
                antialiasing: true
                renderTarget: Canvas.Image
                property real prog: progressBarBox.displayProg
                property real ph: contentRoot.shaderTime * 2.2
                property color acc: contentRoot.activeAccent
                property color trk: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.88)
                onProgChanged: requestPaint()
                onPhChanged: requestPaint()
                onAccChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                function _pillPath(ctx, w, h) {
                    var r = h * 0.5;
                    ctx.beginPath();
                    ctx.moveTo(r, 0);
                    ctx.lineTo(w - r, 0);
                    ctx.arc(w - r, r, r, -Math.PI * 0.5, Math.PI * 0.5, false);
                    ctx.lineTo(r, h);
                    ctx.arc(r, r, r, Math.PI * 0.5, Math.PI * 1.5, false);
                    ctx.closePath();
                }

                onPaint: {
                    var ctx = getContext("2d");
                    if (!ctx || width <= 4 || height <= 4) return;
                    ctx.reset();
                    _pillPath(ctx, width, height);
                    ctx.fillStyle = trk.toString();
                    ctx.fill();

                    ctx.save();
                    _pillPath(ctx, width, height);
                    ctx.clip();
                    var fillX = width * prog;
                    var edgeFade = Math.min(1.0, Math.min(prog / 0.08, (1.0 - prog) / 0.06));
                    var amp = 5.5 * Math.max(0.0, edgeFade);
                    ctx.beginPath();
                    ctx.moveTo(0, 0);
                    for (var y = 0; y <= height; y += 2) {
                        var wx = fillX + Math.sin((y / Math.max(1, height)) * Math.PI * 2.2 + ph) * amp;
                        ctx.lineTo(wx, y);
                    }
                    ctx.lineTo(0, height);
                    ctx.closePath();
                    ctx.fillStyle = acc.toString();
                    ctx.fill();
                    ctx.restore();
                }
            }

            // Crisp outer capsule rim
            Rectangle {
                anchors.fill: parent
                radius: height * 0.5
                color: "transparent"
                border.width: Math.max(1, Math.round(1.5 * contentRoot.uiScale))
                border.color: Qt.alpha(Colors.cfg.outlineVariant, 0.28)
            }

            // Dual-layer inverted-contrast percentage readout
            Text {
                anchors.centerIn: parent
                text: Math.round(contentRoot.animatedProgress * 100) + "%"
                font.family: "Montserrat"
                font.pixelSize: Math.max(14, Math.round(20 * contentRoot.uiScale))
                font.weight: Font.Black
                font.features: ({ "tnum": 1 })
                color: Colors.cfg.textBright
            }

            Item {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * progressBarBox.displayProg
                clip: true

                Item {
                    width: progressBarBox.width
                    height: progressBarBox.height

                    Text {
                        anchors.centerIn: parent
                        text: Math.round(contentRoot.animatedProgress * 100) + "%"
                        font.family: "Montserrat"
                        font.pixelSize: Math.max(14, Math.round(20 * contentRoot.uiScale))
                        font.weight: Font.Black
                        font.features: ({ "tnum": 1 })
                        color: Colors.m3SurfaceContainerLowest
                    }
                }
            }
        }

        // ── Live Stage Message & 6-Step Expressive Stepper ──
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(16 * contentRoot.uiScale)

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: contentRoot.isError
                    ? (contentRoot.errorMessage !== "" ? contentRoot.errorMessage : qsTr("Could not complete update. Check 'asura update' in terminal."))
                    : (contentRoot.stageMessage !== "" ? contentRoot.stageMessage : qsTr("Preparing update..."))
                font.family: "Google Sans"
                font.pixelSize: Math.max(12, Math.round(17 * contentRoot.uiScale))
                font.weight: Font.Medium
                color: contentRoot.isError ? Colors.cfg.error : Colors.cfg.textSecondary
            }

            // 6-stage expressive pill stepper
            Row {
                visible: !contentRoot.isError
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(8 * contentRoot.uiScale)

                readonly property var stages: ["preparing", "downloading", "extracting", "backup", "syncing", "migrating"]
                readonly property int activeIdx: {
                    if (contentRoot.isComplete) return stages.length;
                    var idx = stages.indexOf(contentRoot.stageId);
                    return idx >= 0 ? idx : 0;
                }

                Repeater {
                    model: parent.stages.length
                    delegate: Rectangle {
                        required property int index
                        readonly property bool done: index < parent.activeIdx
                        readonly property bool current: index === parent.activeIdx && !contentRoot.isComplete
                        width: Math.round((current ? 36 : 10) * contentRoot.uiScale)
                        height: Math.max(6, Math.round(8 * contentRoot.uiScale))
                        radius: height * 0.5
                        color: done
                            ? Colors.cfg.success
                            : (current ? contentRoot.activeAccent : Qt.alpha(Colors.cfg.textSecondary, 0.28))

                        Behavior on width { NumberAnimation { duration: Motion.dur(220); easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Motion.dur(200) } }
                    }
                }
            }
        }

        // ── Error Recovery Actions (Try Again / Dismiss) ──
        Row {
            visible: contentRoot.isError
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(6 * contentRoot.uiScale)
            spacing: Math.round(16 * contentRoot.uiScale)

            Rectangle {
                implicitWidth: retryRow.implicitWidth + Math.round(36 * contentRoot.uiScale)
                implicitHeight: Math.max(36, Math.round(48 * contentRoot.uiScale))
                width: implicitWidth
                height: implicitHeight
                radius: height * 0.5
                color: retryMa.containsMouse ? Qt.lighter(Colors.cfg.primary, 1.08) : Colors.cfg.primary
                scale: retryMa.pressed ? 0.96 : 1.0
                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                Row {
                    id: retryRow
                    anchors.centerIn: parent
                    spacing: Math.round(8 * contentRoot.uiScale)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "refresh"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(15, Math.round(20 * contentRoot.uiScale))
                        color: Colors.m3SurfaceContainerLowest
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Try Again")
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(13, Math.round(16 * contentRoot.uiScale))
                        font.weight: Font.Bold
                        color: Colors.m3SurfaceContainerLowest
                    }
                }

                MouseArea {
                    id: retryMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: contentRoot.retryRequested()
                }
            }

            Rectangle {
                implicitWidth: dismissTxt.implicitWidth + Math.round(36 * contentRoot.uiScale)
                implicitHeight: Math.max(36, Math.round(48 * contentRoot.uiScale))
                width: implicitWidth
                height: implicitHeight
                radius: height * 0.5
                color: dismissMa.containsMouse
                    ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.12)
                    : Colors.m3SurfaceContainerHigh
                border.width: 1
                border.color: Qt.alpha(Colors.cfg.outlineVariant, 0.26)
                scale: dismissMa.pressed ? 0.96 : 1.0
                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                Text {
                    id: dismissTxt
                    anchors.centerIn: parent
                    text: qsTr("Dismiss")
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(13, Math.round(16 * contentRoot.uiScale))
                    font.weight: Font.DemiBold
                    color: Colors.cfg.textBright
                }

                MouseArea {
                    id: dismissMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: contentRoot.dismissRequested()
                }
            }
        }
    }
}
