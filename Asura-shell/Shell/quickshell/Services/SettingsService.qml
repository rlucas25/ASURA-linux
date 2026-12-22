pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Animations
import qs.Asura

Item {
    id: root

    property bool isOpen: false
    property string currentTab: "network"
    property bool pendingKeyRecorder: false
    property var activeWindow: null
    property string openedWorkspaceKey: ""
    property string transitionMode: "" // "" | "opening" | "closing"
    property string transitionMonitor: ""
    property bool liquidHandoffPending: false
    property bool windowReady: false
    property bool _handoffRequested: false
    property var _barAnchors: ({})
    property int barAnchorsRevision: 0

    function registerBarAnchor(screenName, centerAlong, halfSpan) {
        if (!screenName) return;
        var key = String(screenName);
        var ca = Number(centerAlong) || 0;
        var hs = Math.max(0, Number(halfSpan) || 0);
        var prev = root._barAnchors[key];
        if (prev && Math.abs(prev.centerAlong - ca) < 0.5 && Math.abs(prev.halfSpan - hs) < 0.5)
            return;
        var next = Object.assign({}, root._barAnchors);
        next[key] = { "centerAlong": ca, "halfSpan": hs };
        root._barAnchors = next;
        root.barAnchorsRevision++;
    }

    function barAnchorFor(screenName) {
        var key = String(screenName || "");
        return (root._barAnchors && root._barAnchors[key]) ? root._barAnchors[key] : null;
    }

    signal keyRecorderRequested()
    signal liquidHandoffReady()
    signal closeTakeoverReady()

    Timer {
        id: transitionSafetyTimer
        interval: 1800
        repeat: false
        onTriggered: root.finishLiquidTransition()
    }

    function _focusedMonitorName() {
        return (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
            ? String(Hyprland.focusedMonitor.name)
            : "";
    }

    function triggerLiquidOpen() {
        if (Motion.reduce) {
            root.liquidHandoffPending = false;
            root._handoffRequested = false;
            root.transitionMode = "";
            return;
        }
        root.transitionMonitor = root._focusedMonitorName();
        root.windowReady = false;
        root._handoffRequested = false;
        root.liquidHandoffPending = true;
        root.transitionMode = "opening";
        transitionSafetyTimer.restart();
    }

    function markWindowReady() {
        root.windowReady = true;
        if (root._handoffRequested && root.liquidHandoffPending) {
            root._handoffRequested = false;
            root.liquidHandoffPending = false;
            root.liquidHandoffReady();
        }
    }

    function notifyLiquidHandoffReady() {
        root._handoffRequested = true;
        if (root.liquidHandoffPending && root.windowReady) {
            root._handoffRequested = false;
            root.liquidHandoffPending = false;
            root.liquidHandoffReady();
        }
    }

    function triggerLiquidClose() {
        if (Motion.reduce) {
            root.finishLiquidTransition();
            root.closeTakeoverReady();
            return;
        }
        root.transitionMonitor = root._focusedMonitorName();
        root.liquidHandoffPending = false;
        root._handoffRequested = false;
        root.transitionMode = "closing";
        transitionSafetyTimer.restart();
    }

    function notifyCloseTakeoverReady() {
        root.closeTakeoverReady();
    }

    function finishLiquidTransition() {
        transitionSafetyTimer.stop();
        root._handoffRequested = false;
        if (root.liquidHandoffPending) {
            root.liquidHandoffPending = false;
            root.liquidHandoffReady();
        }
        root.transitionMode = "";
    }

    Timer {
        id: reopenTimer
        interval: 40
        repeat: false
        onTriggered: {
            root.openedWorkspaceKey = root._currentWorkspaceKey();
            root.triggerLiquidOpen();
            root.isOpen = true;
        }
    }

    function _currentWorkspaceKey() {
        var monName = (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
            ? String(Hyprland.focusedMonitor.name)
            : "";
        var wsId = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id !== undefined)
            ? String(Hyprland.focusedWorkspace.id)
            : "";
        var wsName = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.name)
            ? String(Hyprland.focusedWorkspace.name)
            : "";
        return monName + "|" + wsId + "|" + wsName;
    }

    function _isSettingsOnCurrentWorkspace() {
        // 1. Prefer live Hyprland client/monitor state from DockService when available
        if (typeof DockService !== "undefined" && DockService.monitorsInfo && DockService.monitorsInfo.length > 0 && DockService.runningClients) {
            var focusedMon = null;
            for (var i = 0; i < DockService.monitorsInfo.length; i++) {
                if (DockService.monitorsInfo[i] && DockService.monitorsInfo[i].focused) {
                    focusedMon = DockService.monitorsInfo[i];
                    break;
                }
            }
            if (focusedMon) {
                var settingsClient = null;
                for (var j = 0; j < DockService.runningClients.length; j++) {
                    var c = DockService.runningClients[j];
                    if (!c) continue;
                    var cls = String(c.class || c.initialClass || "").toLowerCase();
                    if (cls === "org.quickshell" || cls === "asura-settings") {
                        settingsClient = c;
                        break;
                    }
                }
                if (settingsClient) {
                    if (settingsClient.monitorName && focusedMon.name && settingsClient.monitorName !== focusedMon.name)
                        return false;
                    var activeSpecialId = focusedMon.activeSpecialWorkspaceId || 0;
                    var activeSpecialName = String(focusedMon.activeSpecialWorkspaceName || "").trim();
                    var cWsId = settingsClient.workspaceId || 0;
                    var cWsName = String(settingsClient.workspaceName || "").trim();
                    if (activeSpecialId < 0 || activeSpecialName !== "") {
                        return (activeSpecialId < 0 && cWsId === activeSpecialId)
                            || (activeSpecialName !== "" && cWsName === activeSpecialName);
                    }
                    var activeWsId = focusedMon.activeWorkspaceId || 0;
                    var activeWsName = String(focusedMon.activeWorkspaceName || "").trim();
                    return (activeWsId !== 0 && cWsId === activeWsId)
                        || (activeWsName !== "" && cWsName === activeWsName);
                }
            }
        }

        // 2. Fallback to comparing focused monitor/workspace key captured on open
        var curKey = _currentWorkspaceKey();
        if (root.openedWorkspaceKey !== "" && curKey !== "||") {
            return root.openedWorkspaceKey === curKey;
        }
        return true;
    }

    function _reopenOnCurrentWorkspace() {
        closeSafetyTimer.stop();
        root.forceClose();
        reopenTimer.restart();
    }

    Timer {
        id: closeSafetyTimer
        interval: 600
        repeat: false
        onTriggered: {
            if (root.isOpen && (!root.activeWindow || !root.activeWindow.visible)) {
                root.forceClose();
            }
        }
    }

    function open(tabName) {
        closeSafetyTimer.stop();
        reopenTimer.stop();
        if (tabName && typeof tabName === "string" && tabName.length > 0) {
            root.currentTab = tabName;
        }
        if (root.isOpen) {
            if (root.liquidHandoffPending) {
                if (root.activeWindow && typeof root.activeWindow.navigateToRoute === "function") {
                    root.activeWindow.navigateToRoute(root.currentTab);
                }
                return;
            }
            if (root.activeWindow) {
                if (!root._isSettingsOnCurrentWorkspace()) {
                    root._reopenOnCurrentWorkspace();
                    return;
                }
                if (typeof root.activeWindow.openTab === "function") {
                    root.activeWindow.openTab(root.currentTab);
                }
                if (root.activeWindow.focusTimer) {
                    root.activeWindow.focusTimer.restart();
                }
                return;
            }
        }
        root.openedWorkspaceKey = root._currentWorkspaceKey();
        root.triggerLiquidOpen();
        root.isOpen = true;
    }

    function close() {
        reopenTimer.stop();
        closeSafetyTimer.restart();
        if (root.activeWindow && typeof root.activeWindow.closeWindow === "function" && root.isOpen) {
            root.activeWindow.closeWindow();
        } else {
            root.forceClose();
        }
    }

    function forceClose() {
        closeSafetyTimer.stop();
        if (root.transitionMode === "opening") {
            root.finishLiquidTransition();
        }
        root.isOpen = false;
        root.windowReady = false;
        root.activeWindow = null;
        root.openedWorkspaceKey = "";
    }

    function toggle() {
        if (root.isOpen) {
            if (root.activeWindow && root.activeWindow.isClosing) {
                root.open();
                return;
            }
            root.close();
        } else {
            root.open();
        }
    }

    function openTab(tabName) {
        root.open(tabName);
    }

    function openKeyRecorder() {
        root.currentTab = "shortcuts";
        if (root.isOpen && root.activeWindow) {
            if (typeof root.activeWindow.openKeyRecorder === "function") {
                root.activeWindow.openKeyRecorder({
                    id: "new",
                    label: "Custom Hotkey",
                    chord: "SUPER + ALT + K",
                    action: "exec",
                    value: "kitty",
                    isCustom: true
                });
            }
        } else {
            root.pendingKeyRecorder = true;
            root.open("shortcuts");
        }
    }

    function toggleAppHidden(appId) {
        if (!appId || !Config.cfg) return;
        var norm = String(appId).trim().replace(/\.desktop$/i, "");
        var list = Config.toArray(Config.cfg.launcherHiddenApps);
        var idx = -1;
        for (var i = 0; i < list.length; i++) {
            if (String(list[i]).trim().replace(/\.desktop$/i, "") === norm) {
                idx = i;
                break;
            }
        }
        if (idx !== -1) {
            list.splice(idx, 1);
        } else {
            list.push(norm);
        }
        Config.cfg.launcherHiddenApps = list;
        Config.save();
    }

    function unhideAllApps() {
        if (Config.cfg) {
            Config.cfg.launcherHiddenApps = [];
            Config.save();
        }
    }

    function toggleTemplate(tplName) {
        if (!tplName || !Config.cfg) return;
        var list = Config.toArray(Config.cfg.disabledTemplates);
        var idx = list.indexOf(tplName);
        if (idx !== -1) {
            list.splice(idx, 1);
        } else {
            list.push(tplName);
        }
        Config.cfg.disabledTemplates = list;
        Config.save();
    }

    function applyTemplatesNow() {
        applyTemplatesProc.running = false;
        applyTemplatesProc.running = true;
    }

    readonly property string switchwallScriptPath: {
        var p = (typeof Quickshell.shellPath === "function")
            ? Quickshell.shellPath("scripts/colors/switchwall.sh").toString()
            : (Quickshell.env("HOME") + "/.local/share/asura/Shell/quickshell/scripts/colors/switchwall.sh");
        return p.replace(/^file:\/\//, "").replace(/^file:/, "");
    }

    Process {
        id: applyTemplatesProc
        command: ["/usr/bin/bash", root.switchwallScriptPath]
        running: false
    }

    Connections {
        target: MenuService
        function onOpenSettingsTabRequested(tabName) {
            root.openTab(tabName);
        }
    }

    IpcHandler {
        target: "settings"

        function toggle() {
            root.toggle();
        }

        function open() {
            root.open();
        }

        function openTab(tabName: string) {
            root.openTab(tabName);
        }

        function search(query: string) {
            root.open();
            if (root.activeWindow && typeof root.activeWindow.setSearchQuery === "function") {
                root.activeWindow.setSearchQuery(query);
            }
        }

        function openKeyRecorder() {
            root.openKeyRecorder();
        }

        function close() {
            root.close();
        }

        function reload() {
            Quickshell.reload(true);
        }

        function toggleAppHidden(appId: string) {
            root.toggleAppHidden(appId);
        }

        function unhideAllApps() {
            root.unhideAllApps();
        }

        function scrollTo(y: real) {
            if (root.activeWindow && typeof root.activeWindow.scrollTo === "function") {
                root.activeWindow.scrollTo(y);
            }
        }

        function setClockFormat(fmt: string) {
            Config.cfg.clockFormat = fmt;
            Config.save();
        }

        function setClock24h(val: bool) {
            Config.cfg.clock24h = val;
            Config.save();
        }

        function setWeekStartsOnMonday(val: bool) {
            Config.cfg.weekStartsOnMonday = val;
            Config.save();
        }

        function setHardwareHidePercent(val: bool) {
            Config.cfg.hardwareHidePercent = val;
            Config.save();
        }

        function setHardwareShowAbsolute(val: bool) {
            Config.cfg.hardwareShowAbsolute = val;
            Config.save();
        }

        function setBarWidgetHoverTextEnabled(val: bool) {
            Config.cfg.barWidgetHoverTextEnabled = val;
            Config.save();
        }

        function setBarHoverMenusEnabled(val: bool) {
            Config.cfg.barHoverMenusEnabled = val;
            Config.save();
        }

        function setAppTheming(val: bool) {
            Config.cfg.appThemingEnabled = val;
            Config.save();
        }

        function toggleTemplate(name: string) {
            root.toggleTemplate(name);
        }

        function applyTemplates() {
            root.applyTemplatesNow();
        }
    }
}
