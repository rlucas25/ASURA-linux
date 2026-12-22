import Qt5Compat.GraphicalEffects
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Animations
import qs.Asura
import qs.Services
import "../DesktopWidgets/EditModeMath.js" as EditMath

// Ultra-lightweight GPU-only fullscreen click-through liquid bar relocation overlay.
// Zero per-frame JS allocations: QML drives only `progress` + `waveClock`, while
// bar_liquid_relocate_v2.frag computes the full Corner Crawl (H <-> V) or
// Center Fling (top <-> bottom / left <-> right) SDF directly on the GPU.
PanelWindow {
    id: root

    required property var screen
    property string fromEdge: "top"
    property string toEdge: "left"
    property int barMode: 1
    property real widthStages: 0.85
    property real barOpacity: Config.effectiveBarOpacity

    property real progress: 0.0
    property real waveClock: 0.0
    property real overlayAlpha: 1.0

    signal landed()
    signal handoffReady()
    signal finished()

    WlrLayershell.namespace: "asura-liquid-bar-relocate-" + (screen ? screen.name : "default")
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    // 100% click-through at all times
    mask: Region {}

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function _edgeId(e) {
        if (e === "top") return 0.0;
        if (e === "right") return 1.0;
        if (e === "bottom") return 2.0;
        return 3.0; // "left"
    }

    readonly property bool isOpposite: (fromEdge === "top" && toEdge === "bottom")
        || (fromEdge === "bottom" && toEdge === "top")
        || (fromEdge === "left" && toEdge === "right")
        || (fromEdge === "right" && toEdge === "left")

    readonly property real barT: Math.max(24, Config.effectiveBarThickness)
    readonly property real baseSmoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 12.0
    readonly property real islR: Math.min(Math.round(barT * 0.5), Config.effectiveBarCapsuleRadius)

    // Match Bar/VerticalBar DIY mini-desktop viewport transform when DIY mode is active
    readonly property string screenName: screen ? screen.name : ""
    readonly property bool isEditMonitor: (DesktopWidgetService.diyMonitorName === "" && screenName !== "") || (DesktopWidgetService.diyMonitorName === screenName)
    readonly property real editProgress: isEditMonitor ? DesktopWidgetService.editProgress : 0.0
    readonly property real monW: width > 0 ? width : (screen ? screen.width : 1920)
    readonly property real monH: height > 0 ? height : (screen ? screen.height : 1080)
    readonly property var editViewport: DesktopWidgetService.viewportFor(screenName, monW, monH)
    readonly property var editTransform: EditMath.atProgress(editViewport, editProgress)
    readonly property matrix4x4 editMatrix: Qt.matrix4x4(
        editTransform.scale, 0, 0, editTransform.x,
        0, editTransform.scale, 0, editTransform.y,
        0, 0, 1, 0,
        0, 0, 0, 1
    )

    Rectangle {
        id: diyCardMask
        anchors.fill: parent
        radius: (Config.m3CardRadius * root.editProgress) / Math.max(0.45, root.editTransform.scale)
        visible: false
    }

    Item {
        id: diyStage
        anchors.fill: parent
        transform: Matrix4x4 { matrix: root.editMatrix }
        layer.enabled: root.editProgress > 0.001
        layer.smooth: true
        layer.mipmap: true
        layer.effect: OpacityMask {
            maskSource: diyCardMask
        }

        ShaderEffect {
            id: relocateShader
            anchors.fill: parent
            blending: true
            opacity: root.overlayAlpha

            readonly property color fillColor: Qt.rgba(
                Colors.m3Surface.r,
                Colors.m3Surface.g,
                Colors.m3Surface.b,
                Math.max(0.0, Math.min(1.0, root.barOpacity))
            )
            readonly property color borderColor: Qt.rgba(
                Colors.cfg.outlineVariant.r,
                Colors.cfg.outlineVariant.g,
                Colors.cfg.outlineVariant.b,
                0.28 * Math.max(0.0, Math.min(1.0, root.barOpacity))
            )
            readonly property vector4d screenParams: Qt.vector4d(
                Math.max(1.0, width),
                Math.max(1.0, height),
                root.barT,
                root.baseSmoothK
            )
            readonly property vector4d edgeParams: Qt.vector4d(
                root._edgeId(root.fromEdge),
                root._edgeId(root.toEdge),
                root.barMode,
                root.widthStages
            )
            readonly property vector4d styleParams: Qt.vector4d(
                Config.effectiveBarOrganicOutlineEnabled ? 1.0 : 0.0,
                Config.effectiveBarMeltStyle === "circular" ? 1.0 : 0.0,
                root.islR,
                0.0
            )
            readonly property vector4d animParams: Qt.vector4d(
                root.progress,
                root.waveClock,
                0.0,
                0.0
            )

            fragmentShader: Qt.resolvedUrl("../../Shaders/bar_liquid_relocate_v2.frag.qsb")
        }
    }

    SequentialAnimation {
        id: runSeq
        running: true

        // Phase 1: Pure GPU liquid flight (main thread stays 100% idle — no Bar/VerticalBar swap mid-flight!)
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "progress"
                from: 0.0
                to: 1.0
                duration: Motion.dur(root.isOpposite ? 580 : 520)
                easing.type: Easing.Linear
            }
            NumberAnimation {
                target: root
                property: "waveClock"
                from: 0.0
                to: 3.2
                duration: Motion.dur(root.isOpposite ? 580 : 520)
                easing.type: Easing.Linear
            }
        }

        // Phase 2: Liquid is now resting calmly at toEdge — swap real Bar/VerticalBar underneath
        ScriptAction {
            script: root.landed()
        }

        // Let the newly mounted Bar/VerticalBar paint its first frame while covered by the static overlay
        PauseAnimation {
            duration: 70
        }

        // Phase 3: Cross-dissolve overlay out as the real bar reveals underneath
        ScriptAction {
            script: root.handoffReady()
        }
        NumberAnimation {
            target: root
            property: "overlayAlpha"
            from: 1.0
            to: 0.0
            duration: Motion.dur(120)
            easing.type: Easing.OutCubic
        }

        onFinished: root.finished()
    }
}
