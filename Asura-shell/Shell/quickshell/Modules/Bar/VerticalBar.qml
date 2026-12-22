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

    property string barPosition: (Config.barPosition && Config.barPosition !== "") ? Config.barPosition : "left"
    readonly property bool isVertical: true
    readonly property bool isHorizontal: false
    readonly property bool isLeft: root.barPosition === "left"
    readonly property bool isRight: root.barPosition === "right"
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
        if (root.barPosition === "left")
            return -offset;

        return offset;
    }
    property real barSlideX: barSlideOffset
    property real barSlideY: 0
    property real relocateProgress: 0.0
    readonly property real totalBarSlideX: root.barSlideX
    readonly property real relocateContentAlpha: Math.max(0.0, Math.min(1.0, 1.0 - root.relocateProgress))
    readonly property bool isAnyMenuOpenOrClosing: anyMenuOpen || verticalControlPanelHost.showing || verticalLauncherHost.showing || verticalPopoutHost.showing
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
            root.activeAppletCenterY = -1;
            root.activeAppletSpan = 160;
            return;
        }
        var targetItem = sourceItem || _widgetItems[menuName] || null;
        if (targetItem && typeof targetItem.mapToItem === "function") {
            try {
                var pt = targetItem.mapToItem(barEditStage, 0, targetItem.height * 0.5);
                if (isFinite(pt.y)) {
                    root.activeAppletCenterY = pt.y;
                    root.activeAppletSpan = Math.max(36, Math.min(84, targetItem.height + 10));
                    return;
                }
            } catch (e) {}
        }
        if (zone === "left" || zone === "top")
            root.activeAppletCenterY = 140;
        else if (zone === "right" || zone === "bottom")
            root.activeAppletCenterY = root.monH - 140;
        else
            root.activeAppletCenterY = -1;
        root.activeAppletSpan = 96;
    }
    property real contentSpan: mode == 0 ? (screen.height * widthStages) : screen.height
    Behavior on contentSpan {
        NumberAnimation {
            duration: Motion.liquidResize
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.liquidResizeCurve
        }
    }
    property real contentWidth: root.barThickness
    property real contentHeight: root.contentSpan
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
        if (!groups || groups.length === 0) return false;
        return leftElementsLayout.implicitHeight > 0 || leftElementsLayout.children.length > 1;
    }
    readonly property bool hasCenterApplets: {
        var groups = BarAppletService.getGroupedApplets(BarAppletService.centerApplets);
        if (!groups || groups.length === 0) return false;
        return centerElementsLayout.implicitHeight > 0 || centerElementsLayout.children.length > 1;
    }
    readonly property bool hasRightApplets: {
        var groups = BarAppletService.getGroupedApplets(BarAppletService.rightApplets);
        if (!groups || groups.length === 0) return false;
        return rightElementsLayout.implicitHeight > 0 || rightElementsLayout.children.length > 1;
    }

    property string pendingControlPanelTab: "dashboard"
    readonly property real barOpacity: (root.bgOpacity >= 0) ? root.bgOpacity : Config.effectiveBarOpacity
    readonly property color solidBackground: Qt.rgba(root.background.r, root.background.g, root.background.b, 1)
    readonly property color barBackground: solidBackground
    readonly property color menuBackground: Qt.alpha(root.background, Config.effectiveGeneralOpacity)
    property alias color1: root.primary
    property alias color2: root.secondary
    property alias textColor: root.text
    property alias foreground: root.on_primary
    property alias base02: root.surfaceContainer
    property real activeAppletCenterY: -1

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
        var bx = (root.barPosition === "right") ? (screen.width - (root.barThickness + 5)) : 0;
        var by = (mode > 0) ? 0 : ((screen.height - root.contentHeight) / 2);
        var bw = root.barThickness + 5;
        var bh = (mode > 0) ? screen.height : root.contentHeight;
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

        if (root.barPosition === "right")
            return screen.width - (root.barRevealed ? root.barThickness : 4);

        return 0;
    }
    readonly property real maskY: {
        if (root._diyMaskRect)
            return root._diyMaskRect.y;
        if (root._fullScreenMaskActive)
            return 0;

        if (autoHide && !root.barRevealed)
            return 0;

        return (mode > 0) ? 0 : ((screen.height - root.contentHeight) / 2);
    }
    readonly property real maskWidth: {
        if (root._diyMaskRect)
            return root._diyMaskRect.width;
        if (root._fullScreenMaskActive)
            return screen.width;

        return root.barRevealed ? root.barThickness : 4;
    }
    readonly property real maskHeight: {
        if (root._diyMaskRect)
            return root._diyMaskRect.height;
        if (root._fullScreenMaskActive)
            return screen.height;

        if (autoHide && !root.barRevealed)
            return screen.height;

        return (mode > 0) ? screen.height : root.contentHeight;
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

    readonly property bool hoverMenusEnabled: (Config.cfg && Config.cfg.barHoverMenusEnabled !== undefined) ? Config.cfg.barHoverMenusEnabled : false
    readonly property var hoverEligibleMenus: ["volume", "brightness", "clipboard", "bluetooth", "wifi", "battery", "power"]
    function isMenuHoverEligible(name) {
        return hoverEligibleMenus.indexOf(name) !== -1;
    }

    property string pendingHoverMenu: ""
    property string pendingHoverZone: ""
    property var pendingHoverSourceItem: null
    property bool isHoveringWidget: false
    property bool isHoveringMenu: false

    Timer {
        id: hoverOpenTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled) return;
            if (root.pendingHoverMenu === "") return;
            if (!root.isHoveringWidget) return;
            if (!root.isMenuHoverEligible(root.pendingHoverMenu)) return;
            if (root.activeMenuName !== "" && !root.isMenuHoverEligible(root.activeMenuName)) return;

            root.openWidgetMenu(root.pendingHoverMenu, root.pendingHoverZone, root.pendingHoverSourceItem, true);
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: root.popoutBodyTouched ? 180 : 340
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled) return;
            if (!root.isHoveringWidget && !root.isHoveringMenu) {
                if (root.isMenuHoverEligible(root.activeMenuName) && root.menuOpenedByHover) {
                    root.closeMenus();
                }
            }
        }
    }

    function openWidgetMenu(menuName, zone, sourceItem, byHover) {
        var targetZone = zone;
        if (!targetZone || targetZone === "")
            targetZone = BarAppletService.findAppletZone(menuName) || "right";

        openMenu(menuName, targetZone, sourceItem, byHover);
    }

    function handleWidgetHover(menuName, zone, sourceItem, hovered) {
        if (!hoverMenusEnabled) return;
        if (!isMenuHoverEligible(menuName)) return;

        if (hovered) {
            isHoveringWidget = true;
            hoverCloseTimer.stop();

            // Strictly do not hijack if Launcher or System Monitor / Control Panel is open
            if (activeMenuName !== "" && !isMenuHoverEligible(activeMenuName)) {
                return;
            }

            pendingHoverMenu = menuName;
            pendingHoverZone = zone || "";
            pendingHoverSourceItem = sourceItem || null;

            if (activeMenuName !== "" && isMenuHoverEligible(activeMenuName) && activeMenuName !== menuName) {
                hoverOpenTimer.interval = 40;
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
            if (isMenuHoverEligible(activeMenuName)) {
                hoverCloseTimer.restart();
            }
        }
    }

    function updateMenuHover(hovered) {
        if (!hoverMenusEnabled) return;
        isHoveringMenu = hovered;
        if (hovered) {
            popoutBodyTouched = true;
            hoverCloseTimer.stop();
        } else {
            if (!isHoveringWidget && isMenuHoverEligible(activeMenuName) && menuOpenedByHover) {
                hoverCloseTimer.restart();
            }
        }
    }

    property bool isHoveringControlPanelSensor: false
    property bool isHoveringControlPanelMenu: false

    Timer {
        id: cpHoverOpenTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled) return;
            if (!root.isHoveringControlPanelSensor && !root.isHoveringControlPanelMenu) return;
            if (root.activeMenuName === "controlpanel") return;
            root.openControlPanel("dashboard", "center", true);
        }
    }

    Timer {
        id: cpHoverCloseTimer
        interval: root.popoutBodyTouched ? 220 : 420
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled) return;
            if (!root.isHoveringControlPanelSensor && !root.isHoveringControlPanelMenu) {
                if (root.activeMenuName === "controlpanel" && root.menuOpenedByHover) {
                    root.closeMenus();
                }
            }
        }
    }

    function handleControlPanelHover(hovered) {
        if (!hoverMenusEnabled) return;
        isHoveringControlPanelSensor = hovered;
        if (hovered) {
            cpHoverCloseTimer.stop();
            if (activeMenuName !== "controlpanel") {
                cpHoverOpenTimer.restart();
            }
        } else {
            cpHoverOpenTimer.stop();
            if (activeMenuName === "controlpanel") {
                cpHoverCloseTimer.restart();
            }
        }
    }

    function updateControlPanelMenuHover(hovered) {
        if (!hoverMenusEnabled) return;
        isHoveringControlPanelMenu = hovered;
        if (hovered) {
            cpHoverCloseTimer.stop();
        } else {
            if (!isHoveringControlPanelSensor && activeMenuName === "controlpanel") {
                cpHoverCloseTimer.restart();
            }
        }
    }

    property bool isHoveringLauncherSensor: false
    property bool isHoveringLauncherMenu: false

    Timer {
        id: launcherHoverOpenTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled || !root.isDefaultLauncher) return;
            if (!root.isHoveringLauncherSensor && !root.isHoveringLauncherMenu) return;
            if (root.activeMenuName === "launcher") return;
            root.openMenu("launcher", "center", null, true);
        }
    }

    Timer {
        id: launcherHoverCloseTimer
        interval: root.popoutBodyTouched ? 180 : 300
        repeat: false
        onTriggered: {
            if (!root.hoverMenusEnabled || !root.isDefaultLauncher) return;
            if (!root.isHoveringLauncherSensor && !root.isHoveringLauncherMenu) {
                if (root.activeMenuName === "launcher" && root.menuOpenedByHover) {
                    root.closeMenus();
                }
            }
        }
    }

    function handleLauncherHover(hovered) {
        if (!hoverMenusEnabled || !isDefaultLauncher) return;
        isHoveringLauncherSensor = hovered;
        if (hovered) {
            launcherHoverCloseTimer.stop();
            if (activeMenuName !== "launcher") {
                launcherHoverOpenTimer.restart();
            }
        } else {
            launcherHoverOpenTimer.stop();
            if (activeMenuName === "launcher") {
                launcherHoverCloseTimer.restart();
            }
        }
    }

    function updateLauncherMenuHover(hovered) {
        if (!hoverMenusEnabled || !isDefaultLauncher) return;
        isHoveringLauncherMenu = hovered;
        if (hovered) {
            launcherHoverCloseTimer.stop();
        } else {
            if (!isHoveringLauncherSensor && activeMenuName === "launcher") {
                launcherHoverCloseTimer.restart();
            }
        }
    }

    function getMenuWidth(name) {
        switch (name) {
        case "controlpanel":
            return 1040;
        case "wallpaper":
        case "presets":
            return 1050;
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
            return 395;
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
            Qt.callLater(function() {
                if (verticalLauncherHost)
                    verticalLauncherHost.focusActiveMenu();
            });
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
        if (wallpaperSelectorOpen)
            Qt.callLater(function() {
                if (verticalLauncherHost)
                    verticalLauncherHost.focusActiveMenu();
            });
    }
    onPresetSelectorOpenChanged: {
        if (presetSelectorOpen && activeMenuName !== "presets")
            toggleMenu("presets", "center");
        else if (!presetSelectorOpen && activeMenuName === "presets")
            closeMenus();
        if (presetSelectorOpen)
            Qt.callLater(function() {
                if (verticalLauncherHost)
                    verticalLauncherHost.focusActiveMenu();
            });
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
        top: true
        bottom: true
        left: root.barPosition === "left"
        right: root.barPosition === "right"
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

        x: root.barPosition === "right" ? (parent.width - width) : 0
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.barRevealed ? (root.barThickness + 5) : 6
        height: parent.height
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
            var maxW = root.barThickness + 5;
            var outOfBounds = barHoverHandler.point.position.x > maxW || barHoverHandler.point.position.x < 0;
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

        readonly property real barX: root.barPosition === "right"
            ? (parent.width - root.barThickness + root.totalBarSlideX)
            : root.totalBarSlideX
        readonly property real barTop: (parent.height - root.contentSpan) * 0.5
        readonly property real capR: Config.effectiveBarCapsuleRadius
        readonly property real islR: Math.min(Math.round(root.barThickness * 0.5), Config.effectiveBarCapsuleRadius)
        readonly property bool isLeftBar: root.barPosition === "left"
        readonly property real surfaceAlpha: Math.max(0, Math.min(1, root.barOpacity)) * root.diyOpacityFactor

        // Natural detached capsule heights (evaluated across all modes for continuous Full/Island <-> Capsules morphing)
        readonly property real _rawLeadCapH: (root.hasLeftApplets && leftElementsLayout.implicitHeight > 0)
            ? (leftElementsLayout.implicitHeight + (Config.effectiveBarEdgeSpacing * 2)) : 0
        readonly property real _rawCenterCapH: root.isBarIntegratedLauncher
            ? Math.max(180, (root.hasCenterApplets && centerElementsLayout.implicitHeight > 0) ? (centerElementsLayout.implicitHeight + (Config.effectiveBarEdgeSpacing * 2)) : 0)
            : ((root.hasCenterApplets && centerElementsLayout.implicitHeight > 0)
                ? (centerElementsLayout.implicitHeight + (Config.effectiveBarEdgeSpacing * 2)) : 0)
        readonly property real _rawTailCapH: (root.hasRightApplets && rightElementsLayout.implicitHeight > 0)
            ? (rightElementsLayout.implicitHeight + (Config.effectiveBarEdgeSpacing * 2)) : 0

        // Smoothly animated detached capsule heights for mode === 2 (also consumed by emergeAnchor)
        property real leadCapH: (mode === 2) ? _rawLeadCapH : 0
        property real centerCapH: (mode === 2) ? _rawCenterCapH : 0
        property real tailCapH: (mode === 2) ? _rawTailCapH : 0

        Behavior on leadCapH {
            NumberAnimation { duration: Motion.dur(220); easing.type: Easing.OutCubic }
        }
        Behavior on centerCapH {
            NumberAnimation { duration: Motion.dur(220); easing.type: Easing.OutCubic }
        }
        Behavior on tailCapH {
            NumberAnimation { duration: Motion.dur(220); easing.type: Easing.OutCubic }
        }

        // Continuous 3-segment vertical liquid bar geometry
        readonly property real _H: Math.max(1, height)
        readonly property real _targetSpan: root.mode === 0 ? Math.max(120, screen.height * root.widthStages) : _H
        readonly property real _targetTop: (_H - _targetSpan) * 0.5
        readonly property real _targetBottom: _targetTop + _targetSpan
        readonly property real _split1: Math.max(_targetTop + 24, Math.min(_H * 0.44, _rawLeadCapH > 0 ? (_rawLeadCapH + (_H - _rawCenterCapH) * 0.5) * 0.5 : _H * 0.33))
        readonly property real _split2: Math.min(_targetBottom - 24, Math.max(_H * 0.56, _rawTailCapH > 0 ? ((_H + _rawCenterCapH) * 0.5 + (_H - _rawTailCapH)) * 0.5 : _H * 0.67))

        property real seg0Y: root.mode === 0 ? _targetTop : -3
        property real seg0H: root.mode === 1 ? (_split1 + 5) : (root.mode === 0 ? Math.max(2, _split1 - _targetTop + 2) : (_rawLeadCapH > 0.5 ? (_rawLeadCapH + 3) : 0))
        property real seg0ROut: root.mode === 0 ? islR : 0
        property real seg0RIn: root.mode === 2 ? capR : 0

        property real seg1Y: root.mode === 2 ? ((_H - _rawCenterCapH) * 0.5) : (_split1 - 2)
        property real seg1H: root.mode === 2 ? _rawCenterCapH : Math.max(2, _split2 - _split1 + 4)
        property real seg1R: root.mode === 2 ? capR : 0

        property real seg2Y: root.mode === 2 ? (_rawTailCapH > 0.5 ? (_H - _rawTailCapH) : (_H + 3)) : (_split2 - 2)
        property real seg2H: root.mode === 1 ? ((_H + 5) - _split2) : (root.mode === 0 ? Math.max(2, _targetBottom - _split2 + 2) : (_rawTailCapH > 0.5 ? (_rawTailCapH + 3) : 0))
        property real seg2RIn: root.mode === 2 ? capR : 0
        property real seg2ROut: root.mode === 0 ? islR : 0

        Behavior on seg0Y { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg0H { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg0ROut { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }
        Behavior on seg0RIn { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }
        Behavior on seg1Y { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg1H { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg1R { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }
        Behavior on seg2Y { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg2H { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.liquidResizeCurve } }
        Behavior on seg2RIn { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }
        Behavior on seg2ROut { NumberAnimation { duration: Motion.liquidResize; easing.type: Easing.OutCubic } }

        // Liquid suction pinch during edge relocation (0 -> 1)
        readonly property real _relocPinch: root.relocateProgress * 0.12
        readonly property real _relocExtraR: root.relocateProgress * 8.0

        function _pinchSeg(x, sy, w, sh) {
            if (sh <= 0.5)
                return Qt.rect(0, 0, 0, 0);
            if (_relocPinch <= 0.001)
                return Qt.rect(x, sy, w, sh);
            var shrink = sh * _relocPinch;
            return Qt.rect(x, sy + shrink * 0.5, w, Math.max(2, sh - shrink));
        }

        readonly property real emergeAnchorCenter: {
            if (root.mode === 1 || root.mode === 0)
                return height * 0.5;
            if (centerCapH > 0.5)
                return height * 0.5;
            if (tailCapH > 0.5)
                return height - tailCapH * 0.5;
            if (leadCapH > 0.5)
                return leadCapH * 0.5;
            return height * 0.5;
        }
        readonly property real emergeAnchorHalfSpan: {
            if (root.mode === 1)
                return height * 0.5;
            if (root.mode === 0)
                return Math.max(40, root.contentSpan * 0.5 - islR * 0.45);
            if (centerCapH > 0.5)
                return Math.max(36, centerCapH * 0.5 - capR * 0.4);
            if (tailCapH > 0.5)
                return Math.max(36, tailCapH * 0.5 - capR * 0.4);
            if (leadCapH > 0.5)
                return Math.max(36, leadCapH * 0.5 - capR * 0.4);
            return 0;
        }

        function _syncEmergeAnchor() {
            if (height > 0 && root.screenName)
                SettingsService.registerBarAnchor(root.screenName, emergeAnchorCenter, emergeAnchorHalfSpan);
        }

        onEmergeAnchorCenterChanged: _syncEmergeAnchor()
        onEmergeAnchorHalfSpanChanged: _syncEmergeAnchor()
        onHeightChanged: _syncEmergeAnchor()
        Component.onCompleted: _syncEmergeAnchor()

        readonly property bool anyCardShowing: verticalPopoutHost.showing || verticalControlPanelHost.showing || verticalLauncherHost.showing

        anchors.fill: parent

        LiquidSurface {
            id: liquidBg

            readonly property real bandExtent: root.barThickness + root.activeSmoothK + 12
            // ControlPanel (top) and Launcher/Wallpaper/Presets (bottom) span horizontally across the monitor center,
            // so LiquidSurface must cover full width when either is showing; side popouts use a tight side extent.
            readonly property bool needsFullWidth: verticalControlPanelHost.showing || (verticalLauncherHost.showing && verticalLauncherHost.edge === "bottom")
            readonly property real activeExtent: needsFullWidth
                ? parent.width
                : Math.min(parent.width, Math.ceil(root.barThickness + Math.max(verticalPopoutHost.maxActiveDepth, verticalLauncherHost.maxActiveDepth) + root.activeSmoothK + 56))

            y: 0
            height: parent.height
            x: backgroundSurface.anyCardShowing
                ? (needsFullWidth ? 0 : (backgroundSurface.isLeftBar ? 0 : Math.max(0, Math.floor(parent.width - activeExtent))))
                : Math.floor(backgroundSurface.isLeftBar
                    ? Math.max(0, backgroundSurface.barX - 4)
                    : Math.max(0, backgroundSurface.barX - root.activeSmoothK - 8))
            width: backgroundSurface.anyCardShowing ? activeExtent : Math.ceil(bandExtent)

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
            readonly property real _leftPad: backgroundSurface.isLeftBar ? 3 : 0
            readonly property real _rightPad: backgroundSurface.isLeftBar ? 0 : 3
            readonly property real _barRectX: backgroundSurface.barX - _leftPad
            readonly property real _barRectW: root.barThickness + _leftPad + _rightPad

            // Vertical bar segments (continuous 3-segment liquid morph across Island / Full / Capsules + edge relocation)
            bar0Rect: backgroundSurface._pinchSeg(_barRectX, backgroundSurface.seg0Y, _barRectW, backgroundSurface.seg0H)
            bar0Radii: {
                var rOut = Math.min(root.barThickness * 0.5, backgroundSurface.seg0ROut + backgroundSurface._relocExtraR);
                var rIn = Math.min(root.barThickness * 0.5, backgroundSurface.seg0RIn + backgroundSurface._relocExtraR * 0.5);
                return backgroundSurface.isLeftBar ? Qt.vector4d(rOut, rIn, 0, 0) : Qt.vector4d(0, 0, rIn, rOut);
            }

            bar1Rect: backgroundSurface._pinchSeg(_barRectX, backgroundSurface.seg1Y, _barRectW, backgroundSurface.seg1H)
            bar1Radii: {
                var r = Math.min(root.barThickness * 0.5, backgroundSurface.seg1R + backgroundSurface._relocExtraR * 0.5);
                return backgroundSurface.isLeftBar ? Qt.vector4d(r, r, 0, 0) : Qt.vector4d(0, 0, r, r);
            }

            bar2Rect: backgroundSurface._pinchSeg(_barRectX, backgroundSurface.seg2Y, _barRectW, backgroundSurface.seg2H)
            bar2Radii: {
                var rIn = Math.min(root.barThickness * 0.5, backgroundSurface.seg2RIn + backgroundSurface._relocExtraR * 0.5);
                var rOut = Math.min(root.barThickness * 0.5, backgroundSurface.seg2ROut + backgroundSurface._relocExtraR);
                return backgroundSurface.isLeftBar ? Qt.vector4d(rIn, rOut, 0, 0) : Qt.vector4d(0, 0, rOut, rIn);
            }

            // Dual card slots: side popout in card0, top ControlPanel / bottom Launcher in card1
            // (If both ControlPanel and Launcher overlap during a direct cross-switch, card0 carries Launcher)
            card0Rect: {
                if (verticalPopoutHost.blobCardRect.width > 0.5) {
                    return Qt.rect(
                        verticalPopoutHost.blobCardRect.x + root.totalBarSlideX,
                        verticalPopoutHost.blobCardRect.y,
                        verticalPopoutHost.blobCardRect.width,
                        verticalPopoutHost.blobCardRect.height
                    );
                }
                if (verticalControlPanelHost.showing && verticalLauncherHost.blobCardRect.width > 0.5)
                    return verticalLauncherHost.blobCardRect;
                return Qt.rect(0, 0, 0, 0);
            }
            card0Radii: verticalPopoutHost.blobCardRect.width > 0.5
                ? verticalPopoutHost.blobCardRadii
                : verticalLauncherHost.blobCardRadii

            card1Rect: verticalControlPanelHost.blobCardRect.width > 0.5
                ? verticalControlPanelHost.blobCardRect
                : (verticalLauncherHost.blobCardRect.width > 0.5 ? verticalLauncherHost.blobCardRect : Qt.rect(0, 0, 0, 0))
            card1Radii: verticalControlPanelHost.blobCardRect.width > 0.5
                ? verticalControlPanelHost.blobCardRadii
                : verticalLauncherHost.blobCardRadii

            // Off-screen weld walls (placed 1px outside viewport -> zero AA hairline away from corners)
            // wall0: left/right screen edge behind vertical bar (melts Island, Capsules, mode morphs & edge relocation)
            wall0Rect: Config.effectiveBarMeltEnabled
                ? (backgroundSurface.isLeftBar
                    ? Qt.rect(root.barSlideX - 33, 0, 32, parent.height)
                    : Qt.rect(parent.width + root.barSlideX + 1, 0, 32, parent.height))
                : Qt.rect(0, 0, 0, 0)

            // wall1: top screen wall (melts bar top corner, Full<->Island detachment, top-hugged popout & top ControlPanel)
            wall1Rect: {
                if (!Config.effectiveBarMeltEnabled)
                    return Qt.rect(0, 0, 0, 0);
                if (verticalControlPanelHost.showing)
                    return Qt.rect(0, -33, parent.width, 32);
                var extra = verticalPopoutHost.hugStart ? verticalPopoutHost.blobCardRect.width : 0;
                var w = root.barThickness + 2 + extra;
                var wx = backgroundSurface.isLeftBar ? (backgroundSurface.barX - 2) : (backgroundSurface.barX + root.barThickness + 2 - w);
                return Qt.rect(wx, -33, w, 32);
            }

            // wall2: bottom screen wall (melts bar bottom corner, Full<->Island detachment, bottom-hugged popout & bottom Launcher)
            wall2Rect: {
                if (!Config.effectiveBarMeltEnabled)
                    return Qt.rect(0, 0, 0, 0);
                if (verticalLauncherHost.showing)
                    return Qt.rect(0, parent.height + 1, parent.width, 32);
                var extra = verticalPopoutHost.hugEnd ? verticalPopoutHost.blobCardRect.width : 0;
                var w = root.barThickness + 2 + extra;
                var wx = backgroundSurface.isLeftBar ? (backgroundSurface.barX - 2) : (backgroundSurface.barX + root.barThickness + 2 - w);
                return Qt.rect(wx, parent.height + 1, w, 32);
            }
        }
    }

    LiquidPopoutHost {
        id: verticalControlPanelHost

        z: 3
        anchors.fill: parent
        edge: "top"
        allowedMenus: "controlpanel"
        barThickness: 0
        smoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 0
        weldToBar: Config.effectiveBarMeltEnabled
        allowWallHug: false
        cardRadius: Config.effectiveBarMeltEnabled ? Math.round(Config.effectiveBarCapsuleRadius * 1.33) : Config.effectiveMenuRadius
        edgeGap: Config.effectiveBarMeltEnabled ? 0 : 10

        activeMenuName: root.activeMenuName
        anchorAlong: -1
        triggerSpan: 220
        pendingControlPanelTab: root.pendingControlPanelTab
        hoverMenusEnabled: root.hoverMenusEnabled

        primary: root.primary
        secondary: root.secondary
        background: root.background
        surfaceContainer: root.surfaceContainer
        on_primary: root.on_primary
        textColor: root.text

        onRequestClose: root.closeMenus()
        onRequestToggleMenu: function(menuName, zone) { root.toggleMenu(menuName, zone); }
        onRequestOpenControlPanel: function(tab) { root.openControlPanel(tab, "center"); }
        onPopoutHoverChanged: function(hovered) {
            if (hovered) root.popoutBodyTouched = true;
            root.updateControlPanelMenuHover(hovered);
        }
    }

    LiquidPopoutHost {
        id: verticalLauncherHost

        readonly property bool _sideIntegrated: root.isBarLauncherOwner && (root.activeMenuName === "launcher" || (!root.anyMenuOpen && root.lastMenuName === "launcher"))

        z: 3
        x: _sideIntegrated ? root.totalBarSlideX : 0
        y: 0
        width: parent.width
        height: parent.height
        visible: true
        edge: _sideIntegrated ? root.barPosition : "bottom"
        allowedMenus: "center"
        barThickness: _sideIntegrated ? root.barThickness : 0
        smoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 0
        weldToBar: Config.effectiveBarMeltEnabled
        allowWallHug: _sideIntegrated && Config.effectiveBarMeltEnabled && root.mode !== 0
        cardRadius: Config.effectiveBarMeltEnabled ? Math.round(Config.effectiveBarCapsuleRadius * 1.33) : Config.effectiveMenuRadius
        edgeGap: Config.effectiveBarMeltEnabled ? 0 : 10
        minBound: (_sideIntegrated && root.mode === 0) ? ((parent.height - root.contentSpan) * 0.5) : 0
        maxBound: (_sideIntegrated && root.mode === 0) ? ((parent.height + root.contentSpan) * 0.5) : parent.height

        activeMenuName: (root.activeMenuName === "launcher" && !root.isBarLauncherOwner) ? "" : root.activeMenuName
        anchorAlong: -1
        triggerSpan: _sideIntegrated ? 180 : 220
        pendingControlPanelTab: root.pendingControlPanelTab
        hoverMenusEnabled: root.hoverMenusEnabled

        primary: root.primary
        secondary: root.secondary
        background: root.background
        surfaceContainer: root.surfaceContainer
        on_primary: root.on_primary
        textColor: root.text

        onRequestClose: root.closeMenus()
        onRequestToggleMenu: function(menuName, zone) { root.toggleMenu(menuName, zone); }
        onRequestOpenControlPanel: function(tab) { root.openControlPanel(tab, "center"); }
        onPopoutHoverChanged: function(hovered) {
            if (hovered) root.popoutBodyTouched = true;
            root.updateLauncherMenuHover(hovered);
        }
    }

    Item {
        id: cpTopEdgeSensor

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: 320
        height: 10
        z: 10
        visible: root.hoverMenusEnabled

        HoverHandler {
            enabled: root.hoverMenusEnabled
            onHoveredChanged: root.handleControlPanelHover(hovered)
        }
    }

    Item {
        id: launcherBottomEdgeSensor

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: 320
        height: 10
        z: 10
        visible: root.hoverMenusEnabled && root.isDefaultLauncher

        HoverHandler {
            enabled: root.hoverMenusEnabled && root.isDefaultLauncher
            onHoveredChanged: root.handleLauncherHover(hovered)
        }
    }

    LiquidPopoutHost {
        id: verticalPopoutHost

        z: 3
        x: root.barSlideX
        y: 0
        width: parent.width
        height: parent.height

        edge: root.barPosition
        allowedMenus: "popout"
        barThickness: root.barThickness
        smoothK: Config.effectiveBarMeltEnabled ? Config.effectiveBarMeltRadius : 0
        weldToBar: Config.effectiveBarMeltEnabled
        allowWallHug: Config.effectiveBarMeltEnabled && root.mode !== 0
        cardRadius: Config.effectiveBarMeltEnabled ? Math.round(Config.effectiveBarCapsuleRadius * 1.33) : Config.effectiveMenuRadius
        edgeGap: Config.effectiveBarMeltEnabled ? 0 : 8
        minBound: root.mode === 0 ? ((parent.height - root.contentSpan) * 0.5) : 0
        maxBound: root.mode === 0 ? ((parent.height + root.contentSpan) * 0.5) : parent.height

        activeMenuName: root.activeMenuName
        anchorAlong: root.activeAppletCenterY
        triggerSpan: root.activeAppletSpan
        pendingControlPanelTab: root.pendingControlPanelTab
        hoverMenusEnabled: root.hoverMenusEnabled

        primary: root.primary
        secondary: root.secondary
        background: root.background
        surfaceContainer: root.surfaceContainer
        on_primary: root.on_primary
        textColor: root.text

        onRequestClose: root.closeMenus()
        onRequestToggleMenu: function(menuName, zone) { root.toggleMenu(menuName, zone); }
        onRequestOpenControlPanel: function(tab) { root.openControlPanel(tab, "center"); }
        onPopoutHoverChanged: function(hovered) { root.updateMenuHover(hovered); }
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

        Workspaces {}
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

        VerticalPlayer {
            id: vPlayerWidget
            Component.onCompleted: root.registerWidgetItem("player", vPlayerWidget)
            Component.onDestruction: root.unregisterWidgetItem("player", vPlayerWidget)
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

        Clock {}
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
        width: root.barThickness
        height: parent.height
        x: root.barPosition === "right" ? (parent.width - width + root.totalBarSlideX) : root.totalBarSlideX
        anchors.verticalCenter: parent.verticalCenter
        visible: (Config.cfg && Config.cfg.barVisualizerEnabled !== undefined) ? Config.cfg.barVisualizerEnabled : false
        opacity: root.relocateContentAlpha
        clip: true

        BarVisualizer {
            width: parent.height
            height: parent.width
            anchors.centerIn: parent
            rotation: root.barPosition === "left" ? 90 : -90
            barRadius: root.mode === 1 ? 0 : Config.effectiveBarCapsuleRadius
            primaryColor: root.primary
            secondaryColor: root.secondary
        }

    }

    Item {
        id: iconsSection

        z: 4
        enabled: !DesktopWidgetService.diyModeActive
        width: root.barThickness
        height: mode === 2 ? parent.height : root.contentSpan
        x: root.barPosition === "right" ? (parent.width - width + root.totalBarSlideX) : root.totalBarSlideX
        anchors.verticalCenter: parent.verticalCenter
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

        Column {
            id: leftElementsLayout

            visible: mode !== 2 || root.hasLeftApplets
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: Config.effectiveBarEdgeSpacing
            spacing: Config.effectiveBarWidgetSpacing

            Behavior on anchors.topMargin {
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

            Repeater {
                model: BarAppletService.getGroupedApplets(BarAppletService.leftApplets)

                delegate: WidgetGroupDelegate {
                    zone: "left"
                }

            }

        }

        Column {
            id: centerElementsLayout

            visible: (mode !== 2 || root.hasCenterApplets) && opacity > 0.005
            anchors.centerIn: parent
            spacing: Config.effectiveBarWidgetSpacing
            opacity: root.isBarIntegratedLauncher ? 0.0 : 1.0
            scale: root.isBarIntegratedLauncher ? 0.88 : 1.0
            enabled: !root.isBarIntegratedLauncher

            Behavior on opacity {
                NumberAnimation { duration: Motion.dur(150); easing.type: Easing.OutCubic }
            }

            Behavior on scale {
                NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
            }

            Behavior on spacing {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                model: BarAppletService.getGroupedApplets(BarAppletService.centerApplets)

                delegate: WidgetGroupDelegate {
                    zone: "center"
                }

            }

        }

        Column {
            id: rightElementsLayout

            visible: mode !== 2 || root.hasRightApplets
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: Config.effectiveBarEdgeSpacing
            spacing: Config.effectiveBarWidgetSpacing

            Behavior on anchors.bottomMargin {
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

            Repeater {
                model: BarAppletService.getGroupedApplets(BarAppletService.rightApplets)

                delegate: WidgetGroupDelegate {
                    zone: "right"
                }

            }

        }

    }

    BarDiyOverlay {
        x: iconsSection.x
        y: iconsSection.y
        width: iconsSection.width
        height: iconsSection.height
        isVertical: true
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

    component SingleWidgetLoader: Loader {
        id: swl

        property string zone: ""
        required property var modelData
        readonly property var appletData: modelData
        property string targetZone: zone

        visible: appletData && appletData.visible !== false
        active: visible
        Layout.preferredWidth: Math.min(item ? (item.implicitWidth > 0 ? item.implicitWidth : item.width) : Math.round(22 * Config.barScale), root.barThickness - 4)
        Layout.preferredHeight: item ? (item.implicitHeight > 0 ? item.implicitHeight : item.height) : Math.round(22 * Config.barIconScale)
        Layout.alignment: Qt.AlignHCenter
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
        readonly property real capsuleWidth: Math.min(Math.round(24 * Config.barScale), root.barThickness - 4)
        readonly property real capsuleVerticalPadding: Config.effectiveBarCapsulePadding

        implicitWidth: isGroup ? capsuleWidth : Math.min(singleLoader.implicitWidth, root.barThickness - 4)
        implicitHeight: isGroup ? (groupRow.implicitHeight + (capsuleVerticalPadding * 2)) : singleLoader.implicitHeight
        width: implicitWidth
        height: implicitHeight
        anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined

        Item {
            id: groupItem

            visible: wgd.isGroup
            implicitWidth: wgd.capsuleWidth
            implicitHeight: groupRow.implicitHeight + (wgd.capsuleVerticalPadding * 2)
            anchors.centerIn: parent
            height: implicitHeight
            width: implicitWidth

            Rectangle {
                anchors.fill: parent
                color: root.color1
                opacity: 0.25
                radius: Config.barInnerRadius(Math.min(width, height))
            }

            Column {
                id: groupRow

                anchors.centerIn: parent
                spacing: Config.effectiveBarCapsuleWidgetSpacing

                Behavior on spacing {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                Repeater {
                    model: (wgd.modelData && wgd.modelData.isGroup) ? wgd.modelData.items : []

                    delegate: SingleWidgetLoader {
                        zone: wgd.zone
                        anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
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

    Behavior on barSlideX {
        Anim {
            type: "expressive"
            duration: 450
        }

    }

    readonly property rect _hoverMaskRect: {
        if (!root.anyMenuOpen || !root.menuOpenedByHover || root._fullScreenMaskActive)
            return Qt.rect(0, 0, 0, 0);
        if (verticalPopoutHost.isOpen)
            return verticalPopoutHost.inputMaskRect;
        if (verticalControlPanelHost.isOpen)
            return verticalControlPanelHost.inputMaskRect;
        if (verticalLauncherHost.isOpen)
            return verticalLauncherHost.inputMaskRect;
        return Qt.rect(0, 0, 0, 0);
    }

    mask: Region {
        Region {
            x: root.maskX
            y: root.maskY
            width: root.maskWidth
            height: root.maskHeight
        }

        Region {
            x: root._hoverMaskRect.x
            y: root._hoverMaskRect.y
            width: root._hoverMaskRect.width
            height: root._hoverMaskRect.height
        }

        Region {
            item: (!DesktopWidgetService.diyModeActive && root.hoverMenusEnabled && (!root.isAnyMenuOpenOrClosing || root.controlPanelOpen)) ? cpTopEdgeSensor : null
        }

        Region {
            item: (!DesktopWidgetService.diyModeActive && root.hoverMenusEnabled && root.isDefaultLauncher && (!root.isAnyMenuOpenOrClosing || root.launcherOpen)) ? launcherBottomEdgeSensor : null
        }
    }

}
