pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Asura

Singleton {
    id: root

    property var monitorsInfo: []
    property var runningClients: []
    property string activeAddress: ""
    property string primaryScreenName: ""
    property string focusedScreenName: ""

    // Unified display lists consumed by AppDock.qml
    property var pinnedItems: []
    property var runningUnpinnedItems: []
    property var dodgeByMonitor: ({})

    readonly property string scriptPath: {
        var p = (typeof Quickshell.shellPath === "function")
            ? Quickshell.shellPath("Services/dock_manager.py").toString()
            : (Quickshell.env("HOME") + "/.local/share/asura/Shell/quickshell/Services/dock_manager.py");
        return p.replace(/^file:\/\//, "").replace(/^file:/, "");
    }

    readonly property var _classAliases: ({
        "code": "code",
        "code-url-handler": "code",
        "vivaldi-stable": "vivaldi-stable",
        "vivaldi": "vivaldi-stable",
        "org.gnome.nautilus": "org.gnome.Nautilus",
        "nautilus": "org.gnome.Nautilus",
        "firefox": "firefox",
        "kitty": "kitty",
        "alacritty": "Alacritty",
        "vesktop": "vesktop",
        "discord": "discord",
        "spotify": "spotify",
        "telegramdesktop": "org.telegram.desktop",
        "org.telegram.desktop": "org.telegram.desktop",
        "obs": "com.obsproject.Studio",
        "gimp": "gimp"
    })

    function _normId(idStr) {
        return String(idStr || "").trim().replace(/\.desktop$/i, "").toLowerCase();
    }

    function _findDesktopEntry(query) {
        var norm = _normId(query);
        if (!norm)
            return null;
        var apps = DesktopEntries.applications.values || [];

        // 1. Exact ID match
        for (var i = 0; i < apps.length; i++) {
            var e = apps[i];
            if (!e) continue;
            if (_normId(e.id) === norm)
                return e;
        }
        // 2. Alias ID match
        var aliasTarget = _classAliases[norm];
        if (aliasTarget) {
            var aliasNorm = _normId(aliasTarget);
            for (var j = 0; j < apps.length; j++) {
                var e2 = apps[j];
                if (!e2) continue;
                if (_normId(e2.id) === aliasNorm)
                    return e2;
            }
        }
        // 3. startupClass or last segment of reverse-DNS id or name match
        for (var k = 0; k < apps.length; k++) {
            var e3 = apps[k];
            if (!e3) continue;
            var eId = _normId(e3.id);
            var shortId = eId.indexOf(".") !== -1 ? eId.substring(eId.lastIndexOf(".") + 1) : eId;
            var sc = _normId(e3.startupClass || "");
            var nm = String(e3.name || "").trim().toLowerCase();
            if ((sc && sc === norm) || shortId === norm || nm === norm)
                return e3;
        }
        // 4. Loose prefix/contains match (e.g. "vivaldi" -> "vivaldi-stable")
        for (var m = 0; m < apps.length; m++) {
            var e4 = apps[m];
            if (!e4) continue;
            var id4 = _normId(e4.id);
            if (id4.indexOf(norm) === 0 || norm.indexOf(id4) === 0)
                return e4;
        }
        return null;
    }

    function _internalAppMeta(keyOrId) {
        var norm = _normId(keyOrId);
        if (norm === "asura-settings" || norm === "org.quickshell") {
            return {
                "appId": "asura-settings",
                "key": "asura-settings",
                "name": qsTr("Asura Settings"),
                "icon": "systemsettings"
            };
        }
        return null;
    }

    function _appKeyForClient(client) {
        var rawClass = client.class || client.initialClass || "";
        var internalMeta = _internalAppMeta(rawClass);
        if (internalMeta)
            return internalMeta.key;
        var entry = _findDesktopEntry(rawClass);
        if (entry && entry.id)
            return _normId(entry.id);
        return _normId(rawClass);
    }

    function rebuildModel() {
        var pinnedIds = Config.cfg ? Config.toArray(Config.cfg.dockPinnedApps) : [];
        var clients = root.runningClients || [];

        // Group running clients by canonical normalized app key
        var groupsByKey = {};
        var unpinnedOrder = [];
        for (var i = 0; i < clients.length; i++) {
            var c = clients[i];
            if (!c) continue;
            var key = _appKeyForClient(c);
            if (!key) continue;
            if (!groupsByKey[key]) {
                groupsByKey[key] = [];
                unpinnedOrder.push(key);
            }
            groupsByKey[key].push(c);
        }

        var pinnedSet = {};
        var nextPinned = [];
        var iconNamesToResolve = [];

        for (var p = 0; p < pinnedIds.length; p++) {
            var rawPinId = String(pinnedIds[p] || "").trim();
            if (!rawPinId) continue;
            var pinInternal = _internalAppMeta(rawPinId);
            var entry = pinInternal ? null : _findDesktopEntry(rawPinId);
            var canonId = pinInternal ? pinInternal.appId : (entry && entry.id ? String(entry.id).replace(/\.desktop$/i, "") : rawPinId.replace(/\.desktop$/i, ""));
            var canonKey = _normId(canonId);
            if (pinnedSet[canonKey])
                continue;
            pinnedSet[canonKey] = true;

            var wins = groupsByKey[canonKey] || [];
            // Also check rawPinId key if alias mapped differently
            var rawKey = _normId(rawPinId);
            if (wins.length === 0 && rawKey !== canonKey && groupsByKey[rawKey]) {
                wins = groupsByKey[rawKey];
                pinnedSet[rawKey] = true;
            }

            var isFoc = false;
            for (var w = 0; w < wins.length; w++) {
                if (wins[w].focused) {
                    isFoc = true;
                    break;
                }
            }

            var iconStr = pinInternal ? pinInternal.icon : ((entry && entry.icon) ? String(entry.icon) : IconService.getAppIcon(canonId, rawPinId));
            if (iconStr)
                iconNamesToResolve.push(iconStr);

            nextPinned.push({
                "appId": canonId,
                "rawPinId": rawPinId,
                "key": canonKey,
                "name": pinInternal ? pinInternal.name : ((entry && entry.name) ? entry.name : ActiveWindowService.getAppFriendlyName(canonId, "")),
                "icon": iconStr,
                "entry": entry,
                "pinned": true,
                "windows": wins,
                "windowCount": wins.length,
                "isRunning": wins.length > 0,
                "isFocused": isFoc
            });
        }

        var nextUnpinned = [];
        var showUnpinned = !Config.cfg || Config.cfg.dockShowRunningUnpinned !== false;
        if (showUnpinned) {
            for (var u = 0; u < unpinnedOrder.length; u++) {
                var uKey = unpinnedOrder[u];
                if (pinnedSet[uKey])
                    continue;
                var uWins = groupsByKey[uKey] || [];
                if (uWins.length === 0)
                    continue;
                var rep = uWins[0];
                var uInternal = _internalAppMeta(uKey) || _internalAppMeta(rep.class || rep.initialClass || "");
                var uEntry = uInternal ? null : _findDesktopEntry(rep.class || rep.initialClass || uKey);
                var uAppId = uInternal ? uInternal.appId : ((uEntry && uEntry.id) ? String(uEntry.id).replace(/\.desktop$/i, "") : (rep.class || uKey));
                var uName = uInternal ? uInternal.name : ((uEntry && uEntry.name) ? uEntry.name : ActiveWindowService.getAppFriendlyName(rep.class, rep.title));
                var uIcon = uInternal ? uInternal.icon : ((uEntry && uEntry.icon) ? String(uEntry.icon) : IconService.getAppIcon(rep.class, rep.title));
                if (uIcon)
                    iconNamesToResolve.push(uIcon);

                var uFocused = false;
                for (var uw = 0; uw < uWins.length; uw++) {
                    if (uWins[uw].focused) {
                        uFocused = true;
                        break;
                    }
                }

                nextUnpinned.push({
                    "appId": uAppId,
                    "rawPinId": uAppId,
                    "key": uKey,
                    "name": uName,
                    "icon": uIcon,
                    "entry": uEntry,
                    "pinned": false,
                    "windows": uWins,
                    "windowCount": uWins.length,
                    "isRunning": true,
                    "isFocused": uFocused
                });
            }
        }

        root.pinnedItems = nextPinned;
        root.runningUnpinnedItems = nextUnpinned;

        if (iconNamesToResolve.length > 0 && typeof GtkThemeService !== "undefined") {
            GtkThemeService.resolveIcons(iconNamesToResolve);
        }

        recomputeDodge();
    }

    function recomputeDodge() {
        var mons = root.monitorsInfo || [];
        var clients = root.runningClients || [];
        var pos = Config.dockPosition;
        var iconSz = (Config.cfg && Config.cfg.dockIconSize) ? Config.cfg.dockIconSize : 44;
        var edgeMargin = (Config.cfg && Config.cfg.dockEdgeMargin !== undefined) ? Config.cfg.dockEdgeMargin : 10;
        var dockThickness = iconSz + 22;
        var sameEdgeAsBar = (pos === Config.barPosition);
        var barOffset = sameEdgeAsBar ? ((Config.cfg && Config.cfg.barThickness ? Config.cfg.barThickness : 36) + 10) : 0;
        var totalDepth = dockThickness + edgeMargin + barOffset + 4;

        var nextMap = {};
        for (var i = 0; i < mons.length; i++) {
            var m = mons[i];
            if (!m || !m.name) continue;
            var mx = m.x || 0;
            var my = m.y || 0;
            var mw = m.width || 1920;
            var mh = m.height || 1080;
            var activeWs = m.activeWorkspaceId || 0;
            var activeWsName = String(m.activeWorkspaceName || "").trim();
            var activeSpecialWs = (m.activeSpecialWorkspaceId !== undefined && m.activeSpecialWorkspaceId !== null)
                ? m.activeSpecialWorkspaceId : 0;
            var activeSpecialName = String(m.activeSpecialWorkspaceName || "").trim();

            var dx1 = 0, dy1 = 0, dx2 = 0, dy2 = 0;
            if (pos === "top") {
                var sw = mw * 0.70;
                dx1 = mx + (mw - sw) / 2.0;
                dx2 = dx1 + sw;
                dy1 = my;
                dy2 = my + totalDepth;
            } else if (pos === "left") {
                var sh = mh * 0.70;
                dx1 = mx;
                dx2 = mx + totalDepth;
                dy1 = my + (mh - sh) / 2.0;
                dy2 = dy1 + sh;
            } else if (pos === "right") {
                var sh2 = mh * 0.70;
                dx1 = mx + mw - totalDepth;
                dx2 = mx + mw;
                dy1 = my + (mh - sh2) / 2.0;
                dy2 = dy1 + sh2;
            } else {
                var sw2 = mw * 0.70;
                dx1 = mx + (mw - sw2) / 2.0;
                dx2 = dx1 + sw2;
                dy1 = my + mh - totalDepth;
                dy2 = my + mh;
            }

            var dodged = false;
            for (var cIdx = 0; cIdx < clients.length; cIdx++) {
                var c = clients[cIdx];
                if (!c)
                    continue;
                var cWsId = c.workspaceId || 0;
                var cWsName = String(c.workspaceName || "").trim();
                var onNormal = (activeWs !== 0 && cWsId === activeWs) || (activeWsName !== "" && cWsName === activeWsName);
                var onSpecial = (activeSpecialWs < 0 && cWsId === activeSpecialWs) || (activeSpecialName !== "" && cWsName === activeSpecialName);
                if (!onNormal && !onSpecial)
                    continue;
                if (c.monitorName && c.monitorName !== m.name)
                    continue;
                if (c.fullscreen) {
                    dodged = true;
                    break;
                }
                var at = c.at || [0, 0];
                var sz = c.size || [0, 0];
                if (sz[0] <= 0 || sz[1] <= 0)
                    continue;
                var cx1 = at[0], cy1 = at[1], cx2 = at[0] + sz[0], cy2 = at[1] + sz[1];
                if (cx1 < dx2 && cx2 > dx1 && cy1 < dy2 && cy2 > dy1) {
                    dodged = true;
                    break;
                }
            }
            nextMap[m.name] = dodged;
        }
        root.dodgeByMonitor = nextMap;
    }

    function isDodgedOnMonitor(screenName) {
        return Boolean(root.dodgeByMonitor && root.dodgeByMonitor[screenName]);
    }

    function shouldShowOnScreen(screenName) {
        if (!Config.dockEnabled)
            return false;
        var mode = Config.dockMonitorMode;
        if (mode === "all")
            return true;
        if (mode === "focused") {
            if (root.focusedScreenName !== "")
                return root.focusedScreenName === screenName;
        }
        if (root.primaryScreenName !== "")
            return root.primaryScreenName === screenName;
        var screens = Quickshell.screens || [];
        return screens.length > 0 && screens[0].name === screenName;
    }

    function isPinned(appId) {
        var target = _normId(appId);
        if (!target || !Config.cfg)
            return false;
        var list = Config.toArray(Config.cfg.dockPinnedApps);
        for (var i = 0; i < list.length; i++) {
            if (_normId(list[i]) === target)
                return true;
        }
        return false;
    }

    function pinApp(appId, insertIndex) {
        if (!appId || !Config.cfg)
            return;
        var clean = String(appId).trim().replace(/\.desktop$/i, "");
        if (!clean || isPinned(clean))
            return;
        var list = Config.toArray(Config.cfg.dockPinnedApps);
        if (typeof insertIndex === "number" && insertIndex >= 0) {
            list.splice(Math.min(insertIndex, list.length), 0, clean);
        } else {
            list.push(clean);
        }
        Config.cfg.dockPinnedApps = list;
        Config.save();
        rebuildModel();
    }

    function unpinApp(appId) {
        if (!appId || !Config.cfg)
            return;
        var target = _normId(appId);
        var list = Config.toArray(Config.cfg.dockPinnedApps);
        var next = list.filter(function(item) {
            return _normId(item) !== target;
        });
        Config.cfg.dockPinnedApps = next;
        Config.save();
        rebuildModel();
    }

    function movePinnedApp(fromIndex, toIndex) {
        if (!Config.cfg)
            return;
        var list = Config.toArray(Config.cfg.dockPinnedApps);
        if (fromIndex < 0 || fromIndex >= list.length || toIndex < 0 || toIndex >= list.length || fromIndex === toIndex)
            return;
        var item = list.splice(fromIndex, 1)[0];
        list.splice(toIndex, 0, item);
        Config.cfg.dockPinnedApps = list;
        Config.save();
        rebuildModel();
    }

    function _normAddr(address) {
        return String(address || "").trim().replace(/^0x/i, "").toLowerCase();
    }

    function _fullAddr(address) {
        var raw = _normAddr(address);
        return raw ? ("0x" + raw) : "";
    }

    function findToplevelByAddress(address) {
        var target = _normAddr(address);
        if (!target)
            return null;
        var list = (Hyprland.toplevels && Hyprland.toplevels.values) ? [...Hyprland.toplevels.values] : [];
        for (var i = 0; i < list.length; i++) {
            var tl = list[i];
            if (tl && tl.address && _normAddr(tl.address) === target)
                return tl;
        }
        var wss = (Hyprland.workspaces && Hyprland.workspaces.values) ? [...Hyprland.workspaces.values] : [];
        for (var w = 0; w < wss.length; w++) {
            var ws = wss[w];
            if (!ws || !ws.toplevels || !ws.toplevels.values)
                continue;
            var wtls = [...ws.toplevels.values];
            for (var j = 0; j < wtls.length; j++) {
                var wtl = wtls[j];
                if (wtl && wtl.address && _normAddr(wtl.address) === target)
                    return wtl;
            }
        }
        return null;
    }

    function focusWindow(address) {
        if (!address || DesktopWidgetService.diyModeActive)
            return;
        var full = _fullAddr(address);
        if (!full)
            return;
        var tl = findToplevelByAddress(full);
        if (tl && tl.wayland)
            tl.wayland.activate();
        Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "address:" + full]);
    }

    function closeWindow(address) {
        if (!address)
            return;
        var full = _fullAddr(address);
        if (!full)
            return;
        var tl = findToplevelByAddress(full);
        if (tl && tl.wayland)
            tl.wayland.close();
        else
            Quickshell.execDetached(["hyprctl", "dispatch", "closewindow", "address:" + full]);
    }

    function closeAllWindows(item) {
        if (!item || !item.windows)
            return;
        for (var i = 0; i < item.windows.length; i++) {
            if (item.windows[i] && item.windows[i].address)
                closeWindow(item.windows[i].address);
        }
    }

    function launchNewWindow(item) {
        if (!item || DesktopWidgetService.diyModeActive)
            return;
        if (_normId(item.appId) === "asura-settings" || _normId(item.key) === "asura-settings") {
            MenuService.openSettingsTab("");
            return;
        }
        if (item.entry && typeof item.entry.execute === "function") {
            item.entry.execute();
            return;
        }
        var found = _findDesktopEntry(item.appId || item.key || "");
        if (found && typeof found.execute === "function") {
            found.execute();
            return;
        }
        if (item.appId) {
            Quickshell.execDetached(["hyprctl", "dispatch", "exec", item.appId]);
        }
    }

    function activateOrLaunch(item) {
        if (!item || DesktopWidgetService.diyModeActive)
            return;
        var wins = item.windows || [];
        if (wins.length === 0) {
            launchNewWindow(item);
            return;
        }
        if (wins.length === 1) {
            focusWindow(wins[0].address);
            return;
        }
        // Multiple windows: cycle round-robin from the currently focused one
        var focusedIdx = -1;
        for (var i = 0; i < wins.length; i++) {
            if (wins[i].focused) {
                focusedIdx = i;
                break;
            }
        }
        var nextIdx = (focusedIdx + 1) % wins.length;
        focusWindow(wins[nextIdx].address);
    }

    Process {
        id: dockDaemonProc
        command: ["python3", root.scriptPath, "daemon"]
        running: Config.dockEnabled

        stdout: SplitParser {
            onRead: (data) => {
                var raw = data ? data.trim() : "";
                if (!raw)
                    return;
                try {
                    var snap = JSON.parse(raw);
                    if (snap) {
                        var mons = snap.monitors || [];
                        root.monitorsInfo = mons;
                        var nextPrimary = "";
                        var nextFocused = "";
                        for (var mi = 0; mi < mons.length; mi++) {
                            if (mons[mi].isPrimary)
                                nextPrimary = mons[mi].name || "";
                            if (mons[mi].focused)
                                nextFocused = mons[mi].name || "";
                        }
                        if (!nextPrimary && mons.length > 0)
                            nextPrimary = mons[0].name || "";
                        if (nextPrimary && root.primaryScreenName !== nextPrimary)
                            root.primaryScreenName = nextPrimary;
                        if (nextFocused && root.focusedScreenName !== nextFocused)
                            root.focusedScreenName = nextFocused;

                        root.runningClients = snap.clients || [];
                        root.activeAddress = snap.activeAddress || "";
                        root.rebuildModel();
                    }
                } catch (e) {
                    console.error("DockService parse error:", e);
                }
            }
        }
    }

    Connections {
        target: Config.cfg
        function onDockPinnedAppsChanged() { root.rebuildModel(); }
        function onDockShowRunningUnpinnedChanged() { root.rebuildModel(); }
        function onDockPositionChanged() { root.recomputeDodge(); }
        function onDockIconSizeChanged() { root.recomputeDodge(); }
        function onDockEdgeMarginChanged() { root.recomputeDodge(); }
        function onBarPositionChanged() { root.recomputeDodge(); }
        function onDockEnabledChanged() {
            if (Config.dockEnabled)
                root.rebuildModel();
        }
    }

    Component.onCompleted: {
        Qt.callLater(function() {
            if (Config.dockEnabled)
                root.rebuildModel();
        });
    }
}
