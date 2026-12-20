pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string gtkTheme: "adw-gtk3-dark"
    property string iconTheme: "Conflux"
    property string cursorTheme: "Bibata-Modern-Ice"
    property int cursorSize: 24
    property string fontName: "Roboto Flex 11"
    property string fontFamily: "Roboto Flex"
    property int fontSize: 11
    property real textScalingFactor: 1.0
    property string fontHinting: "slight"
    property string fontAntialiasing: "grayscale"
    property string fontRgbaOrder: "rgb"
    property string toolbarStyle: "icons"
    property string toolbarIconSize: "large"
    property bool buttonImages: false
    property bool menuImages: false

    property var availableGtkThemes: []
    property var availableIconThemes: []
    property var availableCursorThemes: []
    property var availableFonts: []

    property var resolvedIconMap: ({})
    property int iconThemeRevision: 0
    property var _trackedIconNames: []
    property string _lastResolvedTheme: ""

    property bool loading: false
    property bool catalogLoaded: false
    property var _pendingPatch: ({})

    signal settingsApplied(string summary)
    signal errorOccurred(string message)

    readonly property string scriptPath: {
        var p = (typeof Quickshell.shellPath === "function")
            ? Quickshell.shellPath("Services/gtk_theme_manager.py").toString()
            : (Quickshell.env("HOME") + "/.config/quickshell/Services/gtk_theme_manager.py");
        return p.replace(/^file:\/\//, "").replace(/^file:/, "");
    }

    function _syncFromObj(s) {
        if (!s || typeof s !== "object")
            return;
        var prevIconTheme = root.iconTheme;
        if (s.gtkTheme !== undefined) root.gtkTheme = String(s.gtkTheme);
        if (s.iconTheme !== undefined) root.iconTheme = String(s.iconTheme);
        if (s.cursorTheme !== undefined) root.cursorTheme = String(s.cursorTheme);
        if (s.cursorSize !== undefined) root.cursorSize = parseInt(s.cursorSize, 10) || 24;
        if (s.fontName !== undefined) root.fontName = String(s.fontName);
        if (s.fontFamily !== undefined) root.fontFamily = String(s.fontFamily);
        if (s.fontSize !== undefined) root.fontSize = parseInt(s.fontSize, 10) || 11;
        if (s.textScalingFactor !== undefined) root.textScalingFactor = Number(s.textScalingFactor) || 1.0;
        if (s.fontHinting !== undefined) root.fontHinting = String(s.fontHinting);
        if (s.fontAntialiasing !== undefined) root.fontAntialiasing = String(s.fontAntialiasing);
        if (s.fontRgbaOrder !== undefined) root.fontRgbaOrder = String(s.fontRgbaOrder);
        if (s.toolbarStyle !== undefined) root.toolbarStyle = String(s.toolbarStyle);
        if (s.toolbarIconSize !== undefined) root.toolbarIconSize = String(s.toolbarIconSize);
        if (s.buttonImages !== undefined) root.buttonImages = Boolean(s.buttonImages);
        if (s.menuImages !== undefined) root.menuImages = Boolean(s.menuImages);
        if (root.iconTheme && root.iconTheme !== prevIconTheme && root._trackedIconNames.length > 0) {
            root._runIconResolve(true);
        }
    }

    function resolveIcons(iconNamesList) {
        if (!iconNamesList || iconNamesList.length === 0)
            return;
        var existing = {};
        for (var i = 0; i < root._trackedIconNames.length; i++)
            existing[root._trackedIconNames[i]] = true;

        var added = false;
        var next = root._trackedIconNames.slice();
        for (var j = 0; j < iconNamesList.length; j++) {
            var n = String(iconNamesList[j] || "").trim();
            if (n && !existing[n] && !n.startsWith("/") && !n.startsWith("file:") && !n.startsWith("image:")) {
                existing[n] = true;
                next.push(n);
                added = true;
            }
        }
        if (added) {
            root._trackedIconNames = next;
            root._runIconResolve(true);
        } else if (root._lastResolvedTheme !== root.iconTheme && next.length > 0) {
            root._runIconResolve(false);
        }
    }

    function _runIconResolve(force) {
        if (!root.iconTheme || root._trackedIconNames.length === 0)
            return;
        if (!force && root._lastResolvedTheme === root.iconTheme)
            return;
        resolveDebounceTimer.restart();
    }

    function refresh() {
        if (statusProc.running)
            return;
        statusProc.running = true;
    }

    function loadCatalog(force) {
        if (catalogLoaded && !force)
            return;
        if (listProc.running)
            return;
        root.loading = true;
        listProc.running = true;
    }

    function applySettings(patchObj, debounced) {
        if (!patchObj || typeof patchObj !== "object")
            return;
        // Optimistic UI update
        _syncFromObj(patchObj);

        var merged = Object.assign({}, root._pendingPatch, patchObj);
        root._pendingPatch = merged;

        if (debounced) {
            applyDebounceTimer.restart();
        } else {
            applyDebounceTimer.stop();
            _flushPendingPatch();
        }
    }

    function _flushPendingPatch() {
        var patch = root._pendingPatch;
        if (!patch || Object.keys(patch).length === 0)
            return;
        root._pendingPatch = ({});
        applyProc.command = ["python3", root.scriptPath, "apply", JSON.stringify(patch)];
        applyProc.running = false;
        applyProc.running = true;
    }

    Timer {
        id: applyDebounceTimer
        interval: 140
        repeat: false
        onTriggered: root._flushPendingPatch()
    }

    Timer {
        id: resolveDebounceTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (!root.iconTheme || root._trackedIconNames.length === 0)
                return;
            resolveIconsProc.command = [
                "python3",
                root.scriptPath,
                "resolve_icons",
                root.iconTheme,
                JSON.stringify(root._trackedIconNames)
            ];
            resolveIconsProc.running = false;
            resolveIconsProc.running = true;
        }
    }

    Process {
        id: resolveIconsProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                var raw = (this.text || text || "").trim();
                if (!raw)
                    return;
                try {
                    var res = JSON.parse(raw);
                    if (res && res.status === "ok" && res.icons) {
                        root._lastResolvedTheme = res.theme || root.iconTheme;
                        root.resolvedIconMap = res.icons;
                        root.iconThemeRevision = root.iconThemeRevision + 1;
                    }
                } catch (e) {
                    console.error("GtkThemeService resolve_icons parse error:", e);
                }
            }
        }
    }

    Process {
        id: statusProc
        command: ["python3", root.scriptPath, "status"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                var raw = (this.text || text || "").trim();
                if (!raw)
                    return;
                try {
                    var res = JSON.parse(raw);
                    if (res && res.status === "ok" && res.settings) {
                        root._syncFromObj(res.settings);
                    }
                } catch (e) {
                    console.error("GtkThemeService status parse error:", e);
                }
            }
        }
    }

    Process {
        id: listProc
        command: ["python3", root.scriptPath, "list"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                var raw = (this.text || text || "").trim();
                if (!raw)
                    return;
                try {
                    var res = JSON.parse(raw);
                    if (res && res.status === "ok" && res.catalog) {
                        root.availableGtkThemes = res.catalog.gtkThemes || [];
                        root.availableIconThemes = res.catalog.iconThemes || [];
                        root.availableCursorThemes = res.catalog.cursorThemes || [];
                        root.availableFonts = res.catalog.fonts || [];
                        root.catalogLoaded = true;
                    }
                } catch (e) {
                    console.error("GtkThemeService list parse error:", e);
                }
            }
        }
    }

    Process {
        id: applyProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                var raw = (this.text || text || "").trim();
                if (!raw)
                    return;
                try {
                    var res = JSON.parse(raw);
                    if (res && res.status === "ok" && res.settings) {
                        root._syncFromObj(res.settings);
                        root.settingsApplied("updated");
                    } else if (res && res.message) {
                        root.errorOccurred(res.message);
                    }
                } catch (e) {
                    console.error("GtkThemeService apply parse error:", e);
                }
            }
        }
    }

    Component.onCompleted: {
        refresh();
    }
}

