import QtQuick
import Quickshell
import qs.Animations
import qs.Asura
import qs.Components
import qs.Modules
import qs.Modules.Bar.Menus
import qs.Modules.Bar.Menus.ControlPanel
import qs.Modules.Clipboard
import qs.Modules.Launcher
import qs.Services
import "../../Animations/LiquidMath.js" as LiquidMath

// Unified fluid popout/menu host inspired by Ryoku Popout.qml + Caelestia PanelBg + Orpheus Body.qml.
// - Buds out of the clicked/hovered applet's anchor along the bar edge
// - Glides continuously along the bar & morphs size when switching menus while open
// - Applies pure-QML velocity spring inertia (LiquidSpring deformMatrix)
// - Crossfades between menus with zero layout reflow and latched close geometry
// - Outputs SDF blob geometry (with neck + burial) and a static Wayland input mask rect
Item {
    id: root

    // Edge this host grows out from: "top" | "bottom" | "left" | "right"
    property string edge: "top"
    // Which menu family this host serves: "all" | "controlpanel" | "center" | "popout"
    property string allowedMenus: "all"

    property real barThickness: Config.effectiveBarThickness
    property real smoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 0
    property bool weldToBar: Config.effectiveBarMeltEnabled
    property bool allowWallHug: true
    property real cardRadius: Math.round(Config.effectiveBarCapsuleRadius * 1.33)
    property real edgeGap: weldToBar ? 0 : 8
    property real edgeInset: 12
    property real minBound: 0
    property real maxBound: vertical ? height : width

    property string activeMenuName: ""
    property real anchorAlong: -1
    property real triggerSpan: 96
    property string pendingControlPanelTab: "dashboard"
    property bool hoverMenusEnabled: false
    property bool externalLauncherSearch: false
    readonly property var launcherItem: slotLauncher.loader.item

    // Theme colors forwarded to ControlPanel
    property color primary: Colors.cfg.primary
    property color secondary: Colors.cfg.secondary
    property color background: Colors.m3Surface
    property color surfaceContainer: Colors.m3SurfaceContainerHigh
    property color on_primary: Colors.cfg.on_primary
    property color textColor: Colors.cfg.text

    signal requestClose()
    signal requestToggleMenu(string menuName, string zone)
    signal requestOpenControlPanel(string tab)
    signal popoutHoverChanged(bool hovered)

    readonly property bool vertical: edge === "left" || edge === "right"

    function acceptsMenu(name) {
        if (!name || name === "")
            return false;
        if (allowedMenus === "all")
            return true;
        if (allowedMenus === "controlpanel")
            return name === "controlpanel" || name === "controlPanel";
        if (allowedMenus === "center")
            return name === "launcher" || name === "wallpaper" || name === "presets";
        if (allowedMenus === "popout")
            return name !== "controlpanel" && name !== "controlPanel" && name !== "launcher" && name !== "wallpaper" && name !== "presets";
        return false;
    }

    readonly property bool isOpen: acceptsMenu(activeMenuName)
    readonly property string displayedMenu: isOpen ? activeMenuName : _lastMenu
    readonly property bool isLargeMenu: displayedMenu === "controlpanel" || displayedMenu === "controlPanel" || displayedMenu === "launcher" || displayedMenu === "wallpaper" || displayedMenu === "presets"
    property string _lastMenu: ""

    // Animated open progress: 0 = retracted flush into bar, 1 = fully open
    property real prog: 0.0
    readonly property bool showing: isOpen || prog > 0.004

    // Latched geometry during close so teardown/resizes never jerk the closing melt
    property real _heldW: 360
    property real _heldH: 360
    property real _heldAlong: -1
    property bool _allowMorphAnim: false

    function fallbackMenuWidth(name) {
        switch (name) {
        case "controlpanel":
        case "controlPanel":
            return 1040;
        case "wallpaper":
        case "presets":
            return 900;
        case "launcher":
            return 440;
        case "player":
            return 400;
        default:
            return 360;
        }
    }

    function fallbackMenuHeight(name) {
        switch (name) {
        case "clipboard":
            return 480;
        case "volume":
            return AudioService.menuPreferredHeight > 0 ? AudioService.menuPreferredHeight : 380;
        case "bluetooth":
            return 450;
        case "wifi":
            return 440;
        case "battery":
            return 420;
        case "power":
            return 380;
        case "brightness":
            return 210;
        case "controlpanel":
        case "controlPanel":
            return 460;
        case "wallpaper":
        case "presets":
            return 360;
        case "player":
            return 485;
        case "launcher":
            return 382;
        default:
            return 400;
        }
    }

    function _slotLoaderFor(name) {
        switch (name) {
        case "controlpanel":
        case "controlPanel":
            return slotControlPanel.loader;
        case "launcher":
            return slotLauncher.loader;
        case "wallpaper":
            return slotWallpaper.loader;
        case "presets":
            return slotPresets.loader;
        case "player":
            return slotPlayer.loader;
        case "wifi":
            return slotWifi.loader;
        case "bluetooth":
            return slotBluetooth.loader;
        case "battery":
            return slotBattery.loader;
        case "power":
            return slotPower.loader;
        case "volume":
            return slotVolume.loader;
        case "brightness":
            return slotBrightness.loader;
        case "clipboard":
            return slotClipboard.loader;
        default:
            return null;
        }
    }

    readonly property real _measuredW: {
        var ldr = _slotLoaderFor(displayedMenu);
        if (ldr && ldr.item && ldr.item.implicitWidth > 0)
            return ldr.item.implicitWidth;
        return fallbackMenuWidth(displayedMenu);
    }

    readonly property real _measuredH: {
        var ldr = _slotLoaderFor(displayedMenu);
        if (ldr && ldr.item && ldr.item.implicitHeight > 0)
            return ldr.item.implicitHeight;
        return fallbackMenuHeight(displayedMenu);
    }

    // Clamp max width/height safely within monitor dimensions
    readonly property real _maxOpenW: Math.max(200, width - (vertical ? (barThickness + edgeGap + 24) : 24))
    readonly property real _maxOpenH: Math.max(160, height - (!vertical ? (barThickness + edgeGap + 24) : 24))

    readonly property real _targetW: Math.min(_maxOpenW, _measuredW)
    readonly property real _targetH: Math.min(_maxOpenH, _measuredH)
    readonly property real _resolvedAlong: {
        if (displayedMenu === "controlpanel" || displayedMenu === "controlPanel" || displayedMenu === "launcher" || displayedMenu === "wallpaper" || displayedMenu === "presets")
            return -1;
        return anchorAlong;
    }
    readonly property real _effectiveCenterAlong: {
        var span = vertical ? height : width;
        if (_resolvedAlong >= 0)
            return _resolvedAlong;
        return minBound + Math.max(0, maxBound - minBound) * 0.5;
    }

    // Animated live dimensions & glide anchor (snap when opening from closed, morph when switching while open)
    property real liveW: _targetW
    property real liveH: _targetH
    property real liveAlong: _effectiveCenterAlong

    Behavior on liveW {
        enabled: root._allowMorphAnim && root.isOpen && !Motion.reduce
        NumberAnimation {
            duration: root.isLargeMenu ? Motion.liquidLargeResize : Motion.liquidResize
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.liquidResizeCurve
        }
    }

    Behavior on liveH {
        enabled: root._allowMorphAnim && root.isOpen && !Motion.reduce
        NumberAnimation {
            duration: root.displayedMenu === "launcher"
                ? Motion.launcherResize
                : (root.isLargeMenu ? Motion.liquidLargeResize : Motion.liquidResize)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.displayedMenu === "launcher"
                ? Motion.launcherResizeCurve
                : Motion.liquidResizeCurve
        }
    }

    Behavior on liveAlong {
        enabled: root._allowMorphAnim && root.isOpen && !Motion.reduce
        NumberAnimation {
            duration: Motion.liquidSlide
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.liquidSlideCurve
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            _lastMenu = activeMenuName;
            // While closed, _allowMorphAnim is false so declarative liveW/liveH/liveAlong
            // snap instantaneously without breaking bindings; re-enable on the next tick for glides.
            if (prog <= 0.02) {
                _allowMorphAnim = false;
                liquidSpring.snapBaseline();
                Qt.callLater(function() {
                    if (root.isOpen)
                        root._allowMorphAnim = true;
                });
            } else {
                _allowMorphAnim = true;
            }
            _heldW = liveW;
            _heldH = liveH;
            _heldAlong = liveAlong;
            Qt.callLater(focusActiveMenu);
            focusRetryTimer.restart();
        } else {
            focusRetryTimer.stop();
            // Latch final resting geometry for monotonic close melt
            _heldW = liveW;
            _heldH = liveH;
            _heldAlong = liveAlong;
            _allowMorphAnim = false;
        }
    }

    onActiveMenuNameChanged: {
        if (isOpen) {
            _lastMenu = activeMenuName;
            Qt.callLater(focusActiveMenu);
            focusRetryTimer.restart();
        }
    }

    Timer {
        id: focusRetryTimer
        interval: 50
        repeat: false
        onTriggered: root.focusActiveMenu()
    }

    onLiveWChanged: if (isOpen) _heldW = liveW
    onLiveHChanged: if (isOpen) _heldH = liveH
    onLiveAlongChanged: if (isOpen) _heldAlong = liveAlong

    function focusActiveMenu() {
        if (!isOpen)
            return;
        if (activeMenuName === "launcher" && root.externalLauncherSearch)
            return;
        if (activeMenuName === "launcher" || activeMenuName === "wallpaper" || activeMenuName === "presets") {
            var ldr = _slotLoaderFor(activeMenuName);
            if (ldr && ldr.item) {
                if (typeof ldr.item.focusSearch === "function")
                    ldr.item.focusSearch();
                else if (typeof ldr.item.focusSearchInput === "function")
                    ldr.item.focusSearchInput();
                else
                    ldr.item.forceActiveFocus();
            }
        }
    }

    states: State {
        name: "open"
        when: root.isOpen
        PropertyChanges {
            root.prog: 1.0
        }
    }

    transitions: [
        Transition {
            to: "open"
            NumberAnimation {
                property: "prog"
                duration: root.isLargeMenu ? Motion.liquidLargeOpen : Motion.liquidOpen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.isLargeMenu ? Motion.liquidLargeOpenCurve : Motion.liquidOpenCurve
            }
        },
        Transition {
            from: "open"
            NumberAnimation {
                property: "prog"
                duration: root.isLargeMenu ? Motion.liquidLargeClose : Motion.liquidClose
                easing.type: root.isLargeMenu ? Motion.liquidLargeCloseCurve : Motion.liquidCloseCurve
            }
        }
    ]

    readonly property real _bodyOpenW: isOpen ? liveW : _heldW
    readonly property real _bodyOpenH: isOpen ? liveH : _heldH
    readonly property real _bodyAlong: isOpen ? liveAlong : _heldAlong
    // Static target depth (does NOT animate per-frame, preventing ShaderEffect quad resizes during morphs)
    readonly property real maxActiveDepth: showing
        ? (Math.max(vertical ? _targetW : _targetH, vertical ? _heldW : _heldH) * 1.12 + edgeGap)
        : 0

    // Optional native C++ zero-allocation popout layout engine (Asura.Liquid); automatic fallback to LiquidMath.js
    property var _nativeLayout: null
    readonly property bool usingNativeLayout: _nativeLayout !== null

    Component.onCompleted: {
        try {
            var qmlSrc = 'import QtQuick; import Asura.Liquid 1.0; AsuraPopoutLayout { '
                + 'edge: root.edge; '
                + 'span: root.vertical ? root.height : root.width; '
                + 'depth: root.vertical ? root.width : root.height; '
                + 'barThickness: root.barThickness; '
                + 'openW: root._bodyOpenW; '
                + 'openH: root._bodyOpenH; '
                + 'alongCenter: root._bodyAlong; '
                + 'prog: root.prog; '
                + 'weldToBar: root.weldToBar; '
                + 'smoothK: root.smoothK; '
                + 'cardRadius: root.cardRadius; '
                + 'edgeGap: root.edgeGap; '
                + 'edgeInset: root.edgeInset; '
                + 'minBound: root.minBound; '
                + 'maxBound: root.maxBound; '
                + 'allowWallHug: root.allowWallHug; '
                + 'triggerSpan: root.triggerSpan; '
                + '}';
            var obj = Qt.createQmlObject(qmlSrc, root, "AsuraPopoutLayout");
            if (obj)
                root._nativeLayout = obj;
        } catch (e) {
            root._nativeLayout = null;
        }
    }

    readonly property var _geom: root._nativeLayout ? null : LiquidMath.computePopoutGeometry({
        edge: root.edge,
        span: root.vertical ? root.height : root.width,
        depth: root.vertical ? root.width : root.height,
        barThickness: root.barThickness,
        openW: root._bodyOpenW,
        openH: root._bodyOpenH,
        alongCenter: root._bodyAlong,
        prog: root.prog,
        weldToBar: root.weldToBar,
        smoothK: root.smoothK,
        cardRadius: root.cardRadius,
        edgeGap: root.edgeGap,
        edgeInset: root.edgeInset,
        minBound: root.minBound,
        maxBound: root.maxBound,
        allowWallHug: root.allowWallHug,
        triggerSpan: root.triggerSpan
    })

    readonly property bool _geomVisible: _nativeLayout ? _nativeLayout.visible : _geom.visible
    readonly property real _clipX: _nativeLayout ? _nativeLayout.clipRect.x : _geom.clipX
    readonly property real _clipY: _nativeLayout ? _nativeLayout.clipRect.y : _geom.clipY
    readonly property real _clipW: _nativeLayout ? _nativeLayout.clipRect.width : _geom.clipW
    readonly property real _clipH: _nativeLayout ? _nativeLayout.clipRect.height : _geom.clipH

    // Outputs consumed by LiquidSurface (GPU SDF shader) and parent Wayland mask.
    // Driven strictly on the single VSync NumberAnimation clock (zero out-of-phase FrameAnimation jitter).
    readonly property rect blobCardRect: _geomVisible
        ? (_nativeLayout ? _nativeLayout.blobRect : Qt.rect(_geom.blobX, _geom.blobY, _geom.blobW, _geom.blobH))
        : Qt.rect(0, 0, 0, 0)
    readonly property vector4d blobCardRadii: _nativeLayout
        ? _nativeLayout.radii
        : Qt.vector4d(_geom.radii.tr, _geom.radii.br, _geom.radii.bl, _geom.radii.tl)
    readonly property bool hugStart: _geomVisible && (_nativeLayout ? _nativeLayout.hugStart : _geom.hugStart)
    readonly property bool hugEnd: _geomVisible && (_nativeLayout ? _nativeLayout.hugEnd : _geom.hugEnd)

    // Static Wayland input mask rect — drops immediately on close (zero 60Hz mask churn!)
    readonly property rect inputMaskRect: isOpen
        ? (_nativeLayout ? _nativeLayout.maskRect : Qt.rect(_geom.maskX, _geom.maskY, _geom.maskW, _geom.maskH))
        : Qt.rect(0, 0, 0, 0)

    readonly property bool bodyHovered: bodyHoverHandler.hovered

    LiquidSpring {
        id: liquidSpring

        // Disabled during popout animation to keep all geometry on a single VSync animation clock (zero CPU overhead)
        active: false
        trackX: root._clipX
        trackY: root._clipY
        trackW: root._clipW
        trackH: root._clipH
        pivotX: root.edge === "left" ? 0
              : root.edge === "right" ? root._bodyOpenW
              : root._bodyOpenW * 0.5
        pivotY: root.edge === "top" ? 0
              : root.edge === "bottom" ? root._bodyOpenH
              : root._bodyOpenH * 0.5
    }

    // Zero-reflow curtain clip: content renders at full open dimensions and is revealed smoothly
    Item {
        id: bodyClip

        x: root._clipX
        y: root._clipY
        width: root._clipW
        height: root._clipH
        clip: true
        visible: root._geomVisible

        // Swallow clicks inside the menu so dismissBackdrop never closes it
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        HoverHandler {
            id: bodyHoverHandler
            enabled: root.hoverMenusEnabled && root.isOpen
            onHoveredChanged: root.popoutHoverChanged(hovered)
        }

        Item {
            id: contentInner

            width: root._bodyOpenW
            height: root._bodyOpenH
            // Snapshot content to a single GPU texture ONLY during open/close motion; disabled at rest for crisp text
            layer.enabled: root.prog > 0.004 && root.prog < 0.996
            layer.smooth: true

            readonly property real _pSpring: root.prog <= 1.0
                ? Math.max(0.0, root.prog)
                : (1.0 + (root.prog - 1.0) * 0.55)
            readonly property real _slideDrift: (1.0 - _pSpring) * Math.min((root.vertical ? width : height) * 0.42, 130)

            // Caelestia-style physical slide-out locked 1:1 to prog (zero competing scale animation)
            x: root.edge === "right"
                ? ((bodyClip.width - width) + _slideDrift)
                : (root.edge === "left"
                    ? (-_slideDrift)
                    : ((bodyClip.width - width) * 0.5))
            y: root.edge === "bottom"
                ? ((bodyClip.height - height) + _slideDrift)
                : (root.edge === "top"
                    ? (-_slideDrift)
                    : ((bodyClip.height - height) * 0.5))

            opacity: root.isOpen ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation {
                    duration: root.isOpen ? Motion.dur(150) : Motion.dur(110)
                    easing.type: Easing.OutCubic
                }
            }

            // Dual-slot crossfade loader wrapper: fixed natural size prevents hidden menus from reflowing during morphs!
            component MenuSlot: Item {
                id: slot

                required property string menuId
                property bool persistent: false
                property bool _everLoaded: false
                property alias sourceComponent: slotLoader.sourceComponent
                readonly property alias loader: slotLoader
                readonly property bool selected: root.isOpen && (root.activeMenuName === menuId || (menuId === "controlpanel" && root.activeMenuName === "controlPanel"))
                readonly property bool isClosingSelf: !root.isOpen && root.showing && (root._lastMenu === menuId || (menuId === "controlpanel" && root._lastMenu === "controlPanel"))
                readonly property bool wantsVisible: selected || isClosingSelf

                // Anchor by center/top WITHOUT resizing to contentInner so hidden persistent menus (like ControlPanel)
                // NEVER reflow their entire layout tree every frame while another popout animates!
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                width: slotLoader.width
                height: slotLoader.height
                opacity: wantsVisible ? 1.0 : 0.0
                visible: opacity > 0.005
                enabled: selected
                z: selected ? 2 : 1

                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.crossfade
                        easing.type: Motion.crossfadeCurve
                    }
                }

                Loader {
                    id: slotLoader

                    asynchronous: true
                    width: item && item.implicitWidth > 0 ? Math.min(root._maxOpenW, item.implicitWidth) : root.fallbackMenuWidth(slot.menuId)
                    height: item && item.implicitHeight > 0 ? Math.min(root._maxOpenH, item.implicitHeight) : root.fallbackMenuHeight(slot.menuId)
                    active: root.acceptsMenu(slot.menuId) && ((slot.persistent && slot._everLoaded) || slot.selected || slot.isClosingSelf || slot.opacity > 0.005)
                    visible: slot.visible

                    onLoaded: {
                        if (slot.persistent)
                            Qt.callLater(function() { slot._everLoaded = true; });
                        if (slot.selected && (slot.menuId === "launcher" || slot.menuId === "wallpaper" || slot.menuId === "presets") && item) {
                            Qt.callLater(root.focusActiveMenu);
                            focusRetryTimer.restart();
                        }
                    }
                }
            }

            MenuSlot {
                id: slotControlPanel
                menuId: "controlpanel"
                persistent: true
                sourceComponent: Component {
                    ControlPanel {
                        visible: slotControlPanel.visible
                        primary: root.primary
                        secondary: root.secondary
                        background: root.background
                        surfaceContainer: root.surfaceContainer
                        on_primary: root.on_primary
                        text: root.textColor
                        activeTab: root.pendingControlPanelTab
                        onHideMenu: root.requestClose()
                    }
                }
            }

            MenuSlot {
                id: slotLauncher
                menuId: "launcher"
                persistent: true
                sourceComponent: Component {
                    AppLauncher {
                        isOpen: slotLauncher.selected
                        externalSearchBar: root.externalLauncherSearch
                        onRequestWallpaper: root.requestToggleMenu("wallpaper", "center")
                        onRequestPresets: root.requestToggleMenu("presets", "center")
                        onHideLauncher: root.requestClose()
                        onRequestOpenMenu: function(name, tab) {
                            root.requestClose();
                            if (tab && tab !== "")
                                root.requestOpenControlPanel(tab);
                            else
                                Qt.callLater(function() { root.requestToggleMenu(name, "center"); });
                        }
                    }
                }
            }

            MenuSlot {
                id: slotWallpaper
                menuId: "wallpaper"
                sourceComponent: Component {
                    WallpaperSelector {}
                }
            }

            MenuSlot {
                id: slotPresets
                menuId: "presets"
                sourceComponent: Component {
                    PresetSelector {}
                }
            }

            MenuSlot {
                id: slotPlayer
                menuId: "player"
                persistent: true
                sourceComponent: Component {
                    PlayerMenu {}
                }
            }

            MenuSlot {
                id: slotWifi
                menuId: "wifi"
                persistent: true
                sourceComponent: Component {
                    WifiMenu {}
                }
            }

            MenuSlot {
                id: slotBluetooth
                menuId: "bluetooth"
                persistent: true
                sourceComponent: Component {
                    BluetoothMenu {}
                }
            }

            MenuSlot {
                id: slotBattery
                menuId: "battery"
                persistent: true
                sourceComponent: Component {
                    BatteryMenu {}
                }
            }

            MenuSlot {
                id: slotPower
                menuId: "power"
                persistent: true
                sourceComponent: Component {
                    BarPowerMenu {}
                }
            }

            MenuSlot {
                id: slotVolume
                menuId: "volume"
                persistent: true
                sourceComponent: Component {
                    VolumeMenu {}
                }
            }

            MenuSlot {
                id: slotBrightness
                menuId: "brightness"
                persistent: true
                sourceComponent: Component {
                    BrightnessMenu {}
                }
            }

            MenuSlot {
                id: slotClipboard
                menuId: "clipboard"
                persistent: true
                sourceComponent: Component {
                    ClipboardMenu {
                        onHideMenu: root.requestClose()
                    }
                }
            }
        }
    }
}
