import Qt5Compat.GraphicalEffects
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Animations
import qs.Asura
import qs.Services
import "../DesktopWidgets/EditModeMath.js" as EditMath

// GPU-only fullscreen click-through liquid Dock relocation overlay.
// - Adjacent edges (Horizontal <-> Vertical): floating capsule glides & bends organically around the corner.
// - Opposite edges (bottom <-> top, left <-> right): capsule gathers, flings across screen center as a
//   liquid teardrop, and splashes into the destination dock position.
// - Automatically transforms into the DIY mini-desktop card viewport when DIY mode is active.
PanelWindow {
    id: root

    required property var screen
    property string fromEdge: "bottom"
    property string toEdge: "left"

    property real progress: 0.0
    property real waveClock: 0.0
    property real overlayAlpha: 1.0

    signal landed()
    signal handoffReady()
    signal finished()

    WlrLayershell.namespace: "asura-liquid-dock-relocate-" + (screen ? screen.name : "default")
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

    readonly property int iconSize: (Config.cfg && Config.cfg.dockIconSize) ? Config.cfg.dockIconSize : 44
    readonly property int iconSpacing: (Config.cfg && Config.cfg.dockSpacing !== undefined) ? Config.cfg.dockSpacing : 8
    readonly property int edgeMargin: 0
    readonly property int tileSize: iconSize + 12
    readonly property int capsulePad: 8
    readonly property real dockT: tileSize + capsulePad * 2
    readonly property real dockR: Math.min(Math.round(dockT * 0.5), Config.effectiveDockRadius)
    readonly property real baseSmoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 0.0

    readonly property int pinnedCount: DockService.pinnedItems.length
    readonly property int runningCount: DockService.runningUnpinnedItems.length
    readonly property bool hasApps: pinnedCount > 0 || runningCount > 0
    readonly property bool showLauncher: Boolean(Config.cfg && Config.cfg.dockShowLauncher === true)
    readonly property string launcherPosition: (Config.cfg && Config.cfg.dockLauncherPosition) ? Config.cfg.dockLauncherPosition : "start"
    readonly property bool hasStartLauncher: showLauncher && launcherPosition === "start"
    readonly property bool hasEndLauncher: showLauncher && launcherPosition === "end"

    readonly property real baseContentSpan: {
        var span = 0;
        var parts = 0;
        function addPart(sz) {
            if (parts > 0) span += iconSpacing;
            span += sz;
            parts++;
        }
        if (hasStartLauncher) {
            addPart(tileSize);
            if (hasApps) addPart(2);
        }
        for (var i = 0; i < pinnedCount; i++)
            addPart(tileSize);
        if (pinnedCount > 0 && runningCount > 0)
            addPart(2);
        for (var j = 0; j < runningCount; j++)
            addPart(tileSize);
        if (hasEndLauncher) {
            if (hasApps) addPart(2);
            addPart(tileSize);
        }
        return Math.max(tileSize, span);
    }

    readonly property real barOffPx: Config.effectiveBarThickness
    readonly property real fromInset: edgeMargin + (fromEdge === Config.barPosition ? barOffPx : 0)
    readonly property real toInset: edgeMargin + (toEdge === Config.barPosition ? barOffPx : 0)

    readonly property real monW: width > 0 ? width : (screen ? screen.width : 1920)
    readonly property real monH: height > 0 ? height : (screen ? screen.height : 1080)
    readonly property real fromMaxSpan: ((fromEdge === "left" || fromEdge === "right") ? monH : monW) - 120
    readonly property real toMaxSpan: ((toEdge === "left" || toEdge === "right") ? monH : monW) - 120
    readonly property real fromSpan: Math.min(Math.max(dockT, fromMaxSpan), baseContentSpan) + capsulePad * 2
    readonly property real toSpan: Math.min(Math.max(dockT, toMaxSpan), baseContentSpan) + capsulePad * 2

    // Match AppDock DIY mini-desktop viewport transform when DIY mode is active
    readonly property string screenName: screen ? screen.name : ""
    readonly property bool isEditMonitor: (DesktopWidgetService.diyMonitorName === "" && screenName !== "") || (DesktopWidgetService.diyMonitorName === screenName)
    readonly property real editProgress: isEditMonitor ? DesktopWidgetService.editProgress : 0.0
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
                Math.max(0.0, Math.min(1.0, Config.effectiveDockOpacity))
            )
            readonly property color borderColor: Qt.rgba(
                Colors.cfg.outlineVariant.r,
                Colors.cfg.outlineVariant.g,
                Colors.cfg.outlineVariant.b,
                0.28 * Math.max(0.0, Math.min(1.0, Config.effectiveDockOpacity))
            )
            readonly property vector4d screenParams: Qt.vector4d(
                Math.max(1.0, width),
                Math.max(1.0, height),
                root.dockT,
                root.dockR
            )
            readonly property vector4d spanParams: Qt.vector4d(
                root.fromSpan,
                root.toSpan,
                root.fromInset,
                root.toInset
            )
            readonly property vector4d edgeParams: Qt.vector4d(
                root._edgeId(root.fromEdge),
                root._edgeId(root.toEdge),
                Config.effectiveBarMeltStyle === "circular" ? 1.0 : 0.0,
                0.0
            )
            readonly property vector4d styleParams: Qt.vector4d(
                Config.effectiveBarOrganicOutlineEnabled ? 1.0 : 0.0,
                root.baseSmoothK,
                0.0,
                0.0
            )
            readonly property vector4d animParams: Qt.vector4d(
                root.progress,
                root.waveClock,
                0.0,
                0.0
            )

            fragmentShader: Qt.resolvedUrl("../../Shaders/dock_liquid_relocate_v4.frag.qsb")
        }
    }

    SequentialAnimation {
        id: runSeq
        running: true

        // Phase 1: Pure GPU liquid flight (main thread stays idle — no AppDock orientation swap mid-flight)
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "progress"
                from: 0.0
                to: 1.0
                duration: Motion.dur(root.isOpposite ? 560 : 500)
                easing.type: Easing.Linear
            }
            NumberAnimation {
                target: root
                property: "waveClock"
                from: 0.0
                to: 3.0
                duration: Motion.dur(root.isOpposite ? 560 : 500)
                easing.type: Easing.Linear
            }
        }

        // Phase 2: Liquid capsule has landed — swap real AppDock orientation/position silently underneath
        ScriptAction {
            script: root.landed()
        }

        // Wait briefly for the newly positioned AppDock to paint its first frame
        PauseAnimation {
            duration: 60
        }

        // Phase 3: Cross-dissolve overlay out as the real Dock reveals underneath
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
