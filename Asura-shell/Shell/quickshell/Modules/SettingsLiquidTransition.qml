import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Animations
import qs.Asura
import qs.Services

PanelWindow {
    id: root

    required property var screen
    property string mode: "opening" // "opening" | "closing"
    property real progress: mode === "opening" ? 0.0 : 0.76
    property real waveClock: 0.0
    property bool _emergeDone: false
    property bool _handoffStarted: false

    signal handoffReady()
    signal closeTakeoverReady()
    signal finished()

    WlrLayershell.namespace: "asura-settings-liquid-transition-" + (screen ? screen.name : "default")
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

    readonly property string barPos: Config.barPosition
    readonly property bool isHorizBar: barPos === "top" || barPos === "bottom"
    readonly property real barThickness: Math.max(24, Config.effectiveBarThickness)
    readonly property real barGap: (Config.cfg && Config.cfg.barFloating)
        ? Math.max(0, Number(Config.cfg.barMargin || 8))
        : 0
    readonly property real barEdgeOffset: barGap + barThickness
    readonly property bool barExclusive: (Config.cfg && Config.cfg.exclusiveMode !== false)
        && !(Config.cfg && Config.cfg.autoHide === true)

    readonly property real dirX: barPos === "left" ? 1.0 : (barPos === "right" ? -1.0 : 0.0)
    readonly property real dirY: barPos === "top" ? 1.0 : (barPos === "bottom" ? -1.0 : 0.0)

    readonly property int _anchorRev: SettingsService.barAnchorsRevision
    readonly property var _liveAnchor: {
        void(_anchorRev);
        return SettingsService.barAnchorFor(screen ? screen.name : "");
    }
    readonly property real screenAlongSpan: isHorizBar ? width : height
    readonly property int barMode: (Config.cfg && Config.cfg.barMode !== undefined) ? Number(Config.cfg.barMode) : 1
    readonly property real barAnchorAlong: {
        if (_liveAnchor && _liveAnchor.halfSpan > 1)
            return _clamp(_liveAnchor.centerAlong, 0, screenAlongSpan);
        return screenAlongSpan * 0.5;
    }
    readonly property real barPoolHalfSpan: {
        if (_liveAnchor && _liveAnchor.halfSpan > 1)
            return _liveAnchor.halfSpan;
        if (barMode === 1)
            return screenAlongSpan * 0.5;
        if (barMode === 0) {
            var ws = (Config.cfg && Config.cfg.widthS > 0) ? Math.min(1.0, Math.max(0.25, Number(Config.cfg.widthS))) : 0.7;
            return Math.max(40.0, screenAlongSpan * ws * 0.5);
        }
        return Math.max(60.0, Math.min(180.0, screenAlongSpan * 0.14));
    }
    readonly property real emergePoolHalfSpan: Math.min(barPoolHalfSpan, Math.max(120.0, targetHalfAlong * 0.36))

    // Exact inner liquid edge of the active bar segment facing the screen center
    readonly property real barOriginX: {
        if (barPos === "left") return barEdgeOffset;
        if (barPos === "right") return Math.max(0, width - barEdgeOffset);
        return barAnchorAlong;
    }
    readonly property real barOriginY: {
        if (barPos === "top") return barEdgeOffset;
        if (barPos === "bottom") return Math.max(0, height - barEdgeOffset);
        return barAnchorAlong;
    }

    // Offset from active bar segment center to screen center in shader's alongDir = (-dirY, dirX) frame
    readonly property real targetCenterU: (width * 0.5 - barOriginX) * (-dirY) + (height * 0.5 - barOriginY) * dirX

    // Target SettingsWindow rect (matches Hyprland's centered FloatingWindow)
    readonly property real targetW: Math.min(1200, Math.max(320, width - 40))
    readonly property real targetH: Math.min(700, Math.max(240, height - 40))
    readonly property real targetHalfAlong: isHorizBar ? (targetW * 0.5) : (targetH * 0.5)
    readonly property real targetHalfOut: isHorizBar ? (targetH * 0.5) : (targetW * 0.5)
    readonly property real targetCenterV: {
        var span = isHorizBar ? height : width;
        if (barExclusive) {
            return Math.max(targetHalfOut, (span - barEdgeOffset) * 0.5);
        }
        return Math.max(targetHalfOut, span * 0.5 - barEdgeOffset);
    }
    readonly property real targetRadius: Config.m3ContainerRadius

    function _clamp(v, lo, hi) {
        return Math.max(lo, Math.min(hi, v));
    }

    function _smoothstep(edge0, edge1, x) {
        if (edge1 === edge0) return x < edge0 ? 0.0 : 1.0;
        var t = _clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0);
        return t * t * (3.0 - 2.0 * t);
    }

    function _lerp(a, b, t) {
        return a + (b - a) * t;
    }

    // u in [0..0.76]: full liquid emergence & settle; u in [0.76..1.0]: synchronized handoff dissolve
    readonly property real u: _clamp(progress, 0.0, 1.0)
    readonly property real e: _clamp(u / 0.80, 0.0, 1.0)

    // Hydrodynamic rise out of submerged bar plane into exact center
    readonly property real travelE: {
        var rise = 1.0 - Math.pow(1.0 - e, 2.85);
        var drag = -0.10 * Math.sin(Math.min(1.0, e / 0.55) * Math.PI) * (1.0 - e);
        return _clamp(rise + drag, 0.0, 1.0);
    }

    // Adapt width, meniscus, and collar to a compact capsule-like emergence footprint across all modes
    readonly property real startHalfAlong: Math.min(targetHalfAlong * 0.34, Math.max(28.0, emergePoolHalfSpan * 0.88))
    readonly property real widthGrowE: _smoothstep(0.12, 0.74, e)
    readonly property real stretchPulse: Math.sin(_smoothstep(0.12, 0.74, e) * Math.PI)
    readonly property real slabCenterU: _lerp(0.0, targetCenterU, _smoothstep(0.08, 0.84, e))

    readonly property real slabHalfAlong: {
        var base = _lerp(startHalfAlong, targetHalfAlong, widthGrowE);
        return base * (1.0 - 0.055 * stretchPulse);
    }

    readonly property real slabHalfOut: {
        var base = _lerp(targetHalfOut * 0.42, targetHalfOut, _smoothstep(0.06, 0.70, e));
        return base * (1.0 + 0.13 * stretchPulse);
    }

    readonly property real startCenterV: -targetHalfOut * 0.44
    readonly property real slabCenterV: _lerp(startCenterV, targetCenterV, travelE)

    readonly property real slabRadius: {
        var liquidR = Math.max(targetRadius + 18.0, Math.min(48.0, Math.min(slabHalfAlong, slabHalfOut) * 0.35));
        return _lerp(liquidR, targetRadius, _smoothstep(0.45, 0.96, e));
    }

    // Viscoelastic semi-liquid flexibility of the emerging object itself (0.0 exact at e = 1.0)
    readonly property real liquidFlex: {
        var rise = _smoothstep(0.02, 0.24, e);
        var settle = 1.0 - _smoothstep(0.56, 0.98, e);
        return rise * settle;
    }

    // Bar liquid surface collar rising around the emerging slab
    readonly property real collarHeight: {
        var rise = _smoothstep(0.0, 0.18, e);
        var fall = 1.0 - _smoothstep(0.46, 0.78, e);
        return 30.0 * _clamp(emergePoolHalfSpan / 220.0, 0.65, 1.0) * rise * fall;
    }

    // Outward-traveling surface ripples along the bar during emergence & rupture
    readonly property real rippleAmp: {
        var rise = _smoothstep(0.08, 0.34, e);
        var fall = 1.0 - _smoothstep(0.58, 0.92, e);
        return 9.5 * rise * fall;
    }

    // Broad meniscus curtain gripping the trailing edge, then splitting into 3 asymmetric filaments
    readonly property real kScale: _clamp(emergePoolHalfSpan / 280.0, 0.56, 1.0)
    readonly property real kMeniscus: {
        var grow = _smoothstep(0.04, 0.32, e);
        var snap = 1.0 - _smoothstep(0.44, 0.68, e);
        return 134.0 * kScale * grow * snap;
    }

    readonly property real filamentSplit: _smoothstep(0.30, 0.64, e)

    // Two elongated recoil droplets snapping back into the bar surface after filament rupture
    readonly property real recoilLife: Math.sin(_smoothstep(0.44, 0.78, e) * Math.PI)
    readonly property real recoilDist: _lerp(Math.min(115.0, targetCenterV * 0.24), 4.0, _smoothstep(0.46, 0.78, e))

    // Primary accent tension highlight peaking at meniscus stretch & filament rupture, fading to 0 at handoff
    readonly property real accentGlow: {
        var glowIn = _smoothstep(0.06, 0.34, e);
        var glowOut = 1.0 - _smoothstep(0.56, 0.96, e);
        return glowIn * glowOut;
    }

    // Overlay alpha: solid during entire emergence (0..0.76), smooth crossfade ONLY during 0.76..1.0
    readonly property real overlayOpacity: {
        if (mode === "opening") {
            var fadeIn = _smoothstep(0.0, 0.04, u);
            var fadeOut = 1.0 - _smoothstep(0.76, 1.0, u);
            return fadeIn * fadeOut;
        }
        // Closing: starts at u = 0.76 (100% opaque settled frame) and dissolves gently at u -> 0
        return _smoothstep(0.0, 0.06, u);
    }

    function _tryStartHandoffDissolve() {
        if (root.mode !== "opening" || !root._emergeDone || root._handoffStarted)
            return;
        if (!SettingsService.windowReady)
            return;
        root._handoffStarted = true;
        handoffAnim.from = 0.76;
        handoffAnim.to = 1.0;
        handoffAnim.duration = Motion.dur(170);
        handoffAnim.restart();
    }

    function play(newMode) {
        emergeAnim.stop();
        handoffAnim.stop();
        closeAnim.stop();
        closeTakeoverTimer.stop();

        root.mode = newMode || "opening";
        root._emergeDone = false;
        root._handoffStarted = false;

        if (root.mode === "opening") {
            root.progress = 0.0;
            emergeAnim.from = 0.0;
            emergeAnim.to = 0.76;
            emergeAnim.duration = Motion.dur(490);
            emergeAnim.restart();
        } else {
            root.progress = 0.76;
            closeTakeoverTimer.restart();
        }
    }

    FrameAnimation {
        running: root.visible
        onTriggered: {
            root.waveClock += Math.min(0.05, Math.max(0.004, frameTime));
        }
    }

    Connections {
        target: SettingsService
        function onWindowReadyChanged() {
            root._tryStartHandoffDissolve();
        }
    }

    NumberAnimation {
        id: emergeAnim
        target: root
        property: "progress"
        easing.type: Easing.Linear
        onFinished: {
            root._emergeDone = true;
            root.handoffReady();
            root._tryStartHandoffDissolve();
        }
    }

    NumberAnimation {
        id: handoffAnim
        target: root
        property: "progress"
        easing.type: Easing.Linear
        onFinished: {
            root.finished();
        }
    }

    Timer {
        id: closeTakeoverTimer
        interval: 24
        repeat: false
        onTriggered: {
            root.closeTakeoverReady();
            closeAnim.from = 0.76;
            closeAnim.to = 0.0;
            closeAnim.duration = Motion.dur(480);
            closeAnim.restart();
        }
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "progress"
        easing.type: Easing.Linear
        onFinished: {
            root.finished();
        }
    }

    Component.onCompleted: {
        play(root.mode);
    }

    ShaderEffect {
        id: detachShader
        anchors.fill: parent
        opacity: root.overlayOpacity
        visible: opacity > 0.002 && width > 0 && height > 0

        readonly property color fillColor: Qt.rgba(Colors.m3Surface.r, Colors.m3Surface.g, Colors.m3Surface.b, 1.0)
        readonly property color borderColor: Qt.alpha(Colors.cfg.outlineVariant, 0.28)
        readonly property color accentColor: Colors.cfg.primary
        readonly property vector4d params0: Qt.vector4d(width, height, root.slabRadius, root.kMeniscus)
        readonly property vector4d frameOriginDir: Qt.vector4d(root.barOriginX, root.barOriginY, root.dirX, root.dirY)
        readonly property vector4d slabParams: Qt.vector4d(root.slabCenterV, root.slabHalfAlong, root.slabHalfOut, root.liquidFlex)
        readonly property vector4d poolParams: Qt.vector4d(root.collarHeight, root.rippleAmp, root.filamentSplit, root.waveClock)
        readonly property vector4d fxParams: Qt.vector4d(0.0, Config.effectiveBarOrganicOutlineEnabled ? 1.0 : 0.0, root.recoilLife, root.recoilDist)
        readonly property vector4d barBounds: Qt.vector4d(root.emergePoolHalfSpan, root.slabCenterU, Config.effectiveBarOpacity, Config.effectiveGeneralOpacity)

        fragmentShader: Qt.resolvedUrl("../Shaders/liquid_emerge_v3.frag.qsb")
    }
}
