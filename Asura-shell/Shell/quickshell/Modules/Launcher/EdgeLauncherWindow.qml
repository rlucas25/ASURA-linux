import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Animations
import qs.Asura
import qs.Components
import qs.Modules
import qs.Services
import "../../Animations/LiquidMath.js" as LiquidMath

// Standalone edge-attached liquid Launcher window.
// Used automatically on any monitor where neither Dock nor Bar occupies the configured launcher edge
// (e.g. secondary monitor with dockMonitorMode="primary" and launcherPosition="bottom").
PanelWindow {
    id: root

    required property var screen
    readonly property string screenName: screen ? screen.name : ""

    readonly property bool isOpen: AppLauncherState.launcherVisible
        && AppLauncherState.activeScreenName === root.screenName
        && AppLauncherState.activeHostType === "standalone"
    readonly property string activeOverlayView: AppLauncherState.activeView || "launcher"

    // Reactive per-screen target so hover-to-open tracks config, dock, and bar changes immediately
    readonly property var _screenTarget: {
        var _pos = Config.effectiveLauncherPosition;
        var _barPos = Config.barPosition;
        var _dockPos = Config.dockPosition;
        var _dockEn = Config.dockEnabled;
        var _dockMon = Config.dockMonitorMode;
        return AppLauncherState.resolveTargetForScreen(root.screenName);
    }
    readonly property bool hoverMenusEnabled: Boolean(Config.cfg && Config.cfg.barHoverMenusEnabled === true)
    readonly property bool hoverTriggerEnabled: hoverMenusEnabled
        && !DesktopWidgetService.diyModeActive
        && _screenTarget.host === "standalone"
        && _screenTarget.edge !== Config.barPosition
        && !(DockService.shouldShowOnScreen(root.screenName) && _screenTarget.edge === Config.dockPosition)
    readonly property string targetEdge: _screenTarget.edge || "bottom"
    readonly property bool isVerticalTarget: targetEdge === "left" || targetEdge === "right"
    property bool openedByHover: false

    property string _latchedEdge: "bottom"
    readonly property string edge: isOpen ? (AppLauncherState.activeEdge || "bottom") : _latchedEdge
    readonly property bool isVerticalEdge: edge === "left" || edge === "right"

    property real prog: 0.0
    readonly property bool showing: isOpen || prog > 0.004

    WlrLayershell.namespace: "asura-edge-launcher-" + screenName
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    // Keep the surface mapped with an empty input mask while closed so Hyprland never runs
    // layersIn/layersOut (popin) or asynchronous Wayland configure jumps when opening.
    visible: true
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    implicitWidth: screen ? screen.width : 1920
    implicitHeight: screen ? screen.height : 1080
    readonly property real monW: width > 1 ? width : (screen ? screen.width : 1920)
    readonly property real monH: height > 1 ? height : (screen ? screen.height : 1080)

    Item {
        id: emptyMaskItem
        width: 0
        height: 0
        enabled: false
    }

    Item {
        id: fullMaskItem
        anchors.fill: parent
        enabled: false
    }

    // Thin centered hot-edge hover sensor (active ONLY when hoverMenusEnabled and this edge is standalone)
    Item {
        id: edgeHoverTrigger
        z: 10
        visible: root.hoverTriggerEnabled
        readonly property real stripSpan: Math.max(240, Math.round((root.isVerticalTarget ? root.monH : root.monW) * 0.28))
        x: root.isVerticalTarget
            ? (root.targetEdge === "left" ? 0 : (root.monW - 6))
            : Math.round((root.monW - stripSpan) * 0.5)
        y: root.isVerticalTarget
            ? Math.round((root.monH - stripSpan) * 0.5)
            : (root.targetEdge === "top" ? 0 : (root.monH - 6))
        width: root.isVerticalTarget ? 6 : stripSpan
        height: root.isVerticalTarget ? stripSpan : 6

        HoverHandler {
            id: triggerHoverHandler
            enabled: root.hoverTriggerEnabled
            onHoveredChanged: {
                if (hovered) {
                    hoverCloseTimer.stop();
                    if (!root.isOpen)
                        hoverOpenTimer.restart();
                } else {
                    hoverOpenTimer.stop();
                    root._maybeScheduleHoverClose();
                }
            }
        }
    }

    Timer {
        id: hoverOpenTimer
        interval: 130
        repeat: false
        onTriggered: {
            if (root.hoverTriggerEnabled && triggerHoverHandler.hovered && !root.isOpen) {
                root.openedByHover = true;
                AppLauncherState.markHostOpen(root.screenName, "standalone", root.targetEdge, "launcher");
            }
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: 260
        repeat: false
        onTriggered: {
            if (root.openedByHover && root.isOpen
                && !triggerHoverHandler.hovered
                && !bodyHoverHandler.hovered
                && !(launcherContent && (launcherContent.isSearching || launcherContent.gridMode))) {
                root.close();
            }
        }
    }

    function _maybeScheduleHoverClose() {
        if (root.openedByHover && root.isOpen
            && !triggerHoverHandler.hovered
            && !bodyHoverHandler.hovered
            && !(launcherContent && (launcherContent.isSearching || launcherContent.gridMode))) {
            hoverCloseTimer.restart();
        } else {
            hoverCloseTimer.stop();
        }
    }

    mask: Region {
        item: root.isOpen ? fullMaskItem : (root.hoverTriggerEnabled ? edgeHoverTrigger : emptyMaskItem)
    }

    function close() {
        hoverOpenTimer.stop();
        hoverCloseTimer.stop();
        root.openedByHover = false;
        if (root.isOpen)
            AppLauncherState.clearHostOpen(root.screenName, "standalone");
    }

    onIsOpenChanged: {
        if (isOpen) {
            _latchedEdge = AppLauncherState.activeEdge || "bottom";
            hoverOpenTimer.stop();
            hoverCloseTimer.stop();
            MenuService.registerMenuOpen(root);
            edgeCloseAnim.stop();
            edgeOpenAnim.restart();
            Qt.callLater(function() {
                if (root.isOpen && launcherContent && typeof launcherContent.focusSearch === "function")
                    launcherContent.focusSearch();
            });
        } else {
            hoverOpenTimer.stop();
            hoverCloseTimer.stop();
            root.openedByHover = false;
            MenuService.unregisterMenuOpen(root);
            edgeOpenAnim.stop();
            edgeCloseAnim.restart();
        }
    }

    Component.onCompleted: {
        if (isOpen) {
            _latchedEdge = AppLauncherState.activeEdge || "bottom";
            MenuService.registerMenuOpen(root);
            edgeOpenAnim.restart();
            Qt.callLater(function() {
                if (root.isOpen && launcherContent && typeof launcherContent.focusSearch === "function")
                    launcherContent.focusSearch();
            });
        }
    }

    Component.onDestruction: {
        MenuService.unregisterMenuOpen(root);
    }

    NumberAnimation {
        id: edgeOpenAnim
        target: root
        property: "prog"
        to: 1.0
        duration: Motion.launcherOpen
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.launcherOpenCurve
    }

    NumberAnimation {
        id: edgeCloseAnim
        target: root
        property: "prog"
        to: 0.0
        duration: Motion.launcherClose
        easing.type: Motion.launcherCloseCurve
    }

    readonly property real smoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 0
    readonly property real cardRadius: Config.effectiveBarMeltEnabled
        ? Math.max(Config.m3ContainerRadius, Math.round(Config.effectiveBarCapsuleRadius * 1.33))
        : Config.m3ContainerRadius

    readonly property var _activeOverlayItem: root.activeOverlayView === "wallpaper"
        ? edgeWallpaperLoader.item
        : (root.activeOverlayView === "presets" ? edgePresetsLoader.item : launcherContent)
    readonly property real openW: Math.min(
        Math.max(320, root.monW - 32),
        (_activeOverlayItem && _activeOverlayItem.implicitWidth > 60)
            ? _activeOverlayItem.implicitWidth
            : ((root.activeOverlayView === "wallpaper" || root.activeOverlayView === "presets") ? 1050 : 517)
    )
    readonly property real openH: Math.min(
        Math.max(110, root.monH - 32),
        (_activeOverlayItem && _activeOverlayItem.implicitHeight > 60)
            ? _activeOverlayItem.implicitHeight
            : ((root.activeOverlayView === "wallpaper" || root.activeOverlayView === "presets") ? 395 : 420)
    )
    property real liveOpenW: openW
    property real liveOpenH: openH

    Behavior on liveOpenW {
        enabled: root.isOpen && root.prog > 0.7 && !Motion.reduce
        NumberAnimation {
            duration: Motion.launcherResize
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.launcherResizeCurve
        }
    }

    Behavior on liveOpenH {
        enabled: root.isOpen && root.prog > 0.7 && !Motion.reduce
        NumberAnimation {
            duration: Motion.launcherResize
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.launcherResizeCurve
        }
    }

    readonly property var geom: LiquidMath.computePopoutGeometry({
        edge: root.edge,
        span: root.isVerticalEdge ? root.monH : root.monW,
        depth: root.isVerticalEdge ? root.monW : root.monH,
        barThickness: 0,
        openW: root.liveOpenW,
        openH: root.liveOpenH,
        alongCenter: -1,
        prog: root.prog,
        weldToBar: Config.effectiveBarMeltEnabled,
        smoothK: root.smoothK,
        cardRadius: root.cardRadius,
        edgeGap: Config.effectiveBarMeltEnabled ? 0 : 10,
        edgeInset: 12,
        minBound: 0,
        maxBound: root.isVerticalEdge ? root.monH : root.monW,
        allowWallHug: false,
        triggerSpan: 180
    })

    // Click-outside dismiss
    MouseArea {
        anchors.fill: parent
        enabled: root.isOpen
        onClicked: root.close()
    }

    // Native C++ / GPU SDF liquid surface with concave organic fillets welded to the bare screen edge
    LiquidSurface {
        id: edgeLiquidBg
        visible: root.showing

        readonly property real activeDepth: Math.ceil((root.isVerticalEdge
            ? Math.max(root.openW, root.liveOpenW, root.geom ? root.geom.blobW : 0)
            : Math.max(root.openH, root.liveOpenH, root.geom ? root.geom.blobH : 0)) * 1.10 + root.smoothK + 56)
        x: root.edge === "right" ? Math.max(0, Math.floor(root.monW - activeDepth)) : 0
        y: root.edge === "bottom" ? Math.max(0, Math.floor(root.monH - activeDepth)) : 0
        width: root.isVerticalEdge ? Math.min(root.monW, activeDepth) : root.monW
        height: root.isVerticalEdge ? root.monH : Math.min(root.monH, activeDepth)

        fillColor: Colors.m3Surface
        surfaceOpacity: Config.effectiveGeneralOpacity * Math.max(0.0, Math.min(1.0, root.prog * 4.0))
        barThickness: 36
        meltEnabled: Config.effectiveBarMeltEnabled
        smoothK: root.smoothK
        meltStyle: Config.effectiveBarMeltStyle

        bar0Rect: root.geom.visible
            ? Qt.rect(root.geom.blobX, root.geom.blobY, root.geom.blobW, root.geom.blobH)
            : Qt.rect(0, 0, 0, 0)
        bar0Radii: Qt.vector4d(root.geom.radii.tr, root.geom.radii.br, root.geom.radii.bl, root.geom.radii.tl)

        // Screen bezel weld wall 1px outside the active edge -> concave organic fillets
        wall0Rect: {
            if (!Config.effectiveBarMeltEnabled)
                return Qt.rect(0, 0, 0, 0);
            if (root.edge === "bottom")
                return Qt.rect(0, root.monH + 1, root.monW, 32);
            if (root.edge === "top")
                return Qt.rect(0, -33, root.monW, 32);
            if (root.edge === "left")
                return Qt.rect(-33, 0, 32, root.monH);
            return Qt.rect(root.monW + 1, 0, 32, root.monH);
        }
    }

    Item {
        id: contentClip
        visible: root.showing && root.geom.visible
        clip: true
        x: root.geom.clipX
        y: root.geom.clipY
        width: Math.max(0, root.geom.clipW)
        height: Math.max(0, root.geom.clipH)

        // Absorb clicks inside the launcher panel
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: root.openedByHover = false
        }

        HoverHandler {
            id: bodyHoverHandler
            enabled: root.isOpen
            onHoveredChanged: {
                if (hovered)
                    hoverCloseTimer.stop();
                else
                    root._maybeScheduleHoverClose();
            }
        }

        AppLauncher {
            id: launcherContent
            visible: root.activeOverlayView === "launcher"
            isOpen: root.isOpen && root.activeOverlayView === "launcher"
            searchAtBottom: root.edge === "bottom"
            layer.enabled: root.prog > 0.004 && root.prog < 0.996
            layer.smooth: true
            x: (parent.width - width) * 0.5
            y: root.edge === "bottom"
                ? (parent.height - height)
                : (root.edge === "top" ? 0 : (parent.height - height) * 0.5)
            opacity: Math.max(0.0, Math.min(1.0, (root.prog - 0.14) / 0.52))

            onHideLauncher: root.close()
            onRequestWallpaper: {
                MenuService.toggleWallpaperRequested(root.screenName);
            }
            onRequestPresets: {
                MenuService.togglePresetsRequested(root.screenName);
            }
            onRequestOpenMenu: function(name, tab) {
                root.close();
                if (name === "controlpanel")
                    MenuService.toggleControlPanelRequested(root.screenName);
                else
                    MenuService.toggleRightMenuRequested(name, root.screenName);
            }
        }

        Loader {
            id: edgeWallpaperLoader
            asynchronous: true
            active: root.showing && root.activeOverlayView === "wallpaper"
            visible: active
            width: Math.min(root.monW - 32, item ? item.implicitWidth : 1050)
            height: Math.min(root.monH - 32, item ? item.implicitHeight : 395)
            x: (parent.width - width) * 0.5
            y: root.edge === "bottom"
                ? (parent.height - height)
                : (root.edge === "top" ? 0 : (parent.height - height) * 0.5)
            opacity: Math.max(0.0, Math.min(1.0, (root.prog - 0.14) / 0.52))

            onLoaded: {
                if (root.isOpen && item) {
                    Qt.callLater(function() {
                        if (!item) return;
                        if (typeof item.focusSearchInput === "function")
                            item.focusSearchInput();
                        else
                            item.forceActiveFocus();
                    });
                }
            }

            sourceComponent: Component {
                WallpaperSelector {}
            }
        }

        Loader {
            id: edgePresetsLoader
            asynchronous: true
            active: root.showing && root.activeOverlayView === "presets"
            visible: active
            width: Math.min(root.monW - 32, item ? item.implicitWidth : 1050)
            height: Math.min(root.monH - 32, item ? item.implicitHeight : 395)
            x: (parent.width - width) * 0.5
            y: root.edge === "bottom"
                ? (parent.height - height)
                : (root.edge === "top" ? 0 : (parent.height - height) * 0.5)
            opacity: Math.max(0.0, Math.min(1.0, (root.prog - 0.14) / 0.52))

            onLoaded: {
                if (root.isOpen && item) {
                    Qt.callLater(function() {
                        if (!item) return;
                        item.forceActiveFocus();
                        if (typeof item.focusSearchInput === "function")
                            item.focusSearchInput();
                    });
                }
            }

            sourceComponent: Component {
                PresetSelector {}
            }
        }
    }
}
