import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Standalone, ultra-lightweight Quickshell instance spawned strictly for the
// duration of a manual Quickshell.reload(true) after an update/rollback.
// Because it runs in its own process with zero singleton imports, it stays
// mapped on WlrLayer.Overlay across the reload with zero flash, then drains
// the liquid curtain once the new shell writes `phase: "drain"`.
ShellRoot {
    id: bridgeRoot

    property string phase: "hold" // "hold" | "drain"
    property string versionLabel: ""
    property string operationKind: "update"
    property string targetMonitor: ""
    property color bgColor: "#0e1018"
    property color primaryColor: "#89b4fa"
    property color secondaryColor: "#cba6f7"
    property color tertiaryColor: "#94e2d5"
    property color successColor: "#a6e3a1"
    property color textBright: "#eef2ff"
    property color textSecondary: "#a6adc8"
    property bool reduceMotion: false

    property real curtainProgress: 1.0
    property real flowDir: -1.0
    property real shaderTime: 1.8
    property bool _draining: false

    readonly property string statePath: (Quickshell.env("HOME") || "") + "/.cache/asura/update_bridge_state.json"
    readonly property string logoUrl: Qt.resolvedUrl("../Assets/ASURA-LOGO.svg").toString()
    readonly property string curtainShaderUrl: Qt.resolvedUrl("../Shaders/liquid_update_curtain.frag.qsb").toString()

    function _parseState(raw) {
        var s = String(raw || "").trim();
        if (!s || s.charAt(0) !== "{") return;
        try {
            var d = JSON.parse(s);
            if (!d || typeof d !== "object") return;
            if (d.version) bridgeRoot.versionLabel = String(d.version);
            if (d.kind) bridgeRoot.operationKind = String(d.kind);
            if (d.targetMonitor !== undefined) bridgeRoot.targetMonitor = String(d.targetMonitor || "");
            if (d.bgColor) bridgeRoot.bgColor = d.bgColor;
            if (d.primary) bridgeRoot.primaryColor = d.primary;
            if (d.secondary) bridgeRoot.secondaryColor = d.secondary;
            if (d.tertiary) bridgeRoot.tertiaryColor = d.tertiary;
            if (d.success) bridgeRoot.successColor = d.success;
            if (d.textBright) bridgeRoot.textBright = d.textBright;
            if (d.textSecondary) bridgeRoot.textSecondary = d.textSecondary;
            if (d.reduceMotion !== undefined) bridgeRoot.reduceMotion = Boolean(d.reduceMotion);
            if (d.phase === "drain" && !bridgeRoot._draining) {
                bridgeRoot._startDrain();
            }
        } catch (e) {
            // Ignore transient partial writes
        }
    }

    function _startDrain() {
        if (bridgeRoot._draining) return;
        bridgeRoot._draining = true;
        bridgeRoot.phase = "drain";
        bridgeRoot.flowDir = -1.0;
        pollTimer.stop();
        failsafeTimer.stop();
        drainAnim.restart();
    }

    Process {
        id: readStateProc
        command: ["cat", bridgeRoot.statePath]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => bridgeRoot._parseState(data)
        }
    }

    Process {
        id: cleanupProc
        command: ["rm", "-f", bridgeRoot.statePath]
        running: false
        onExited: Qt.quit()
    }

    // Smoothly poll the tiny JSON state file until the new shell writes `phase: "drain"`
    Timer {
        id: pollTimer
        interval: 120
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (!readStateProc.running)
                readStateProc.running = true;
        }
    }

    // Hard safety net: never leave the screen covered if reload fails or stalls
    Timer {
        id: failsafeTimer
        interval: 6000
        repeat: false
        running: true
        onTriggered: bridgeRoot._startDrain()
    }

    FrameAnimation {
        running: !bridgeRoot.reduceMotion
        onTriggered: {
            var dt = Math.min(0.05, Math.max(0.001, frameTime));
            bridgeRoot.shaderTime = (bridgeRoot.shaderTime + dt) % 628.3185;
        }
    }

    NumberAnimation {
        id: drainAnim
        target: bridgeRoot
        property: "curtainProgress"
        from: 1.0
        to: 0.0
        duration: bridgeRoot.reduceMotion ? 180 : 640
        easing.type: Easing.InOutCubic
        onFinished: {
            cleanupProc.running = true;
        }
    }

    function _isPrimary(screenObj, idx) {
        if (!screenObj) return idx === 0;
        if (bridgeRoot.targetMonitor !== "")
            return String(screenObj.name || "") === bridgeRoot.targetMonitor;
        return idx === 0;
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bWin
            required property var modelData
            required property int index

            readonly property bool isPrimary: bridgeRoot._isPrimary(modelData, index)
            readonly property real uiScale: Math.max(0.56, Math.min(1.22, Math.min(width / 1120.0, height / 640.0)))
            readonly property real centerReveal: Math.max(0.0, Math.min(1.0, (bridgeRoot.curtainProgress - 0.52) / 0.38))

            screen: modelData
            visible: true
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "asura-update-overlay"
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Completely click-through during handoff and drain
            mask: Region {}

            ShaderEffect {
                id: bCurtainShader
                anchors.fill: parent
                visible: bridgeRoot.curtainProgress > 0.001 && status === ShaderEffect.Ready

                readonly property color bgColor: Qt.alpha(bridgeRoot.bgColor, 0.96)
                readonly property color accentPrimary: bridgeRoot.primaryColor
                readonly property color accentSecondary: bridgeRoot.secondaryColor
                readonly property color accentTertiary: bridgeRoot.tertiaryColor
                readonly property color statusColor: bridgeRoot.successColor
                readonly property vector4d params0: Qt.vector4d(
                    Math.max(1, width),
                    Math.max(1, height),
                    bridgeRoot.curtainProgress,
                    bridgeRoot.shaderTime
                )
                readonly property vector4d params1: Qt.vector4d(
                    bridgeRoot.flowDir,
                    1.0,
                    bridgeRoot.reduceMotion ? 1.0 : 0.0,
                    0.0
                )

                fragmentShader: bridgeRoot.curtainShaderUrl
            }

            // Canvas fallback when ShaderEffect isn't ready
            Canvas {
                anchors.fill: parent
                visible: bridgeRoot.curtainProgress > 0.001 && bCurtainShader.status !== ShaderEffect.Ready
                antialiasing: true
                renderTarget: Canvas.Image
                property real prog: bridgeRoot.curtainProgress
                property real t: bridgeRoot.shaderTime
                onProgChanged: requestPaint()
                onTChanged: requestPaint()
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
                        var wy = baseY + (Math.sin(nx * Math.PI * 2.7 - t * 2.1) * 0.7 + Math.sin(nx * Math.PI * 5.2 + t * 2.8) * 0.3) * amp;
                        ctx.lineTo(x, wy);
                    }
                    ctx.closePath();
                    ctx.fillStyle = Qt.alpha(bridgeRoot.bgColor, 0.96).toString();
                    ctx.fill();
                }
            }

            // Matching centered ASURA emblem & completion status on primary monitor
            ColumnLayout {
                visible: bWin.isPrimary && bWin.centerReveal > 0.01
                anchors.centerIn: parent
                width: Math.min(Math.round(620 * bWin.uiScale), Math.max(280, parent.width * 0.62))
                spacing: Math.round(28 * bWin.uiScale)
                opacity: bWin.centerReveal
                scale: 0.94 + 0.06 * bWin.centerReveal

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.round(216 * bWin.uiScale)
                    Layout.preferredHeight: Math.round(216 * bWin.uiScale)

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(212 * bWin.uiScale)
                        height: width
                        radius: width * 0.5
                        color: Qt.alpha(bridgeRoot.successColor, 0.14)
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(166 * bWin.uiScale)
                        height: width
                        radius: width * 0.5
                        color: Qt.alpha(bridgeRoot.successColor, 0.10)
                    }

                    Image {
                        id: bLogoImg
                        anchors.centerIn: parent
                        height: Math.round(142 * bWin.uiScale)
                        width: Math.round(height * (710.0 / 790.0))
                        source: bridgeRoot.logoUrl
                        sourceSize.width: 512
                        sourceSize.height: 512
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        asynchronous: false
                        layer.enabled: status === Image.Ready && bCurtainShader.status === ShaderEffect.Ready
                        layer.textureSize: Qt.size(512, 512)
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: bridgeRoot.successColor
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: Math.round(8 * bWin.uiScale)
                        anchors.bottomMargin: Math.round(6 * bWin.uiScale)
                        width: Math.round(44 * bWin.uiScale)
                        height: width
                        radius: width * 0.5
                        color: bridgeRoot.successColor
                        border.width: Math.max(2, Math.round(3 * bWin.uiScale))
                        border.color: bridgeRoot.bgColor

                        Text {
                            anchors.centerIn: parent
                            text: "check"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Math.round(24 * bWin.uiScale)
                            font.weight: Font.Bold
                            color: bridgeRoot.bgColor
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: bridgeRoot.operationKind === "rollback" ? qsTr("Rollback Complete") : qsTr("Asura Updated")
                    font.family: "Montserrat"
                    font.pixelSize: Math.max(18, Math.round(38 * bWin.uiScale))
                    font.weight: Font.Bold
                    font.letterSpacing: -0.6
                    color: bridgeRoot.textBright
                }

                Text {
                    visible: bridgeRoot.versionLabel !== ""
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Launching %1...").arg(bridgeRoot.versionLabel)
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(17 * bWin.uiScale))
                    font.weight: Font.Medium
                    color: bridgeRoot.textSecondary
                }
            }
        }
    }
}
