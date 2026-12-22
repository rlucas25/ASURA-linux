import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Animations
import qs.Asura
import qs.Components
import qs.Modules
import qs.Modules.Bar.Menus
import qs.Modules.Bar.Menus.ControlPanel
import qs.Modules.Bar.Applets
import qs.Modules.Clipboard
import qs.Modules.DesktopWidgets
import qs.Modules.Launcher
import qs.Services
import "../DesktopWidgets/EditModeMath.js" as EditMath

PanelWindow {
    id: root

    property string barPosition: (Config.barPosition && Config.barPosition !== "") ? Config.barPosition : "top"
    readonly property bool isVertical: false
    readonly property bool isHorizontal: true
    readonly property int barThickness: Config.effectiveBarThickness
    property int mode
    property real bgOpacity: -1
    property real widthStages
    property bool exclusiveMode: (Config.cfg && Config.cfg.exclusiveMode !== undefined) ? Config.cfg.exclusiveMode : true
    property bool autoHide: (Config.cfg && Config.cfg.autoHide !== undefined) ? Config.cfg.autoHide : false
    property bool mouseInBar: false
    readonly property bool isBarLauncherOwner: AppLauncherState.resolveTargetForScreen(root.screenName).host === "bar"
    readonly property bool isBarIntegratedLauncher: root.activeMenuName === "launcher" && root.isBarLauncherOwner
    readonly property bool isExternalLauncherOpen: AppLauncherState.launcherVisible && AppLauncherState.activeHostType !== "bar"
    readonly property bool isDefaultLauncher: isBarLauncherOwner
    readonly property bool isMouseOverBar: barHoverHandler.hovered || (typeof iconsSectionHoverHandler !== "undefined" && iconsSectionHoverHandler && iconsSectionHoverHandler.hovered)
    property string activeMenuName: ""
    property string activeMenuZone: ""
    property string lastMenuName: "controlpanel"
    property string lastMenuZone: "center"
    readonly property string displayedMenuName: (activeMenuName !== "") ? activeMenuName : lastMenuName
    readonly property string displayedMenuZone: (activeMenuZone !== "") ? activeMenuZone : lastMenuZone
    readonly property bool leftOpen: activeMenuName !== "" && activeMenuZone === "left"
    readonly property bool centerOpen: activeMenuName !== "" && activeMenuZone === "center"
    readonly property bool rightOpen: activeMenuName !== "" && activeMenuZone === "right"
    property bool controlPanelOpen: activeMenuName === "controlpanel"
    property bool launcherOpen: activeMenuName === "launcher"
    property bool wallpaperSelectorOpen: activeMenuName === "wallpaper"
    property bool presetSelectorOpen: activeMenuName === "presets"
    property bool playerMenuOpen: activeMenuName === "player"
    property string centerViewMode: "player"
    property string _preRingViewMode: ""
    property string rightMenuType: activeMenuZone === "right" ? activeMenuName : lastMenuName
    property string lastRightMenuType: lastMenuName
    property bool trayMenuOpen: false
    readonly property bool anyMenuOpen: activeMenuName !== "" || trayMenuOpen
    readonly property bool barNaturallyRevealed: (!autoHide || mouseInBar || (anyMenuOpen && activeMenuName !== "launcher") || DesktopWidgetService.diyModeActive)
    readonly property bool barRevealed: (!autoHide || mouseInBar || anyMenuOpen || DesktopWidgetService.diyModeActive)
    onBarNaturallyRevealedChanged: AppLauncherState.setBarVisible(root.screenName, barNaturallyRevealed)
    onScreenNameChanged: AppLauncherState.setBarVisible(root.screenName, barNaturallyRevealed)
    readonly property real barSlideOffset: {
        if (barRevealed)
            return 0;

        var offset = root.barThickness + 20;
        if (root.barPosition === "bottom")
            return offset;

        return -offset;
    }
    property real barSlideX: 0
    property real barSlideY: barSlideOffset
    property real relocateProgress: 0.0
    readonly property real totalBarSlideY: root.barSlideY
    readonly property real relocateContentAlpha: Math.max(0.0, Math.min(1.0, 1.0 - root.relocateProgress))
    readonly property bool isAnyMenuOpenOrClosing: anyMenuOpen || liquidPopoutHost.showing
    property real activeAppletCenterX: -1
    property real activeAppletSpan: 96
    property bool menuOpenedByHover: false
    property bool popoutBodyTouched: false
    property var _widgetItems: ({})
    readonly property real activeSmoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 0

    function registerWidgetItem(key, item) {
        if (key && item)
            _widgetItems[key] = item;
    }

    function unregisterWidgetItem(key, item) {
        if (key && _widgetItems[key] === item)
            delete _widgetItems[key];
    }

    function resolveAppletAnchor(menuName, zone, sourceItem) {
        if (menuName === "controlpanel" || menuName === "controlPanel" || menuName === "launcher" || menuName === "wallpaper" || menuName === "presets") {
            root.activeAppletCenterX = -1;
            root.activeAppletSpan = 160;
            return;
        }
        var targetItem = sourceItem || _widgetItems[menuName] || null;
        if (targetItem && typeof targetItem.mapToItem === "function") {
            var pt = targetItem.mapToItem(barEditStage, targetItem.width * 0.5, 0);
            if (isFinite(pt.x)) {
                root.activeAppletCenterX = pt.x;
                root.activeAppletSpan = Math.max(36, Math.min(84, targetItem.width + 10));
                return;
            }
        }
        var barLeft = (root.monW - root.contentWidth) * 0.5;
        if (zone === "left")
            root.activeAppletCenterX = barLeft + 180;
        else if (zone === "center")
            root.activeAppletCenterX = -1;
        else
            root.activeAppletCenterX = barLeft + root.contentWidth - 180;
        root.activeAppletSpan = 96;
    }
    property real contentSpan: mode == 0 ? (screen.width * widthStages) : screen.width
    Behavior on contentSpan {
        NumberAnimation {
            duration: Motion.liquidResize
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.liquidResizeCurve
        }
    }
    property real contentWidth: root.contentSpan
    property real contentHeight: root.barThickness
    readonly property int islandCapsuleRadius: mode !== 1 ? Math.min(Math.round(root.barThickness / 2), Config.effectiveBarCapsuleRadius) : 0
    readonly property int safeIslandMeltSize: Math.max(0, Math.min(Config.effectiveBarMeltRadius, root.barThickness - root.islandCapsuleRadius) + 5)
    readonly property int safeCapsuleMeltSize: Math.max(0, Math.min(Config.effectiveBarMeltRadius, root.barThickness - Config.effectiveBarCapsuleRadius) + 5)
    property color backgroundBar: mode <= 1 ? "transparent" : root.barBackground
    property color primary: Colors.cfg.primary
    property color secondary: Colors.cfg.secondary
    property color tertiary: Colors.cfg.tertiary
    property color background: Colors.m3Surface
    property color surface: Colors.m3SurfaceContainer
    property color surfaceContainer: Colors.m3SurfaceContainerHigh
    property color surfaceVariant: Colors.m3SurfaceContainerHigh
    property color borderCol: Colors.cfg.border
    property color on_primary: Colors.cfg.on_primary
    property color text: Colors.cfg.text
    property color textSecondary: Colors.cfg.textSecondary
    property color textBright: Colors.cfg.textBright
    property color warning: Colors.cfg.warning
    property color error: Colors.cfg.error
    property color success: Colors.cfg.success
    readonly property bool hasLeftApplets: {
        var groups = BarAppletService.getGroupedApplets(BarAppletService.leftApplets);
        if (!groups || groups.length === 0)
            return false;

        return leftElementsLayout.implicitWidth > 0 || leftElementsLayout.children.length > 1;
    }
    readonly property bool hasCenterApplets: {
        var groups = BarAppletService.getGroupedApplets(BarAppletService.centerApplets);
        if (!groups || groups.length === 0)
            return false;

        return centerElementsLayout.implicitWidth > 0 || centerElementsLayout.children.length > 1;
    }
    readonly property bool hasRightApplets: {
        var groups = BarAppletService.getGroupedApplets(BarAppletService.rightApplets);
        if (!groups || groups.length === 0)
            return false;

        return rightElementsLayout.implicitWidth > 0 || rightElementsLayout.children.length > 1;
    }
    property string pendingControlPanelTab: "dashboard"
    readonly property real barOpacity: (root.bgOpacity >= 0) ? root.bgOpacity : Config.effectiveBarOpacity
    readonly property color solidBackground: Qt.rgba(root.background.r, root.background.g, root.background.b, 1)
    readonly property color barBackground: solidBackground
    property alias color1: root.primary
    property alias color2: root.secondary
    property alias textColor: root.text
    property alias foreground: root.on_primary
    property alias base02: root.surfaceContainer
    property real activeAppletCenterY: -1
    readonly property bool hoverMenusEnabled: (Config.cfg && Config.cfg.barHoverMenusEnabled !== undefined) ? Config.cfg.barHoverMenusEnabled : false
    readonly property var hoverEligibleMenus: ["volume", "brightness", "clipboard", "bluetooth", "wifi", "battery", "power"]
    property string pendingHoverMenu: ""
    property string pendingHoverZone: ""
    property var pendingHoverSourceItem: null
    property bool isHoveringWidget: false
    property bool isHoveringMenu: false
    property bool isHoveringControlPanelSensor: false
    property bool isHoveringControlPanelMenu: false
    property bool isHoveringLauncherSensor: false
    property bool isHoveringLauncherMenu: false
    readonly property string screenName: screen ? screen.name : ""
    readonly property bool isEditMonitor: (DesktopWidgetService.diyMonitorName === "" && screenName !== "") || (DesktopWidgetService.diyMonitorName === screenName)
    readonly property real editProgress: isEditMonitor ? DesktopWidgetService.editProgress : 0.0
    readonly property bool isEditingHere: isEditMonitor && DesktopWidgetService.diyModeActive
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
    readonly property var editCardGeom: EditMath.cardRect(editViewport, editProgress, monW, monH)
    readonly property real editUiCompensation: 1.0 / Math.max(0.45, editTransform.scale)

    readonly property var _diyMaskRect: {
        if (root.editProgress <= 0.001)
            return null;
        var bx = (root.autoHide || mode > 0) ? 0 : ((screen.width - root.contentWidth) / 2);
        var by = (root.barPosition === "bottom") ? (screen.height - (root.barThickness + 5)) : 0;
        var bw = (root.autoHide || mode > 0) ? screen.width : root.contentWidth;
        var bh = root.barThickness + 5;
        var tr = EditMath.transformRect(root.editViewport, root.editProgress, { "x": bx, "y": by, "width": bw, "height": bh });
        return {
            "x": Math.max(0, tr.x - 4),
            "y": Math.max(0, tr.y - 4),
            "width": tr.width + 8,
            "height": tr.height + 8
        };
    }

    readonly property real diyOpacityFactor: DesktopWidgetService.isManipulatingWidget
        ? 0.35
        : (DesktopWidgetService.edgeDragTarget === "bar"
            ? 0.72
            : ((root.isEditingHere && DesktopWidgetService.diyFocusTarget === "dock") ? 0.45 : 1.0))

    readonly property bool _fullScreenMaskActive: (root.anyMenuOpen && !root.menuOpenedByHover) || root.trayMenuOpen

    readonly property real maskX: {
        if (root._diyMaskRect)
            return root._diyMaskRect.x;
        if (root._fullScreenMaskActive)
            return 0;

        return (root.autoHide || mode > 0) ? 0 : ((screen.width - root.contentWidth) / 2);
    }
    readonly property real maskY: {
        if (root._diyMaskRect)
            return root._diyMaskRect.y;
        if (root._fullScreenMaskActive)
            return 0;

        if (root.barPosition === "bottom")
            return screen.height - (root.barRevealed ? (root.barThickness + 5) : 4);

        return 0;
    }
    readonly property real maskWidth: {
        if (root._diyMaskRect)
            return root._diyMaskRect.width;
        if (root._fullScreenMaskActive)
            return screen.width;

        return (root.autoHide || mode > 0) ? screen.width : root.contentWidth;
    }
    readonly property real maskHeight: {
        if (root._diyMaskRect)
            return root._diyMaskRect.height;
        if (root._fullScreenMaskActive)
            return screen.height;

        return root.barRevealed ? (root.barThickness + 5) : 4;
    }

    function toggleMenu(menuName, zone, sourceItem) {
        var targetZone = zone;
        if (menuName === "controlpanel" || menuName === "launcher" || menuName === "wallpaper" || menuName === "presets")
            targetZone = "center";
        else if (!targetZone || targetZone === "")
            targetZone = BarAppletService.findAppletZone(menuName) || "right";
        if (activeMenuName === menuName && activeMenuZone === targetZone && !menuOpenedByHover) {
            closeMenus();
        } else {
            menuOpenedByHover = false;
            popoutBodyTouched = false;
            resolveAppletAnchor(menuName, targetZone, sourceItem);
            activeMenuName = menuName;
            activeMenuZone = targetZone;
            lastMenuName = menuName;
            lastMenuZone = targetZone;
        }
    }

    function toggleWidgetMenu(menuName, zone, sourceItem) {
        var targetZone = zone;
        if (!targetZone || targetZone === "")
            targetZone = BarAppletService.findAppletZone(menuName) || "right";

        toggleMenu(menuName, targetZone, sourceItem);
    }

    function openMenu(menuName, zone, sourceItem, byHover) {
        var targetZone = zone;
        if (menuName === "controlpanel" || menuName === "launcher" || menuName === "wallpaper" || menuName === "presets")
            targetZone = "center";
        else if (!targetZone || targetZone === "")
            targetZone = BarAppletService.findAppletZone(menuName) || "right";
        menuOpenedByHover = (byHover === true);
        if (!menuOpenedByHover)
            popoutBodyTouched = false;
        resolveAppletAnchor(menuName, targetZone, sourceItem);
        activeMenuName = menuName;
        activeMenuZone = targetZone;
        lastMenuName = menuName;
        lastMenuZone = targetZone;
    }

    function openControlPanel(tab, zone, byHover) {
        pendingControlPanelTab = tab;
        menuOpenedByHover = (byHover === true);
        if (!menuOpenedByHover)
            popoutBodyTouched = false;
        resolveAppletAnchor("controlpanel", "center", null);
        activeMenuName = "controlpanel";
        activeMenuZone = "center";
        lastMenuName = "controlpanel";
        lastMenuZone = "center";
    }

    function isMenuHoverEligible(name) {
        return hoverEligibleMenus.indexOf(name) !== -1;
    }

    function openWidgetMenu(menuName, zone, sourceItem, byHover) {
        var targetZone = zone;
        if (!targetZone || targetZone === "")
            targetZone = BarAppletService.findAppletZone(menuName) || "right";

        openMenu(menuName, targetZone, sourceItem, byHover);
    }

    function handleWidgetHover(menuName, zone, sourceItem, hovered) {
        if (!hoverMenusEnabled)
            return ;

        if (!isMenuHoverEligible(menuName))
            return ;

        if (hovered) {
            isHoveringWidget = true;
            hoverCloseTimer.stop();
            // Strictly do not hijack if Launcher or System Monitor / Control Panel is open
            if (activeMenuName !== "" && !isMenuHoverEligible(activeMenuName))
                return ;

            pendingHoverMenu = menuName;
            pendingHoverZone = zone || "";
            pendingHoverSourceItem = sourceItem || null;
            if (activeMenuName !== "" && isMenuHoverEligible(activeMenuName) && activeMenuName !== menuName) {
                hoverOpenTimer.interval = 140;
                hoverOpenTimer.restart();
            } else if (activeMenuName === menuName) {
                hoverOpenTimer.stop();
            } else {
                hoverOpenTimer.interval = 120;
                hoverOpenTimer.restart();
            }
        } else {
            if (pendingHoverMenu === menuName && hoverOpenTimer.running) {
                hoverOpenTimer.stop();
                pendingHoverMenu = "";
            }
            isHoveringWidget = false;
            if (isMenuHoverEligible(activeMenuName))
                hoverCloseTimer.restart();

        }
    }

    function updateMenuHover(hovered) {
        if (!hoverMenusEnabled)
            return ;

        isHoveringMenu = hovered;
        if (hovered) {
            popoutBodyTouched = true;
            hoverCloseTimer.stop();
        } else {
            if (!isHoveringWidget && isMenuHoverEligible(activeMenuName) && menuOpenedByHover)
                hoverCloseTimer.restart();

        }
    }

    function handleControlPanelHover(hovered) {
        if (!hoverMenusEnabled)
            return ;

        isHoveringControlPanelSensor = hovered;
        if (hovered) {
            cpHoverCloseTimer.stop();
            if (activeMenuName !== "controlpanel")
                cpHoverOpenTimer.restart();

        } else {
            cpHoverOpenTimer.stop();
            if (activeMenuName === "controlpanel")
                cpHoverCloseTimer.restart();

        }
    }

    function updateControlPanelMenuHover(hovered) {
        if (!hoverMenusEnabled)
            return ;

        isHoveringControlPanelMenu = hovered;
        if (hovered) {
            cpHoverCloseTimer.stop();
        } else {
            if (!isHoveringControlPanelSensor && activeMenuName === "controlpanel")
                cpHoverCloseTimer.restart();

        }
    }

    function handleLauncherHover(hovered) {
        if (!hoverMenusEnabled || !isDefaultLauncher)
            return ;

        isHoveringLauncherSensor = hovered;
        if (hovered) {
            launcherHoverCloseTimer.stop();
            if (activeMenuName !== "launcher")
                launcherHoverOpenTimer.restart();

        } else {
            launcherHoverOpenTimer.stop();
            if (activeMenuName === "launcher")
                launcherHoverCloseTimer.restart();

        }
    }

    function updateLauncherMenuHover(hovered) {
        if (!hoverMenusEnabled || !isDefaultLauncher)
            return ;

        isHoveringLauncherMenu = hovered;
        if (hovered) {
            launcherHoverCloseTimer.stop();
        } else {
            if (!isHoveringLauncherSensor && activeMenuName === "launcher")
                launcherHoverCloseTimer.restart();

        }
    }

    function getMenuWidth(name) {
        switch (name) {
        case "controlpanel":
            return 1040;
        case "wallpaper":
        case "presets":
            return 900;
        case "launcher":
            return 440;
        case "player":
            return 400;
        case "clipboard":
        case "volume":
        case "bluetooth":
        case "wifi":
        case "battery":
        case "power":
            return 360;
        default:
            return 360;
        }
    }

    function getMenuHeight(name) {
        switch (name) {
        case "clipboard":
            return 480;
        case "volume":
            return AudioService.menuPreferredHeight;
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

    function cycleCenterViewMode(delta) {
        var modes = ["player", "timer", "recording", "activeWindow"];
        var idx = modes.indexOf(centerViewMode);
        if (idx === -1)
            idx = 0;

        if (delta > 0)
            idx = (idx + 1) % modes.length;
        else
            idx = (idx - 1 + modes.length) % modes.length;
        centerViewMode = modes[idx];
    }

    function closeMenus() {
        activeMenuName = "";
        activeMenuZone = "";
        menuOpenedByHover = false;
        popoutBodyTouched = false;
        trayMenuOpen = false;
        root.mouseInBar = false;
        root.activeAppletCenterY = -1;
        pendingHoverMenu = "";
        hoverOpenTimer.stop();
        hoverCloseTimer.stop();
    }

    onIsMouseOverBarChanged: {
        if (isMouseOverBar) {
            hideTimer.stop();
            root.mouseInBar = true;
        } else {
            hideTimer.restart();
        }
    }
    onControlPanelOpenChanged: {
        if (controlPanelOpen && activeMenuName !== "controlpanel")
            toggleMenu("controlpanel", "center");
        else if (!controlPanelOpen && activeMenuName === "controlpanel")
            closeMenus();
    }
    onLauncherOpenChanged: {
        if (launcherOpen) {
            if (activeMenuName !== "launcher")
                toggleMenu("launcher", "center");
            AppLauncherState.markHostOpen(root.screenName, "bar", root.barPosition);
        } else {
            if (activeMenuName === "launcher")
                closeMenus();
            AppLauncherState.clearHostOpen(root.screenName, "bar");
        }
    }
    onWallpaperSelectorOpenChanged: {
        if (wallpaperSelectorOpen && activeMenuName !== "wallpaper")
            toggleMenu("wallpaper", "center");
        else if (!wallpaperSelectorOpen && activeMenuName === "wallpaper")
            closeMenus();
    }
    onPresetSelectorOpenChanged: {
        if (presetSelectorOpen && activeMenuName !== "presets")
            toggleMenu("presets", "center");
        else if (!presetSelectorOpen && activeMenuName === "presets")
            closeMenus();
    }
    onPlayerMenuOpenChanged: {
        if (playerMenuOpen && activeMenuName !== "player") {
            var zone = BarAppletService.findAppletZone("player") || "center";
            toggleMenu("player", zone);
        } else if (!playerMenuOpen && activeMenuName === "player") {
            closeMenus();
        }
    }
    onRightMenuTypeChanged: {
        if (rightMenuType !== "")
            lastRightMenuType = rightMenuType;

    }
    onAnyMenuOpenChanged: {
        if (anyMenuOpen) {
            root.mouseInBar = true;
            MenuService.registerMenuOpen(root);
        } else {
            MenuService.unregisterMenuOpen(root);
            if (!root.isMouseOverBar)
                root.mouseInBar = false;
            else
                hideTimer.restart();
        }
    }
    Component.onDestruction: {
        MenuService.unregisterMenuOpen(root);
    }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: (exclusiveMode && !autoHide) ? root.barThickness : 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: (launcherOpen || wallpaperSelectorOpen || presetSelectorOpen || controlPanelOpen) ? WlrKeyboardFocus.Exclusive : (anyMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
    implicitWidth: screen.width
    implicitHeight: screen.height
    color: "transparent"
    onIsExternalLauncherOpenChanged: {
        if (isExternalLauncherOpen) {
            root.mouseInBar = false;
            hideTimer.stop();
            if (activeMenuName !== "")
                root.closeMenus();

        }
    }

    Timer {
        id: hoverOpenTimer

        interval: 120
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled)
                return ;

            if (root.pendingHoverMenu === "")
                return ;

            if (!root.isHoveringWidget)
                return ;

            if (!root.isMenuHoverEligible(root.pendingHoverMenu))
                return ;

            if (root.activeMenuName !== "" && !root.isMenuHoverEligible(root.activeMenuName))
                return ;

            root.openWidgetMenu(root.pendingHoverMenu, root.pendingHoverZone, root.pendingHoverSourceItem, true);
        }
    }

    Timer {
        id: hoverCloseTimer

        interval: root.popoutBodyTouched ? 180 : 340
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled)
                return ;

            if (!root.isHoveringWidget && !root.isHoveringMenu) {
                if (root.isMenuHoverEligible(root.activeMenuName) && root.menuOpenedByHover)
                    root.closeMenus();

            }
        }
    }

    Timer {
        id: cpHoverOpenTimer

        interval: 120
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled)
                return ;

            if (!root.isHoveringControlPanelSensor && !root.isHoveringControlPanelMenu)
                return ;

            if (root.activeMenuName === "controlpanel")
                return ;

            root.openControlPanel("dashboard", "center", true);
        }
    }

    Timer {
        id: cpHoverCloseTimer

        interval: root.popoutBodyTouched ? 220 : 420
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled)
                return ;

            if (!root.isHoveringControlPanelSensor && !root.isHoveringControlPanelMenu) {
                if (root.activeMenuName === "controlpanel" && root.menuOpenedByHover)
                    root.closeMenus();

            }
        }
    }

    Timer {
        id: launcherHoverOpenTimer

        interval: 120
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled || !root.isDefaultLauncher)
                return ;

            if (!root.isHoveringLauncherSensor && !root.isHoveringLauncherMenu)
                return ;

            if (root.activeMenuName === "launcher")
                return ;

            root.openMenu("launcher", "center", null, true);
        }
    }

    Timer {
        id: launcherHoverCloseTimer

        interval: root.popoutBodyTouched ? 180 : 300
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled || !root.isDefaultLauncher)
                return ;

            if (!root.isHoveringLauncherSensor && !root.isHoveringLauncherMenu) {
                if (root.activeMenuName === "launcher" && root.menuOpenedByHover)
                    root.closeMenus();

            }
        }
    }

    Connections {
        function onCloseAllRequested() {
            root.closeMenus();
        }

        function onToggleLauncherRequested(monitorName) {
            var target = AppLauncherState.resolveMonitorName(monitorName);
            var resolved = AppLauncherState.resolveTargetForScreen(target);
            if (resolved.host !== "bar") {
                if (root.activeMenuName === "launcher")
                    root.closeMenus();
                return;
            }
            if (root.screen && root.screen.name === target)
                root.toggleMenu("launcher", "center");
            else
                root.closeMenus();
        }

        function onOpenLauncherRequested(monitorName) {
            var target = AppLauncherState.resolveMonitorName(monitorName);
            var resolved = AppLauncherState.resolveTargetForScreen(target);
            if (resolved.host !== "bar") {
                if (root.activeMenuName === "launcher")
                    root.closeMenus();
                return;
            }
            if (root.screen && root.screen.name === target)
                root.openMenu("launcher", "center");
            else
                root.closeMenus();
        }

        function onToggleWallpaperRequested(monitorName) {
            var target = AppLauncherState.resolveMonitorName(monitorName);
            var resolved = AppLauncherState.resolveTargetForScreen(target);
            if (resolved.host !== "bar") {
                if (root.activeMenuName === "wallpaper")
                    root.closeMenus();
                return;
            }
            if (root.screen && root.screen.name === target)
                root.toggleMenu("wallpaper", "center");
            else
                root.closeMenus();
        }

        function onTogglePresetsRequested(monitorName) {
            var target = AppLauncherState.resolveMonitorName(monitorName);
            var resolved = AppLauncherState.resolveTargetForScreen(target);
            if (resolved.host !== "bar") {
                if (root.activeMenuName === "presets")
                    root.closeMenus();
                return;
            }
            if (root.screen && root.screen.name === target)
                root.toggleMenu("presets", "center");
            else
                root.closeMenus();
        }

        function onToggleControlPanelRequested(monitorName) {
            if (!monitorName || root.screen.name === monitorName)
                root.toggleMenu("controlpanel", "center");
            else
                root.closeMenus();
        }

        function onTogglePlayerRequested(monitorName) {
            if (!monitorName || root.screen.name === monitorName) {
                var zone = BarAppletService.findAppletZone("player") || "center";
                root.toggleMenu("player", zone);
            } else {
                root.closeMenus();
            }
        }

        function onToggleRightMenuRequested(menuType, monitorName) {
            if (!monitorName || root.screen.name === monitorName) {
                var zone = BarAppletService.findAppletZone(menuType) || "right";
                root.toggleMenu(menuType, zone);
            } else {
                root.closeMenus();
            }
        }

        target: MenuService
    }

    Connections {
        function onIsLockedChanged() {
            if (LockScreenService.isLocked)
                root.closeMenus();

        }

        target: LockScreenService
    }

    Connections {
        function onIsRecordingChanged() {
            if (RecorderService.isRecording)
                root.centerViewMode = "recording";

        }

        target: RecorderService
    }

    Connections {
        function onIsAnyRingingChanged() {
            if (TimerService.isAnyRinging) {
                if (root._preRingViewMode === "")
                    root._preRingViewMode = root.centerViewMode;
                root.centerViewMode = "timer";
            } else if (root._preRingViewMode !== "") {
                if (root.centerViewMode === "timer")
                    root.centerViewMode = root._preRingViewMode;
                root._preRingViewMode = "";
            }
        }

        target: TimerService
    }

    anchors {
        top: root.barPosition === "top"
        bottom: root.barPosition === "bottom"
        left: true
        right: true
    }

    MouseArea {
        id: dismissBackdrop

        anchors.fill: parent
        enabled: anyMenuOpen
        z: 2
        onClicked: {
            root.closeMenus();
        }
    }

    Item {
        id: barHoverDetector

        y: root.barPosition === "bottom" ? (parent.height - height) : 0
        anchors.left: parent.left
        anchors.right: parent.right
        width: parent.width
        height: root.barRevealed ? (root.barThickness + 5) : 6
        z: 2

        HoverHandler {
            id: barHoverHandler

            enabled: root.autoHide
            onHoveredChanged: {
                if (hovered) {
                    hideTimer.stop();
                    root.mouseInBar = true;
                } else {
                    if (!root.isMouseOverBar)
                        hideTimer.restart();

                }
            }
        }

    }

    Timer {
        id: hideTimer

        interval: 400
        repeat: false
        onTriggered: {
            if (!root.isMouseOverBar && !root.anyMenuOpen)
                root.mouseInBar = false;

        }
    }

    Timer {
        id: hideWatchdog

        interval: 600
        repeat: true
        running: root.autoHide && root.mouseInBar && !root.anyMenuOpen
        onTriggered: {
            var maxH = root.barThickness + 5;
            var outOfBounds = barHoverHandler.point.position.y > maxH || barHoverHandler.point.position.y < 0;
            if ((!barHoverHandler.hovered || outOfBounds) && !root.isMouseOverBar) {
                if (!root.anyMenuOpen)
                    root.mouseInBar = false;

            }
        }
    }

    Item {
        id: screenSpaceRef
        anchors.fill: parent
        enabled: false
    }

    Rectangle {
        id: barDiyCardMask
        anchors.fill: parent
        radius: (Config.m3CardRadius * root.editProgress) / Math.max(0.45, root.editTransform.scale)
        visible: false
    }

    Item {
        id: barEditStage
        anchors.fill: parent
        z: 3
        transform: Matrix4x4 { matrix: root.editMatrix }
        layer.enabled: root.editProgress > 0.001
        layer.smooth: true
        layer.mipmap: true
        layer.effect: OpacityMask {
            maskSource: barDiyCardMask
        }

    Item {
        id: backgroundSurface
        opacity: root.relocateContentAlpha

        readonly property real barY: root.barPosition === "bottom"
            ? (parent.height - root.barThickness + root.totalBarSlideY)
            : root.totalBarSlideY
        readonly property real barLeft: (parent.width - root.contentWidth) * 0.5
        readonly property real capR: Config.effectiveBarCapsuleRadius
        readonly property real islR: root.islandCapsuleRadius
        readonly property bool isTop: root.barPosition === "top"
        readonly property real surfaceAlpha: Math.max(0, Math.min(1, root.barOpacity)) * root.diyOpacityFactor

        // Natural detached capsule widths (evaluated across all modes so Full/Island <-> Capsules morphs continuously)
        readonly property real _inlineSearchCapW: {
            var leftOcc = root.hasLeftApplets ? (leftElementsLayout.implicitWidth + Config.effectiveBarEdgeSpacing + 28) : 24;
            var rightOcc = root.hasRightApplets ? (rightElementsLayout.implicitWidth + Config.effectiveBarEdgeSpacing + 28) : 24;
            var maxAvail = Math.max(220, root.contentWidth - Math.max(leftOcc, rightOcc) * 2);
            return Math.min(440, maxAvail);
        }
        readonly property real _rawLeftCapW: root.hasLeftApplets ? (leftElementsLayout.implicitWidth + 24) : 0
        readonly property real _rawCenterCapW: root.isBarIntegratedLauncher
            ? Math.max(centerElementsLayout.implicitWidth + 48, _inlineSearchCapW + 32)
            : (root.hasCenterApplets
                ? (centerElementsLayout.implicitWidth < 136 ? 200 : centerElementsLayout.implicitWidth + 64)
                : 0)
        readonly property real _rawRightCapW: root.hasRightApplets ? (rightElementsLayout.implicitWidth + 24) : 0

        // Smoothly animated detached capsule widths for mode === 2 (also consumed by emergeAnchor)
        property real leftCapW: (mode === 2) ? _rawLeftCapW : 0
        property real centerCapW: (mode === 2) ? _rawCenterCapW : 0
        property real rightCapW: (mode === 2) ? _rawRightCapW : 0

        Behavior on leftCapW {
            NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
        }
        Behavior on centerCapW {
            NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
        }
        Behavior on rightCapW {
            NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
        }

        // Continuous 3-segment liquid bar geometry (Full = 3 tiled segments, Island = 3 centered tiled segments, Capsules = 3 split segments)
        readonly property real _W: Math.max(1, width)
        readonly property real _targetSpan: root.mode === 0 ? Math.max(120, screen.width * root.widthStages) : _W
        readonly property real _targetLeft: (_W - _targetSpan) * 0.5
        readonly property real _targetRight: _targetLeft + _targetSpan
        readonly property real _split1: Math.max(_targetLeft + 24, Math.min(_W * 0.44, _rawLeftCapW > 0 ? (_rawLeftCapW + (_W - _rawCenterCapW) * 0.5) * 0.5 : _W * 0.33))
        readonly property real _split2: Math.min(_targetRight - 24, Math.max(_W * 0.56, _rawRightCapW > 0 ? ((_W + _rawCenterCapW) * 0.5 + (_W - _rawRightCapW)) * 0.5 : _W * 0.67))

        property real seg0X: root.mode === 0 ? _targetLeft : -3
        property real seg0W: root.mode === 1 ? (_split1 + 5) : (root.mode === 0 ? Math.max(2, _split1 - _targetLeft + 2) : (_rawLeftCapW > 0.5 ? (_rawLeftCapW + 3) : 0))
        property real seg0ROut: root.mode === 0 ? islR : 0
        property real seg0RIn: root.mode === 2 ? capR : 0

        property real seg1X: root.mode === 2 ? ((_W - _rawCenterCapW) * 0.5) : (_split1 - 2)
        property real seg1W: root.mode === 2 ? _rawCenterCapW : Math.max(2, _split2 - _split1 + 4)
        property real seg1R: root.mode === 2 ? capR : 0

        property real seg2X: root.mode === 2 ? (_rawRightCapW > 0.5 ? (_W - _rawRightCapW) : (_W + 3)) : (_split2 - 2)
        property real seg2W: root.mode === 1 ? ((_W + 5) - _split2) : (root.mode === 0 ? Math.max(2, _targetRight - _split2 + 2) : (_rawRightCapW > 0.5 ? (_rawRightCapW + 3) : 0))
        property real seg2RIn: root.mode === 2 ? capR : 0
        property real seg2ROut: root.mode === 0 ? islR : 0

        Behavior on seg0X { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg0W { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg0ROut { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }
        Behavior on seg0RIn { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }
        Behavior on seg1X { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg1W { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg1R { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }
        Behavior on seg2X { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg2W { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg2RIn { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }
        Behavior on seg2ROut { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }

        // Liquid suction pinch during edge relocation (0 -> 1)
        readonly property real _relocPinch: root.relocateProgress * 0.12
        readonly property real _relocExtraR: root.relocateProgress * 8.0

        function _pinchSeg(sx, sw, y, h) {
            if (sw <= 0.5)
                return Qt.rect(0, 0, 0, 0);
            if (_relocPinch <= 0.001)
                return Qt.rect(sx, y, sw, h);
            var shrink = sw * _relocPinch;
            return Qt.rect(sx + shrink * 0.5, y, Math.max(2, sw - shrink), h);
        }

        readonly property real emergeAnchorCenter: {
            if (root.mode === 1 || root.mode === 0)
                return width * 0.5;
            if (centerCapW > 0.5)
                return width * 0.5;
            if (rightCapW > 0.5)
                return width - rightCapW * 0.5;
            if (leftCapW > 0.5)
                return leftCapW * 0.5;
            return width * 0.5;
        }
        readonly property real emergeAnchorHalfSpan: {
            if (root.mode === 1)
                return width * 0.5;
            if (root.mode === 0)
                return Math.max(40, root.contentWidth * 0.5 - islR * 0.45);
            if (centerCapW > 0.5)
                return Math.max(36, centerCapW * 0.5 - capR * 0.4);
            if (rightCapW > 0.5)
                return Math.max(36, rightCapW * 0.5 - capR * 0.4);
            if (leftCapW > 0.5)
                return Math.max(36, leftCapW * 0.5 - capR * 0.4);
            return 0;
        }

        function _syncEmergeAnchor() {
            if (width > 0 && root.screenName)
                SettingsService.registerBarAnchor(root.screenName, emergeAnchorCenter, emergeAnchorHalfSpan);
        }

        onEmergeAnchorCenterChanged: _syncEmergeAnchor()
        onEmergeAnchorHalfSpanChanged: _syncEmergeAnchor()
        onWidthChanged: _syncEmergeAnchor()
        Component.onCompleted: _syncEmergeAnchor()

        anchors.fill: parent

        LiquidSurface {
            id: liquidBg

            readonly property real bandExtent: root.barThickness + root.activeSmoothK + 12
            readonly property real activeExtent: Math.min(parent.height, Math.ceil(root.barThickness + liquidPopoutHost.maxActiveDepth + root.activeSmoothK + 56))

            x: 0
            width: parent.width
            y: liquidPopoutHost.showing
                ? (backgroundSurface.isTop ? 0 : Math.max(0, Math.floor(parent.height - activeExtent)))
                : Math.floor(backgroundSurface.isTop
                    ? Math.max(0, backgroundSurface.barY - 4)
                    : Math.max(0, backgroundSurface.barY - root.activeSmoothK - 8))
            height: liquidPopoutHost.showing ? activeExtent : Math.ceil(bandExtent)

            fillColor: root.barBackground
            surfaceOpacity: backgroundSurface.surfaceAlpha
            barThickness: root.barThickness
            meltEnabled: Config.effectiveBarMeltEnabled
            smoothK: root.activeSmoothK
            meltStyle: Config.effectiveBarMeltStyle

            Behavior on surfaceOpacity {
                NumberAnimation { duration: Motion.dur(150); easing.type: Easing.OutCubic }
            }

            // Overshoot screen-touching edges by 3px so the 1px SDF rim outline traces ONLY the visible interior silhouette
            readonly property real _topPad: backgroundSurface.isTop ? 3 : 0
            readonly property real _botPad: backgroundSurface.isTop ? 0 : 3
            readonly property real _barRectY: backgroundSurface.barY - _topPad
            readonly property real _barRectH: root.barThickness + _topPad + _botPad

            // Bar segments (continuous 3-segment liquid morph across Island / Full / Capsules + edge relocation)
            bar0Rect: backgroundSurface._pinchSeg(backgroundSurface.seg0X, backgroundSurface.seg0W, _barRectY, _barRectH)
            bar0Radii: {
                var rOut = Math.min(root.barThickness * 0.5, backgroundSurface.seg0ROut + backgroundSurface._relocExtraR);
                var rIn = Math.min(root.barThickness * 0.5, backgroundSurface.seg0RIn + backgroundSurface._relocExtraR * 0.5);
                return backgroundSurface.isTop ? Qt.vector4d(0, rIn, rOut, 0) : Qt.vector4d(rIn, 0, 0, rOut);
            }

            bar1Rect: backgroundSurface._pinchSeg(backgroundSurface.seg1X, backgroundSurface.seg1W, _barRectY, _barRectH)
            bar1Radii: {
                var r = Math.min(root.barThickness * 0.5, backgroundSurface.seg1R + backgroundSurface._relocExtraR * 0.5);
                return backgroundSurface.isTop ? Qt.vector4d(0, r, r, 0) : Qt.vector4d(r, 0, 0, r);
            }

            bar2Rect: backgroundSurface._pinchSeg(backgroundSurface.seg2X, backgroundSurface.seg2W, _barRectY, _barRectH)
            bar2Radii: {
                var rIn = Math.min(root.barThickness * 0.5, backgroundSurface.seg2RIn + backgroundSurface._relocExtraR * 0.5);
                var rOut = Math.min(root.barThickness * 0.5, backgroundSurface.seg2ROut + backgroundSurface._relocExtraR);
                return backgroundSurface.isTop ? Qt.vector4d(0, rOut, rIn, 0) : Qt.vector4d(rOut, 0, 0, rIn);
            }

            // Active morphing popout card (coordinates offset by totalBarSlideY)
            card0Rect: liquidPopoutHost.blobCardRect.width > 0.5
                ? Qt.rect(
                    liquidPopoutHost.blobCardRect.x,
                    liquidPopoutHost.blobCardRect.y + root.totalBarSlideY,
                    liquidPopoutHost.blobCardRect.width,
                    liquidPopoutHost.blobCardRect.height
                )
                : Qt.rect(0, 0, 0, 0)
            card0Radii: liquidPopoutHost.blobCardRadii

            // Off-screen weld walls (placed 1px outside viewport so AA alpha = 0 away from corners)
            // wall0: top/bottom screen edge (melts Island, Capsules, mode morphs & edge relocation into screen bezel)
            wall0Rect: Config.effectiveBarMeltEnabled
                ? (backgroundSurface.isTop
                    ? Qt.rect(0, root.barSlideY - 33, parent.width, 32)
                    : Qt.rect(0, parent.height + root.barSlideY + 1, parent.width, 32))
                : Qt.rect(0, 0, 0, 0)

            // wall1: left screen wall (melts bar corner, Full<->Island detachment & left-hugged popouts cleanly)
            wall1Rect: {
                if (!Config.effectiveBarMeltEnabled)
                    return Qt.rect(0, 0, 0, 0);
                var extra = liquidPopoutHost.hugStart ? liquidPopoutHost.blobCardRect.height : 0;
                var h = root.barThickness + 2 + extra;
                var wy = backgroundSurface.isTop ? (backgroundSurface.barY - 2) : (backgroundSurface.barY + root.barThickness + 2 - h);
                return Qt.rect(-33, wy, 32, h);
            }

            // wall2: right screen wall (melts bar corner, Full<->Island detachment & right-hugged popouts cleanly)
            wall2Rect: {
                if (!Config.effectiveBarMeltEnabled)
                    return Qt.rect(0, 0, 0, 0);
                var extra = liquidPopoutHost.hugEnd ? liquidPopoutHost.blobCardRect.height : 0;
                var h = root.barThickness + 2 + extra;
                var wy = backgroundSurface.isTop ? (backgroundSurface.barY - 2) : (backgroundSurface.barY + root.barThickness + 2 - h);
                return Qt.rect(parent.width + 1, wy, 32, h);
            }
        }

        // Preserve center bar hover zone for hover-to-open Control Panel
        Item {
            id: centerHoverZone
            x: (parent.width - width) * 0.5
            y: backgroundSurface.barY
            width: Math.max(200, centerElementsLayout.implicitWidth + 64)
            height: root.barThickness

            HoverHandler {
                enabled: root.hoverMenusEnabled
                onHoveredChanged: root.handleControlPanelHover(hovered)
            }
        }
    }

    LiquidPopoutHost {
        id: liquidPopoutHost

        z: 3
        x: 0
        y: root.barSlideY
        width: parent.width
        height: parent.height

        edge: root.barPosition
        allowedMenus: "all"
        barThickness: root.barThickness
        smoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 0
        weldToBar: Config.effectiveBarMeltEnabled
        allowWallHug: Config.effectiveBarMeltEnabled && root.mode !== 0
        cardRadius: Math.round(Config.effectiveBarCapsuleRadius * 1.33)
        edgeGap: Config.effectiveBarMeltEnabled ? 0 : 8
        minBound: root.mode === 0 ? ((parent.width - root.contentWidth) * 0.5) : 0
        maxBound: root.mode === 0 ? ((parent.width + root.contentWidth) * 0.5) : parent.width

        activeMenuName: root.activeMenuName
        anchorAlong: root.activeAppletCenterX
        triggerSpan: root.activeAppletSpan
        pendingControlPanelTab: root.pendingControlPanelTab
        hoverMenusEnabled: root.hoverMenusEnabled
        externalLauncherSearch: root.isBarLauncherOwner

        primary: root.primary
        secondary: root.secondary
        background: root.background
        surfaceContainer: root.surfaceContainer
        on_primary: root.on_primary
        textColor: root.text

        onRequestClose: root.closeMenus()
        onRequestToggleMenu: function(menuName, zone) {
            root.toggleMenu(menuName, zone);
        }
        onRequestOpenControlPanel: function(tab) {
            root.openControlPanel(tab, "center");
        }
        onPopoutHoverChanged: function(hovered) {
            root.updateMenuHover(hovered);
            if (root.activeMenuName === "controlpanel")
                root.updateControlPanelMenuHover(hovered);
            else if (root.activeMenuName === "launcher")
                root.updateLauncherMenuHover(hovered);
        }
    }

    Component {
        id: launcherComponent

        LauncherIcon {
            HoverHandler {
                enabled: root.hoverMenusEnabled && root.isDefaultLauncher
                onHoveredChanged: root.handleLauncherHover(hovered)
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: MenuService.toggleLauncherRequested(root.screen ? root.screen.name : "")
            }

        }

    }

    Component {
        id: workspacesComponent

        Workspaces {
        }

    }

    Component {
        id: trayComponent

        TrayButton {
            id: tb

            parentWindow: root
            onMenuOpenChanged: {
                root.trayMenuOpen = tb.menuOpen || tb.appMenuOpen;
            }
            onAppMenuOpenChanged: {
                root.trayMenuOpen = tb.menuOpen || tb.appMenuOpen;
            }
        }

    }

    Component {
        id: playerComponent

        Player {
            id: playerWidget
            Component.onCompleted: root.registerWidgetItem("player", playerWidget)
            Component.onDestruction: root.unregisterWidgetItem("player", playerWidget)
            viewMode: root.centerViewMode
            onScrollRequested: (delta) => {
                root.cycleCenterViewMode(delta);
            }
            onClicked: {
                if (root.activeMenuName === "controlpanel" && root.activeMenuZone === "center") {
                    root.closeMenus();
                    return ;
                }
                var tab = root.centerViewMode === "timer" ? "timer" : "dashboard";
                root.openControlPanel(tab, "center");
            }
        }

    }

    Component {
        id: clockComponent

        Clock {
        }

    }

    Component {
        id: tasksComponent

        Tasks {
            id: tasksWidget

            onClicked: {
                root.openControlPanel("dashboard", parent ? parent.targetZone : "center");
            }
        }

    }

    Component {
        id: clipboardComponent

        Clipboard {
            id: clipWidget

            Component.onCompleted: root.registerWidgetItem("clipboard", clipWidget)
            Component.onDestruction: root.unregisterWidgetItem("clipboard", clipWidget)
            onClicked: {
                root.toggleWidgetMenu("clipboard", parent ? parent.targetZone : "right", clipWidget);
            }
            onIsHoveredChanged: {
                root.handleWidgetHover("clipboard", parent ? parent.targetZone : "right", clipWidget, isHovered);
            }
        }

    }

    Component {
        id: volumeComponent

        Volume {
            id: volWidget

            Component.onCompleted: root.registerWidgetItem("volume", volWidget)
            Component.onDestruction: root.unregisterWidgetItem("volume", volWidget)
            onClicked: {
                root.toggleWidgetMenu("volume", parent ? parent.targetZone : "right", volWidget);
            }
            onIsHoveredChanged: {
                root.handleWidgetHover("volume", parent ? parent.targetZone : "right", volWidget, isHovered);
            }
        }

    }

    Component {
        id: bluetoothComponent

        Bluetooth {
            id: btWidget

            Component.onCompleted: root.registerWidgetItem("bluetooth", btWidget)
            Component.onDestruction: root.unregisterWidgetItem("bluetooth", btWidget)
            onClicked: {
                root.toggleWidgetMenu("bluetooth", parent ? parent.targetZone : "right", btWidget);
            }
            onIsHoveredChanged: {
                root.handleWidgetHover("bluetooth", parent ? parent.targetZone : "right", btWidget, isHovered);
            }
        }

    }

    Component {
        id: wifiComponent

        Wifi {
            id: wifiWidget

            Component.onCompleted: root.registerWidgetItem("wifi", wifiWidget)
            Component.onDestruction: root.unregisterWidgetItem("wifi", wifiWidget)
            onClicked: {
                root.toggleWidgetMenu("wifi", parent ? parent.targetZone : "right", wifiWidget);
            }
            onIsHoveredChanged: {
                root.handleWidgetHover("wifi", parent ? parent.targetZone : "right", wifiWidget, isHovered);
            }
        }

    }

    Component {
        id: batteryComponent

        Battery {
            id: batWidget

            Component.onCompleted: root.registerWidgetItem("battery", batWidget)
            Component.onDestruction: root.unregisterWidgetItem("battery", batWidget)
            onClicked: {
                root.toggleWidgetMenu("battery", parent ? parent.targetZone : "right", batWidget);
            }
            onIsHoveredChanged: {
                root.handleWidgetHover("battery", parent ? parent.targetZone : "right", batWidget, isHovered);
            }
        }

    }

    Component {
        id: keyboardComponent

        Keyboard {
            onClicked: {
                KeyboardLayoutService.nextLayout();
            }
        }

    }

    Component {
        id: windowModeComponent

        WindowMode {
            onClicked: {
                WindowModeService.cycleLayout();
            }
        }

    }

    Component {
        id: powerComponent

        PowerButton {
            id: pwrWidget

            Component.onCompleted: root.registerWidgetItem("power", pwrWidget)
            Component.onDestruction: root.unregisterWidgetItem("power", pwrWidget)
            onClicked: {
                root.toggleWidgetMenu("power", parent ? parent.targetZone : "right", pwrWidget);
            }
            onIsHoveredChanged: {
                root.handleWidgetHover("power", parent ? parent.targetZone : "right", pwrWidget, isHovered);
            }
        }

    }

    Component {
        id: cpuComponent

        Cpu {
            onClicked: {
                if (root.activeMenuName === "controlpanel" && root.pendingControlPanelTab === "system")
                    root.closeMenus();
                else
                    root.openControlPanel("system", parent ? parent.targetZone : "center");
            }
        }

    }

    Component {
        id: ramComponent

        Ram {
            onClicked: {
                if (root.activeMenuName === "controlpanel" && root.pendingControlPanelTab === "system")
                    root.closeMenus();
                else
                    root.openControlPanel("system", parent ? parent.targetZone : "center");
            }
        }

    }

    Component {
        id: gpuComponent

        Gpu {
            onClicked: {
                if (root.activeMenuName === "controlpanel" && root.pendingControlPanelTab === "system")
                    root.closeMenus();
                else
                    root.openControlPanel("system", parent ? parent.targetZone : "center");
            }
        }

    }

    Component {
        id: brightnessComponent

        Brightness {
            id: brightWidget

            Component.onCompleted: root.registerWidgetItem("brightness", brightWidget)
            Component.onDestruction: root.unregisterWidgetItem("brightness", brightWidget)
            onClicked: {
                root.toggleWidgetMenu("brightness", parent ? parent.targetZone : "right", brightWidget);
            }
            onIsHoveredChanged: {
                root.handleWidgetHover("brightness", parent ? parent.targetZone : "right", brightWidget, isHovered);
            }
        }

    }

    Component {
        id: diskComponent

        Disk {
            onClicked: {
                if (root.activeMenuName === "controlpanel" && root.pendingControlPanelTab === "system")
                    root.closeMenus();
                else
                    root.openControlPanel("system", parent ? parent.targetZone : "center");
            }
        }

    }

    Item {
        id: barVisualizerHost

        z: 1
        width: root.contentWidth
        height: root.barThickness
        y: root.barPosition === "bottom" ? (parent.height - height + root.totalBarSlideY) : root.totalBarSlideY
        anchors.horizontalCenter: parent.horizontalCenter
        visible: (Config.cfg && Config.cfg.barVisualizerEnabled !== undefined) ? Config.cfg.barVisualizerEnabled : false
        opacity: root.relocateContentAlpha
        clip: true

        BarVisualizer {
            width: parent.width
            height: parent.height
            anchors.centerIn: parent
            rotation: 0
            barRadius: root.mode === 1 ? 0 : Config.effectiveBarCapsuleRadius
            primaryColor: root.primary
            secondaryColor: root.secondary
        }

    }

    Item {
        id: iconsSection

        z: 4
        enabled: !DesktopWidgetService.diyModeActive
        width: root.contentWidth
        height: root.barThickness
        y: root.barPosition === "bottom" ? (parent.height - height + root.totalBarSlideY) : root.totalBarSlideY
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: root.diyOpacityFactor * root.relocateContentAlpha

        Behavior on opacity {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        HoverHandler {
            id: iconsSectionHoverHandler

            enabled: root.autoHide
            onHoveredChanged: {
                if (hovered) {
                    hideTimer.stop();
                    root.mouseInBar = true;
                } else {
                    if (!barHoverHandler.hovered)
                        hideTimer.restart();

                }
            }
        }

        Row {
            id: leftElementsLayout

            visible: mode !== 2 || root.hasLeftApplets
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Config.effectiveBarEdgeSpacing
            spacing: Config.effectiveBarWidgetSpacing

            Repeater {
                model: BarAppletService.getGroupedApplets(BarAppletService.leftApplets)

                delegate: WidgetGroupDelegate {
                    zone: "left"
                }

            }

            Behavior on anchors.leftMargin {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }

            }

            Behavior on spacing {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }

            }

        }

        Row {
            id: centerElementsLayout

            visible: (mode !== 2 || root.hasCenterApplets) && opacity > 0.005
            anchors.centerIn: parent
            spacing: Config.effectiveBarWidgetSpacing
            opacity: root.isBarIntegratedLauncher ? 0.0 : 1.0
            scale: root.isBarIntegratedLauncher ? 0.90 : 1.0
            enabled: !root.isBarIntegratedLauncher

            Behavior on opacity {
                NumberAnimation { duration: Motion.dur(150); easing.type: Easing.OutCubic }
            }

            Behavior on scale {
                NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
            }

            Repeater {
                model: BarAppletService.getGroupedApplets(BarAppletService.centerApplets)

                delegate: WidgetGroupDelegate {
                    zone: "center"
                }

            }

            Behavior on spacing {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }

            }

        }

        // Bar-integrated liquid search capsule: morphs in place of centerElementsLayout when Launcher attaches to this Bar
        Rectangle {
            id: barInlineSearch

            readonly property var launcherObj: liquidPopoutHost.launcherItem
            readonly property bool active: root.isBarIntegratedLauncher

            anchors.centerIn: parent
            width: backgroundSurface._inlineSearchCapW
            height: Math.max(24, root.barThickness - 6)
            radius: Config.m3PillRadius(height)
            color: barSearchInput.activeFocus ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.06) : Colors.m3SurfaceContainerHigh
            visible: opacity > 0.005
            opacity: active ? 1.0 : 0.0
            scale: active ? 1.0 : 0.92
            enabled: active
            z: 5

            Behavior on opacity {
                NumberAnimation { duration: Motion.dur(160); easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: Motion.dur(200); easing.type: Easing.OutBack; easing.overshoot: 1.15 }
            }
            Behavior on width {
                NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve }
            }
            Behavior on color {
                ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            onActiveChanged: {
                if (active) {
                    barSearchInput.text = "";
                    if (launcherObj && typeof launcherObj.setExternalQuery === "function")
                        launcherObj.setExternalQuery("");
                    Qt.callLater(function() {
                        if (barInlineSearch.active)
                            barSearchInput.forceActiveFocus();
                    });
                } else {
                    barSearchInput.text = "";
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    text: (barInlineSearch.launcherObj && barInlineSearch.launcherObj.activeModeIcon)
                        ? barInlineSearch.launcherObj.activeModeIcon
                        : "search"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: Math.max(14, Math.round(barInlineSearch.height * 0.54))
                    color: root.primary
                    opacity: barSearchInput.activeFocus ? 0.92 : 0.60
                    Layout.alignment: Qt.AlignVCenter
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    Text {
                        anchors.fill: parent
                        text: (barInlineSearch.launcherObj && barInlineSearch.launcherObj.placeholderText)
                            ? barInlineSearch.launcherObj.placeholderText
                            : qsTr("Search apps…")
                        color: root.primary
                        opacity: barSearchInput.text.length === 0 ? 0.45 : 0.0
                        font.family: "GeistMono Nerd Font Propo"
                        font.pixelSize: Math.max(12, Math.round(barInlineSearch.height * 0.44))
                        verticalAlignment: Text.AlignVCenter
                        visible: opacity > 0.001
                    }

                    TextInput {
                        id: barSearchInput
                        anchors.fill: parent
                        color: root.textBright
                        selectionColor: Qt.alpha(root.primary, 0.35)
                        selectedTextColor: root.textBright
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(12, Math.round(barInlineSearch.height * 0.44))
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true

                        onTextChanged: {
                            if (barInlineSearch.active && barInlineSearch.launcherObj && typeof barInlineSearch.launcherObj.setExternalQuery === "function")
                                barInlineSearch.launcherObj.setExternalQuery(text);
                        }

                        Keys.onPressed: function(event) {
                            if (barInlineSearch.launcherObj && typeof barInlineSearch.launcherObj.handleKeyEvent === "function") {
                                barInlineSearch.launcherObj.handleKeyEvent(event);
                                if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier))
                                    barSearchInput.text = "";
                            } else if (event.key === Qt.Key_Escape) {
                                root.closeMenus();
                                event.accepted = true;
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: Math.max(20, barInlineSearch.height - 6)
                    Layout.preferredHeight: Math.max(20, barInlineSearch.height - 6)
                    radius: Config.m3PillRadius(width)
                    visible: barSearchInput.text.length > 0
                    color: barClearMa.containsMouse ? Qt.alpha(root.primary, 0.16) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 13
                        color: root.primary
                    }

                    MouseArea {
                        id: barClearMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            barSearchInput.text = "";
                            if (barInlineSearch.launcherObj && typeof barInlineSearch.launcherObj.clearSearch === "function")
                                barInlineSearch.launcherObj.clearSearch();
                            barSearchInput.forceActiveFocus();
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: Math.max(20, barInlineSearch.height - 6)
                    Layout.preferredHeight: Math.max(20, barInlineSearch.height - 6)
                    radius: Config.m3PillRadius(width)
                    readonly property bool isGrid: Boolean(barInlineSearch.launcherObj && barInlineSearch.launcherObj.gridMode)
                    color: (barGridMa.containsMouse || isGrid) ? Colors.m3SecondaryContainer : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "apps"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        color: (barGridMa.containsMouse || parent.isGrid) ? Colors.m3OnSecondaryContainer : Qt.alpha(root.text, 0.65)
                    }

                    MouseArea {
                        id: barGridMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (barInlineSearch.launcherObj && typeof barInlineSearch.launcherObj.toggleGridMode === "function") {
                                barInlineSearch.launcherObj.toggleGridMode();
                                if (barInlineSearch.launcherObj.gridMode)
                                    barSearchInput.text = "";
                            }
                            barSearchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

        Row {
            id: rightElementsLayout

            visible: mode !== 2 || root.hasRightApplets
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: Config.effectiveBarEdgeSpacing
            spacing: Config.effectiveBarWidgetSpacing

            Repeater {
                model: BarAppletService.getGroupedApplets(BarAppletService.rightApplets)

                delegate: WidgetGroupDelegate {
                    zone: "right"
                }

            }

            Behavior on anchors.rightMargin {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }

            }

            Behavior on spacing {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }

            }

        }

    }

    BarDiyOverlay {
        x: iconsSection.x
        y: iconsSection.y
        width: iconsSection.width
        height: iconsSection.height
        isVertical: false
        isEditingHere: root.isEditingHere
        barPosition: root.barPosition
        editViewport: root.editViewport
        editProgress: root.editProgress
        editCardGeom: root.editCardGeom
        uiCompensation: root.editUiCompensation
        screenRef: screenSpaceRef
        leftLayout: leftElementsLayout
        centerLayout: centerElementsLayout
        rightLayout: rightElementsLayout
    }

    }

    Item {
        id: launcherBottomEdgeSensor

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: 320
        height: 10
        z: 10
        visible: root.hoverMenusEnabled && root.isDefaultLauncher && root.barPosition === "top"

        HoverHandler {
            enabled: root.hoverMenusEnabled && root.isDefaultLauncher && root.barPosition === "top"
            onHoveredChanged: root.handleLauncherHover(hovered)
        }

    }

    Item {
        id: launcherTopEdgeSensor

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: 320
        height: 10
        z: 10
        visible: root.hoverMenusEnabled && root.isDefaultLauncher && root.barPosition === "bottom"

        HoverHandler {
            enabled: root.hoverMenusEnabled && root.isDefaultLauncher && root.barPosition === "bottom"
            onHoveredChanged: root.handleLauncherHover(hovered)
        }

    }

    component SingleWidgetLoader: Loader {
        id: swl

        property string zone: ""
        required property var modelData
        readonly property var appletData: modelData
        property string targetZone: zone

        visible: appletData && appletData.visible !== false
        active: visible
        Layout.preferredWidth: item ? (item.implicitWidth > 0 ? item.implicitWidth : item.width) : implicitWidth
        Layout.preferredHeight: item ? (item.implicitHeight > 0 ? item.implicitHeight : item.height) : implicitHeight
        Layout.alignment: Qt.AlignCenter
        sourceComponent: {
            if (!appletData)
                return null;

            var t = BarAppletService.normalizeType(appletData.type);
            switch (t) {
            case "launcher":
                return launcherComponent;
            case "workspaces":
                return workspacesComponent;
            case "tray":
                return trayComponent;
            case "player":
                return playerComponent;
            case "clock":
                return clockComponent;
            case "tasks":
                return tasksComponent;
            case "clipboard":
                return clipboardComponent;
            case "volume":
                return volumeComponent;
            case "bluetooth":
                return bluetoothComponent;
            case "wifi":
                return wifiComponent;
            case "battery":
                return batteryComponent;
            case "power":
                return powerComponent;
            case "cpu":
                return cpuComponent;
            case "ram":
                return ramComponent;
            case "gpu":
                return gpuComponent;
            case "disk":
                return diskComponent;
            case "brightness":
                return brightnessComponent;
            case "keyboard":
                return keyboardComponent;
            case "window_mode":
                return windowModeComponent;
            default:
                return null;
            }
        }

        Rectangle {
            z: 20
            visible: root.isEditingHere && swl.appletData && DesktopWidgetService.selectedBarAppletId === swl.appletData.id
            anchors.fill: parent
            anchors.margins: -3
            radius: Config.barInnerRadius(Math.min(width, height))
            color: Qt.alpha(Colors.cfg.primary, 0.22)
            border.width: Math.max(2, Math.round(2 * root.editUiCompensation))
            border.color: Colors.cfg.primary
        }
    }

    component WidgetGroupDelegate: Item {
        id: wgd

        property string zone: ""
        required property var modelData
        readonly property bool isGroup: !!(modelData && modelData.isGroup)
        readonly property alias groupContainer: groupRow
        readonly property alias singleItem: singleLoader
        readonly property real capsuleHorizontalPadding: Config.effectiveBarCapsulePadding
        readonly property real capsuleHeight: Math.min(Math.round(24 * Config.barScale), root.barThickness - 4)

        implicitWidth: isGroup ? (groupRow.implicitWidth + (capsuleHorizontalPadding * 2)) : singleLoader.implicitWidth
        implicitHeight: isGroup ? capsuleHeight : singleLoader.implicitHeight
        width: implicitWidth
        height: implicitHeight
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined

        Item {
            id: groupItem

            visible: wgd.isGroup
            implicitWidth: groupRow.implicitWidth + (wgd.capsuleHorizontalPadding * 2)
            implicitHeight: wgd.capsuleHeight
            anchors.centerIn: parent
            height: implicitHeight
            width: implicitWidth

            Rectangle {
                anchors.fill: parent
                color: root.color1
                opacity: 0.25
                radius: Config.barInnerRadius(Math.min(width, height))
            }

            Row {
                id: groupRow

                anchors.centerIn: parent
                spacing: Config.effectiveBarCapsuleWidgetSpacing

                Repeater {
                    model: (wgd.modelData && wgd.modelData.isGroup) ? wgd.modelData.items : []

                    delegate: SingleWidgetLoader {
                        zone: wgd.zone
                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    }

                }

                Behavior on spacing {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }

                }

            }

        }

        SingleWidgetLoader {
            id: singleLoader

            visible: !wgd.isGroup
            zone: wgd.zone
            modelData: (!wgd.isGroup && wgd.modelData) ? wgd.modelData.item : null
            anchors.centerIn: parent
        }

    }

    Behavior on barSlideY {
        Anim {
            type: ""
            duration: 450
        }

    }

    mask: Region {
        Region {
            x: root.maskX
            y: root.maskY
            width: root.maskWidth
            height: root.maskHeight
        }

        // Hover-only open popout: mask ONLY the popout's static resting rect so the rest of the desktop stays clickable
        Region {
            x: (root.anyMenuOpen && root.menuOpenedByHover && !root._fullScreenMaskActive) ? liquidPopoutHost.inputMaskRect.x : 0
            y: (root.anyMenuOpen && root.menuOpenedByHover && !root._fullScreenMaskActive) ? liquidPopoutHost.inputMaskRect.y : 0
            width: (root.anyMenuOpen && root.menuOpenedByHover && !root._fullScreenMaskActive) ? liquidPopoutHost.inputMaskRect.width : 0
            height: (root.anyMenuOpen && root.menuOpenedByHover && !root._fullScreenMaskActive) ? liquidPopoutHost.inputMaskRect.height : 0
        }

        Region {
            item: (!DesktopWidgetService.diyModeActive && root.hoverMenusEnabled && root.isDefaultLauncher && root.barPosition === "top" && !root.isAnyMenuOpenOrClosing) ? launcherBottomEdgeSensor : null
        }

        Region {
            item: (!DesktopWidgetService.diyModeActive && root.hoverMenusEnabled && root.isDefaultLauncher && root.barPosition === "bottom" && !root.isAnyMenuOpenOrClosing) ? launcherTopEdgeSensor : null
        }

    }

}
