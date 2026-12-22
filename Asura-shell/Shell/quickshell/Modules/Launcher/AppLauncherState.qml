pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Asura
import qs.Services
import "LauncherMath.js" as LauncherMath

Singleton {
    id: root

    property bool launcherVisible: false
    property string activeScreenName: ""
    property string activeHostType: "" // "dock" | "bar" | "standalone" | "center" | ""
    property string activeEdge: ""     // "bottom" | "top" | "left" | "right" | "center" | ""
    property string activeView: "launcher" // "launcher" | "wallpaper" | "presets"
    property var recentIds: []
    property var _barVisibleByScreen: ({})
    property int _barVisRevision: 0

    readonly property string effectivePosition: Config.effectiveLauncherPosition

    function setBarVisible(screenName, isVis) {
        if (!screenName || screenName === "")
            return;
        var b = Boolean(isVis);
        if (_barVisibleByScreen[screenName] === b)
            return;
        var next = Object.assign({}, _barVisibleByScreen);
        next[screenName] = b;
        _barVisibleByScreen = next;
        _barVisRevision++;
    }

    function isBarVisibleOnScreen(screenName) {
        var _rev = _barVisRevision;
        var autoHideOn = Boolean(Config.cfg && Config.cfg.autoHide === true);
        if (!autoHideOn)
            return true;
        if (screenName && _barVisibleByScreen[screenName] !== undefined)
            return Boolean(_barVisibleByScreen[screenName]);
        return false;
    }

    function resolveMonitorName(monitorName) {
        if (monitorName && monitorName !== "")
            return monitorName;
        var focused = MenuService.getFocusedMonitorName();
        if (focused && focused !== "")
            return focused;
        if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
            return Hyprland.focusedMonitor.name;
        var screens = Quickshell.screens || [];
        return screens.length > 0 ? screens[0].name : "";
    }

    // Per-monitor integration resolver: safe across heterogeneous multi-monitor setups
    // (e.g. Dock on primary monitor only, Bar on all monitors) and respects Bar auto-hide.
    function resolveTargetForScreen(screenName) {
        var mon = resolveMonitorName(screenName);
        var dockVisible = (mon !== "") ? DockService.shouldShowOnScreen(mon) : false;
        var barVisible = (mon !== "") ? isBarVisibleOnScreen(mon) : !(Config.cfg && Config.cfg.autoHide === true);
        return LauncherMath.resolveLauncherTarget({
            launcherPosition: Config.effectiveLauncherPosition,
            barPosition: Config.barPosition,
            dockPosition: Config.dockPosition,
            dockVisibleOnScreen: dockVisible,
            barVisibleOnScreen: barVisible
        });
    }

    function markHostOpen(screenName, hostType, edge, viewName) {
        activeScreenName = screenName || "";
        activeHostType = hostType || "";
        activeEdge = edge || "";
        activeView = viewName || "launcher";
        launcherVisible = (activeScreenName !== "" && activeHostType !== "");
    }

    function clearHostOpen(screenName, hostType) {
        if (screenName && activeScreenName !== "" && activeScreenName !== screenName)
            return;
        if (hostType && activeHostType !== "" && activeHostType !== hostType)
            return;
        activeScreenName = "";
        activeHostType = "";
        activeEdge = "";
        activeView = "launcher";
        launcherVisible = false;
    }

    function toggle() {
        var mon = resolveMonitorName("");
        MenuService.toggleLauncherRequested(mon);
    }

    function show() {
        launcherVisible = true;
    }

    function hide() {
        activeScreenName = "";
        activeHostType = "";
        activeEdge = "";
        activeView = "launcher";
        launcherVisible = false;
    }

    function _handleManagedHostRequest(monitorName, toggleMode, viewName) {
        if (DesktopWidgetService.diyModeActive)
            return;
        var mon = resolveMonitorName(monitorName);
        if (mon === "")
            return;
        var view = viewName || "launcher";
        var target = resolveTargetForScreen(mon);
        if (target.host === "dock" || target.host === "standalone") {
            if (toggleMode && launcherVisible && activeScreenName === mon && activeHostType === target.host && activeView === view) {
                hide();
            } else {
                markHostOpen(mon, target.host, target.edge, view);
            }
        } else if (activeHostType === "dock" || activeHostType === "standalone") {
            // Another host ("bar" | "center") owns this monitor; retract dock/standalone cleanly
            hide();
        }
    }

    Connections {
        target: MenuService

        function onToggleLauncherRequested(monitorName) {
            root._handleManagedHostRequest(monitorName, true, "launcher");
        }

        function onOpenLauncherRequested(monitorName) {
            root._handleManagedHostRequest(monitorName, false, "launcher");
        }

        function onToggleWallpaperRequested(monitorName) {
            root._handleManagedHostRequest(monitorName, true, "wallpaper");
        }

        function onTogglePresetsRequested(monitorName) {
            root._handleManagedHostRequest(monitorName, true, "presets");
        }

        function onCloseAllRequested() {
            root.hide();
        }
    }

    // Close active launcher cleanly if user changes layout/dock/bar position while open
    Connections {
        target: Config

        function onEffectiveLauncherPositionChanged() {
            if (root.launcherVisible)
                MenuService.closeAll();
        }
        function onBarPositionChanged() {
            if (root.launcherVisible)
                MenuService.closeAll();
        }
        function onDockPositionChanged() {
            if (root.launcherVisible)
                MenuService.closeAll();
        }
        function onDockEnabledChanged() {
            if (root.launcherVisible)
                MenuService.closeAll();
        }
        function onDockMonitorModeChanged() {
            if (root.launcherVisible)
                MenuService.closeAll();
        }
    }

    FileView {
        id: recentsFile
        path: Quickshell.env("HOME") + "/.config/asura/launcher_recents.json"
        watchChanges: false
        onLoaded: {
            try {
                var raw = recentsFile.text();
                if (raw && raw.trim() !== "") {
                    var parsed = JSON.parse(raw);
                    if (Array.isArray(parsed))
                        root.recentIds = parsed;
                }
            } catch (e) {
                root.recentIds = [];
            }
        }
        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound) {
                root.recentIds = [];
                recentsFile.setText("[]");
            }
        }
    }

    function _saveRecents() {
        recentsFile.setText(JSON.stringify(root.recentIds || []));
    }

    function recordLaunch(id) {
        var list = (recentIds || []).slice();
        var idx = list.indexOf(id);
        if (idx !== -1) list.splice(idx, 1);
        list.unshift(id);
        if (list.length > 12) list = list.slice(0, 12);
        recentIds = list;
        _saveRecents();
    }

    function clearRecents() {
        recentIds = [];
        _saveRecents();
    }
}
