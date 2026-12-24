import QtQuick
import qs.Animations
import qs.Asura

// Single-pass GPU Signed Distance Field (SDF) liquid bar + popout surface.
// Features:
// - Adaptive HiDPI antialiasing via fwidth(d)
// - Pair-wise smin (zero triple-junction bulge) with Organic (L2.45) and Circular (L2) profiles
// - Wall smoothK clamped to barThickness - 2 so thick melt radii never distort thin bars
// - Optional continuous 1px SDF silhouette outline tracing bar + fillets + morphing popouts
// - Automatic vector fallback if ShaderEffect fails on exotic drivers
Item {
    id: root

    property color fillColor: Colors.m3Surface
    property real surfaceOpacity: 1.0
    property color borderColor: Qt.alpha(Colors.cfg.outlineVariant, 0.28)
    property real borderWidth: Config.effectiveBarOrganicOutlineEnabled ? 1.0 : 0.0
    property real barThickness: Config.effectiveBarThickness
    property bool meltEnabled: Config.effectiveBarMeltEnabled
    property real smoothK: meltEnabled ? Config.effectiveBarMeltRadius : 0.0
    property string meltStyle: Config.effectiveBarMeltStyle // "organic" | "circular"

    readonly property real clampedWallK: meltEnabled
        ? Math.min(Math.max(0.0, smoothK), Math.max(4.0, barThickness - 2.0))
        : 0.0

    // Geometry in parent coordinates (automatically shifted into local shader coordinates)
    property rect bar0Rect: Qt.rect(0, 0, 0, 0)
    property vector4d bar0Radii: Qt.vector4d(0, 0, 0, 0) // (TR, BR, BL, TL)
    property rect bar1Rect: Qt.rect(0, 0, 0, 0)
    property vector4d bar1Radii: Qt.vector4d(0, 0, 0, 0)
    property rect bar2Rect: Qt.rect(0, 0, 0, 0)
    property vector4d bar2Radii: Qt.vector4d(0, 0, 0, 0)

    property rect card0Rect: Qt.rect(0, 0, 0, 0)
    property vector4d card0Radii: Qt.vector4d(0, 0, 0, 0)
    property rect card1Rect: Qt.rect(0, 0, 0, 0)
    property vector4d card1Radii: Qt.vector4d(0, 0, 0, 0)

    property rect wall0Rect: Qt.rect(0, 0, 0, 0)
    property rect wall1Rect: Qt.rect(0, 0, 0, 0)
    property rect wall2Rect: Qt.rect(0, 0, 0, 0)

    readonly property bool shaderAvailable: sdfShader.status !== ShaderEffect.Error
    readonly property bool usingNativeCpp: _nativeItem !== null
    readonly property bool usingShader: !usingNativeCpp && shaderAvailable
    readonly property bool _physicsEnabled: Config.effectiveBarLiquidPhysicsEnabled && !Motion.reduce
    readonly property real _deformAmount: Config.effectiveBarLiquidIntensity
    property var _nativeItem: null

    function _toLocalVec(r) {
        if (!r || r.width <= 0.5 || r.height <= 0.5)
            return Qt.vector4d(0, 0, 0, 0);
        return Qt.vector4d(r.x - root.x, r.y - root.y, r.width, r.height);
    }

    function _toLocalRect(r) {
        if (!r || r.width <= 0.5 || r.height <= 0.5)
            return Qt.rect(0, 0, 0, 0);
        return Qt.rect(r.x - root.x, r.y - root.y, r.width, r.height);
    }

    // Native C++ Qt6 SceneGraph renderer (Asura.Liquid) when compiled; silent fallback to QML ShaderEffect otherwise
    Item {
        id: nativeHost
        anchors.fill: parent
        visible: root.usingNativeCpp
    }

    Component.onCompleted: {
        try {
            var qmlSrc = 'import QtQuick; import Asura.Liquid 1.0; AsuraLiquidSurface { '
                + 'anchors.fill: parent; '
                + 'fillColor: root.fillColor; '
                + 'surfaceOpacity: root.surfaceOpacity; '
                + 'borderColor: root.borderColor; '
                + 'borderWidth: root.borderWidth; '
                + 'barThickness: root.barThickness; '
                + 'meltEnabled: root.meltEnabled; '
                + 'smoothK: root.smoothK; '
                + 'meltStyle: root.meltStyle; '
                + 'physicsEnabled: root._physicsEnabled; '
                + 'deformAmount: root._deformAmount; '
                + 'bar0Rect: root._toLocalRect(root.bar0Rect); bar0Radii: root.bar0Radii; '
                + 'bar1Rect: root._toLocalRect(root.bar1Rect); bar1Radii: root.bar1Radii; '
                + 'bar2Rect: root._toLocalRect(root.bar2Rect); bar2Radii: root.bar2Radii; '
                + 'card0Rect: root._toLocalRect(root.card0Rect); card0Radii: root.card0Radii; '
                + 'card1Rect: root._toLocalRect(root.card1Rect); card1Radii: root.card1Radii; '
                + 'wall0Rect: root._toLocalRect(root.wall0Rect); wall1Rect: root._toLocalRect(root.wall1Rect); wall2Rect: root._toLocalRect(root.wall2Rect); '
                + '}';
            var item = Qt.createQmlObject(qmlSrc, nativeHost, "AsuraLiquidSurface");
            if (item) {
                root._nativeItem = item;
            }
        } catch (e) {
            root._nativeItem = null;
        }
    }

    ShaderEffect {
        id: sdfShader

        anchors.fill: parent
        visible: root.usingShader
        blending: true

        readonly property color fillColor: Qt.rgba(root.fillColor.r, root.fillColor.g, root.fillColor.b, Math.max(0.0, Math.min(1.0, root.surfaceOpacity)))
        readonly property color borderColor: Qt.rgba(root.borderColor.r, root.borderColor.g, root.borderColor.b, root.borderColor.a * Math.max(0.0, Math.min(1.0, root.surfaceOpacity)))
        readonly property vector4d surfaceParams: Qt.vector4d(
            Math.max(1.0, width),
            Math.max(1.0, height),
            root.meltEnabled ? Math.max(0.0, root.smoothK) : 0.0,
            root.meltStyle === "circular" ? 1.0 : 0.0
        )
        readonly property vector4d borderParams: Qt.vector4d(
            Math.max(0.0, root.borderWidth),
            root.clampedWallK,
            0.0,
            0.0
        )

        readonly property vector4d bar0Rect: root._toLocalVec(root.bar0Rect)
        readonly property vector4d bar0Radii: root.bar0Radii
        readonly property vector4d bar1Rect: root._toLocalVec(root.bar1Rect)
        readonly property vector4d bar1Radii: root.bar1Radii
        readonly property vector4d bar2Rect: root._toLocalVec(root.bar2Rect)
        readonly property vector4d bar2Radii: root.bar2Radii

        readonly property vector4d card0Rect: root._toLocalVec(root.card0Rect)
        readonly property vector4d card0Radii: root.card0Radii
        readonly property vector4d card1Rect: root._toLocalVec(root.card1Rect)
        readonly property vector4d card1Radii: root.card1Radii

        readonly property vector4d wall0Rect: root._toLocalVec(root.wall0Rect)
        readonly property vector4d wall1Rect: root._toLocalVec(root.wall1Rect)
        readonly property vector4d wall2Rect: root._toLocalVec(root.wall2Rect)

        fragmentShader: Qt.resolvedUrl("../Shaders/liquid_blob.frag.qsb")
    }

    // Automatic vector fallback if neither native C++ nor ShaderEffect is available
    Loader {
        id: fallbackLoader

        anchors.fill: parent
        active: !root.usingNativeCpp && !root.shaderAvailable
        visible: active

        sourceComponent: Item {
            opacity: Math.max(0.0, Math.min(1.0, root.surfaceOpacity))
            layer.enabled: opacity < 0.999

            component FallbackBox: Rectangle {
                property rect box: Qt.rect(0, 0, 0, 0)
                property vector4d rad: Qt.vector4d(0, 0, 0, 0)
                x: box.x - root.x
                y: box.y - root.y
                width: box.width
                height: box.height
                visible: width > 0.5 && height > 0.5
                color: Qt.rgba(root.fillColor.r, root.fillColor.g, root.fillColor.b, 1.0)
                topRightRadius: rad.x
                bottomRightRadius: rad.y
                bottomLeftRadius: rad.z
                topLeftRadius: rad.w
            }

            FallbackBox { box: root.bar0Rect; rad: root.bar0Radii }
            FallbackBox { box: root.bar1Rect; rad: root.bar1Radii }
            FallbackBox { box: root.bar2Rect; rad: root.bar2Radii }
            FallbackBox { box: root.card0Rect; rad: root.card0Radii }
            FallbackBox { box: root.card1Rect; rad: root.card1Radii }
        }
    }
}
