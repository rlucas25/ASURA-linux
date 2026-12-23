import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Animations
import qs.Asura
import qs.Services

PanelWindow {
    id: transWin

    property bool isPrimaryMonitor: false

    readonly property string screenName: screen ? String(screen.name || "") : ""
    readonly property string snapFile: {
        var map = PresetService.transitionSnapshots;
        if (!map || !screenName) return "";
        return map[screenName] ? String(map[screenName]) : "";
    }
    readonly property real originX: {
        var map = PresetService.transitionOrigins;
        if (map && screenName && map[screenName] && map[screenName].x !== undefined)
            return Number(map[screenName].x);
        return 0.5;
    }
    readonly property real originY: {
        var map = PresetService.transitionOrigins;
        if (map && screenName && map[screenName] && map[screenName].y !== undefined)
            return Number(map[screenName].y);
        return 0.5;
    }

    visible: PresetService.transitionActive && snapFile !== ""
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "asura-theme-transition"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Completely click-through so user input is never blocked during the wipe
    mask: Region {}

    property real wipeProgress: 0.0
    property real shaderTime: 0.4

    FrameAnimation {
        running: transWin.visible && PresetService.transitionPhase === "wiping" && !Motion.reduce
        onTriggered: {
            var dt = Math.min(0.05, Math.max(0.001, frameTime));
            transWin.shaderTime = (transWin.shaderTime + dt) % 628.3185;
        }
    }

    NumberAnimation {
        id: wipeAnim
        target: transWin
        property: "wipeProgress"
        from: 0.0
        to: 1.0
        duration: Motion.reduce ? 220 : Motion.dur(620)
        easing.type: Easing.OutCubic
        onFinished: {
            if (transWin.isPrimaryMonitor) {
                PresetService.finishThemeTransition();
            }
        }
    }

    Connections {
        target: PresetService
        function onTransitionPhaseChanged() {
            if (PresetService.transitionPhase === "holding") {
                wipeAnim.stop();
                transWin.wipeProgress = 0.0;
                transWin.shaderTime = 0.4;
            } else if (PresetService.transitionPhase === "wiping") {
                transWin.wipeProgress = 0.0;
                wipeAnim.restart();
            } else if (PresetService.transitionPhase === "idle") {
                wipeAnim.stop();
                transWin.wipeProgress = 0.0;
            }
        }
    }

    // Offscreen/hidden source image of the frozen OLD theme snapshot
    Image {
        id: oldDesktopSnapshot
        anchors.fill: parent
        source: transWin.snapFile !== "" ? ("file://" + transWin.snapFile) : ""
        cache: false
        asynchronous: false
        smooth: true
        fillMode: Image.Stretch
        visible: wipeShader.status !== ShaderEffect.Ready
        opacity: 1.0 - transWin.wipeProgress
        onStatusChanged: {
            if (status === Image.Ready) {
                snapSource.scheduleUpdate();
            }
        }
    }

    // GPU Liquid Ripple Wipe dissolving the OLD snapshot to reveal the live NEW theme
    ShaderEffect {
        id: wipeShader
        anchors.fill: parent
        visible: status === ShaderEffect.Ready && oldDesktopSnapshot.status === Image.Ready

        readonly property var source: ShaderEffectSource {
            id: snapSource
            sourceItem: oldDesktopSnapshot
            live: false
            hideSource: true
            smooth: true
        }
        readonly property color accentPrimary: Colors.cfg.primary
        readonly property color accentSecondary: Colors.cfg.secondary
        readonly property vector4d params0: Qt.vector4d(
            Math.max(1, width),
            Math.max(1, height),
            transWin.wipeProgress,
            transWin.shaderTime
        )
        readonly property vector4d params1: Qt.vector4d(
            transWin.originX,
            transWin.originY,
            Motion.reduce ? 1.0 : 0.0,
            0.0
        )

        fragmentShader: Qt.resolvedUrl("../Shaders/theme_liquid_wipe.frag.qsb")
    }
}
