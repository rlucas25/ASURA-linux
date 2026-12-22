import QtQuick
import qs.Asura
import "LiquidMath.js" as LiquidMath

// Pure-QML velocity-driven underdamped spring deformation (Ryoku BlobRect / Caelestia PanelBg style).
// Runs a VSync-locked FrameAnimation ONLY while moving or settling; 0% CPU when idle.
QtObject {
    id: root

    property bool enabled: Config.effectiveBarLiquidPhysicsEnabled && !Motion.reduce
    property bool active: false
    property real deformAmount: Config.effectiveBarLiquidIntensity
    property real stiffness: 340.0
    property real damping: 22.0

    // Tracked geometry (center + size) driving the velocity impulse
    property real trackX: 0
    property real trackY: 0
    property real trackW: 0
    property real trackH: 0

    // Anchor pivot inside the transformed content item (e.g. top-center for top bar popout)
    property real pivotX: 0
    property real pivotY: 0

    readonly property matrix4x4 deformMatrix: _matrix
    readonly property real stretchX: _stretchX
    readonly property real stretchY: _stretchY
    readonly property bool settling: _frameAnim.running

    property matrix4x4 _matrix: Qt.matrix4x4()
    property real _stretchX: 1.0
    property real _stretchY: 1.0
    property var _state: LiquidMath.createSpringState()
    property bool _hasPrev: false
    property real _prevCx: 0
    property real _prevCy: 0
    property real _prevW: 0
    property real _prevH: 0

    function reset() {
        _frameAnim.running = false;
        LiquidMath.resetSpringState(_state);
        _hasPrev = false;
        _stretchX = 1.0;
        _stretchY = 1.0;
        _matrix = Qt.matrix4x4();
    }

    function snapBaseline() {
        _prevCx = trackX + trackW * 0.5;
        _prevCy = trackY + trackH * 0.5;
        _prevW = trackW;
        _prevH = trackH;
        _hasPrev = true;
    }

    function _wake() {
        if (!enabled || !active || deformAmount <= 0.0005) {
            if (_state.active || _frameAnim.running)
                reset();
            return;
        }
        if (!_frameAnim.running)
            _frameAnim.running = true;
    }

    function _syncMatrix() {
        if (!_state.active) {
            _stretchX = 1.0;
            _stretchY = 1.0;
            _matrix = Qt.matrix4x4();
            return;
        }
        _stretchX = _state.dm00;
        _stretchY = _state.dm11;
        var m = LiquidMath.buildAnchoredMatrix(_state.dm00, _state.dm01, _state.dm11, pivotX, pivotY);
        _matrix = Qt.matrix4x4(
            m[0],  m[1],  m[2],  m[3],
            m[4],  m[5],  m[6],  m[7],
            m[8],  m[9],  m[10], m[11],
            m[12], m[13], m[14], m[15]
        );
    }

    onEnabledChanged: {
        if (!enabled)
            reset();
    }

    onActiveChanged: {
        if (!active) {
            reset();
        } else {
            snapBaseline();
        }
    }

    onTrackXChanged: _wake()
    onTrackYChanged: _wake()
    onTrackWChanged: _wake()
    onTrackHChanged: _wake()

    property FrameAnimation _frameAnim: FrameAnimation {
        running: false
        onTriggered: {
            if (!root.enabled || !root.active || root.deformAmount <= 0.0005) {
                root.reset();
                return;
            }

            var cx = root.trackX + root.trackW * 0.5;
            var cy = root.trackY + root.trackH * 0.5;

            if (!root._hasPrev) {
                root._prevCx = cx;
                root._prevCy = cy;
                root._prevW = root.trackW;
                root._prevH = root.trackH;
                root._hasPrev = true;
                return;
            }

            var dt = frameTime;
            if (!isFinite(dt) || dt < 0.001)
                dt = 0.016;

            // Combine center translation velocity + gentle expansion/retraction impulse
            var rawVx = (cx - root._prevCx) / dt;
            var rawVy = (cy - root._prevCy) / dt;
            var expVx = ((root.trackW - root._prevW) / dt) * 0.35;
            var expVy = ((root.trackH - root._prevH) / dt) * 0.35;

            var velX = rawVx + (Math.abs(rawVx) > 20 ? 0 : expVx);
            var velY = rawVy + (Math.abs(rawVy) > 20 ? 0 : expVy);

            root._prevCx = cx;
            root._prevCy = cy;
            root._prevW = root.trackW;
            root._prevH = root.trackH;

            LiquidMath.stepLiquidSpring(root._state, velX, velY, dt, {
                deformAmount: root.deformAmount,
                stiffness: root.stiffness,
                damping: root.damping
            });

            root._syncMatrix();

            if (!root._state.active) {
                running = false;
            }
        }
    }
}
