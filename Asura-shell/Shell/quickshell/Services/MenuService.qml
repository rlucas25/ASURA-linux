pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property var openSources: []
    readonly property bool hasOpenMenu: openSources.length > 0

    signal closeAllRequested()
    signal toggleLauncherRequested(string monitorName)
    signal openLauncherRequested(string monitorName)
    signal toggleWallpaperRequested(string monitorName)
    signal togglePresetsRequested(string monitorName)
    signal toggleControlPanelRequested(string monitorName)
    signal togglePlayerRequested(string monitorName)
    signal toggleRightMenuRequested(string menuType, string monitorName)
    signal toggleShortcutsOverlayRequested(string monitorName)
    signal openShortcutsOverlayRequested(string monitorName)
    signal closeShortcutsOverlayRequested()
    signal openSettingsTabRequested(string tabName)

    function registerMenuOpen(source) {
        var list = openSources.slice();
        for (var i = 0; i < list.length; i++) {
            if (list[i] !== source && list[i]) {
                if (typeof list[i].closeMenus === "function")
                    list[i].closeMenus();
                else if (typeof list[i].close === "function")
                    list[i].close();
            }
        }
        openSources = [source];
    }

    function unregisterMenuOpen(source) {
        var list = openSources.slice();
        var idx = list.indexOf(source);
        if (idx !== -1) {
            list.splice(idx, 1);
            openSources = list;
        }
    }

    function closeAll() {
        openSources = [];
        closeAllRequested();
    }

    function getFocusedMonitorName() {
        return (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name) ? Hyprland.focusedMonitor.name : "";
    }

    function toggleShortcutsOverlay(monitorName) {
        var m = (monitorName && monitorName !== "") ? monitorName : root.getFocusedMonitorName();
        root.toggleShortcutsOverlayRequested(m);
    }

    function openShortcutsOverlay(monitorName) {
        var m = (monitorName && monitorName !== "") ? monitorName : root.getFocusedMonitorName();
        root.openShortcutsOverlayRequested(m);
    }

    function closeShortcutsOverlay() {
        root.closeShortcutsOverlayRequested();
    }

    function openSettingsTab(tabName) {
        root.openSettingsTabRequested(tabName || "");
    }

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            if (root.hasOpenMenu)
                root.closeAll();
        }
        function onFocusedMonitorChanged() {
            if (root.hasOpenMenu)
                root.closeAll();
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle() { if (!DesktopWidgetService.diyModeActive) root.toggleLauncherRequested(root.getFocusedMonitorName()); }
        function open() { if (!DesktopWidgetService.diyModeActive) root.openLauncherRequested(root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle() { if (!DesktopWidgetService.diyModeActive) root.toggleWallpaperRequested(root.getFocusedMonitorName()); }
        function open() { if (!DesktopWidgetService.diyModeActive) root.toggleWallpaperRequested(root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "presets"
        function toggle() { if (!DesktopWidgetService.diyModeActive) root.togglePresetsRequested(root.getFocusedMonitorName()); }
        function open() { if (!DesktopWidgetService.diyModeActive) root.togglePresetsRequested(root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "preset"
        function toggle() { if (!DesktopWidgetService.diyModeActive) root.togglePresetsRequested(root.getFocusedMonitorName()); }
        function open() { if (!DesktopWidgetService.diyModeActive) root.togglePresetsRequested(root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "controlpanel"
        function toggle() { if (!DesktopWidgetService.diyModeActive) root.toggleControlPanelRequested(root.getFocusedMonitorName()); }
        function open() { if (!DesktopWidgetService.diyModeActive) root.toggleControlPanelRequested(root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "player"
        function toggle() { if (!DesktopWidgetService.diyModeActive) root.togglePlayerRequested(root.getFocusedMonitorName()); }
        function open() { if (!DesktopWidgetService.diyModeActive) root.togglePlayerRequested(root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "wifi"
        function toggle() { if (!DesktopWidgetService.diyModeActive) root.toggleRightMenuRequested("wifi", root.getFocusedMonitorName()); }
        function open() { if (!DesktopWidgetService.diyModeActive) root.toggleRightMenuRequested("wifi", root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle() { if (!DesktopWidgetService.diyModeActive) root.toggleRightMenuRequested("bluetooth", root.getFocusedMonitorName()); }
        function open() { if (!DesktopWidgetService.diyModeActive) root.toggleRightMenuRequested("bluetooth", root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "battery"
        function toggle() { root.toggleRightMenuRequested("battery", root.getFocusedMonitorName()); }
        function open() { root.toggleRightMenuRequested("battery", root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "power"
        function toggle() { root.toggleRightMenuRequested("power", root.getFocusedMonitorName()); }
        function open() { root.toggleRightMenuRequested("power", root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "volume"
        function toggle() { root.toggleRightMenuRequested("volume", root.getFocusedMonitorName()); }
        function open() { root.toggleRightMenuRequested("volume", root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "clipboardBar"
        function toggle() { root.toggleRightMenuRequested("clipboard", root.getFocusedMonitorName()); }
        function open() { root.toggleRightMenuRequested("clipboard", root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "brightness"
        function toggle() { root.toggleRightMenuRequested("brightness", root.getFocusedMonitorName()); }
        function open() { root.toggleRightMenuRequested("brightness", root.getFocusedMonitorName()); }
        function close() { root.closeAll(); }
    }

    IpcHandler {
        target: "shortcuts"
        function toggle() { root.toggleShortcutsOverlay(root.getFocusedMonitorName()); }
        function open() { root.openShortcutsOverlay(root.getFocusedMonitorName()); }
        function close() { root.closeShortcutsOverlay(); }
    }

    IpcHandler {
        target: "keybinds"
        function toggle() { root.toggleShortcutsOverlay(root.getFocusedMonitorName()); }
        function open() { root.openShortcutsOverlay(root.getFocusedMonitorName()); }
        function close() { root.closeShortcutsOverlay(); }
    }
}
