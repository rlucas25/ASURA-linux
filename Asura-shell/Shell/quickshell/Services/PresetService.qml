pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Services

Item {
    id: root

    // --- Full System Presets (Snapshots / Profiles) ---
    property var presets: []
    property string activePresetId: ""
    property bool loading: false
    property string lastStatusMessage: ""

    // --- Appearance Themes (Themes > My themes) ---
    property var themes: []
    property string activeThemeId: ""
    property bool themesLoading: false

    // Preset signals
    signal presetsLoaded()
    signal presetApplied(string presetId, string name)
    signal presetSaved(string presetId, string name)
    signal presetDeleted(string presetId)
    signal presetExported(string presetId, string destPath)
    signal presetImported(string presetId, string name)
    signal presetError(string message)

    // Theme signals
    signal themesLoaded()
    signal themeApplied(string themeId, string name)
    signal themeSaved(string themeId, string name)
    signal themeDeleted(string themeId)
    signal themeExported(string themeId, string destPath)
    signal themeImported(string themeId, string name)
    signal themesBatchDeleted(int count)
    signal themesBatchExported(int count, string destPath)
    signal themesBatchImported(int count)
    signal themeError(string message)

    readonly property string scriptPath: {
        var p = (typeof Quickshell.shellPath === "function")
            ? Quickshell.shellPath("Services/preset_manager.py").toString()
            : (Quickshell.env("HOME") + "/.config/quickshell/Services/preset_manager.py");
        return p.replace(/^file:\/\//, "").replace(/^file:/, "");
    }

    function reloadAppearanceServices() {
        if (typeof Config !== "undefined" && typeof Config.reload === "function")
            Config.reload();
        if (typeof Colors !== "undefined" && typeof Colors.reload === "function")
            Colors.reload();
        if (typeof BarAppletService !== "undefined" && typeof BarAppletService.reload === "function")
            BarAppletService.reload();
        if (typeof WindowService !== "undefined" && typeof WindowService.refresh === "function")
            WindowService.refresh();
        Qt.callLater(function() {
            if (typeof Colors !== "undefined" && typeof Colors.applyTemplates === "function")
                Colors.applyTemplates();
            if (typeof Config !== "undefined" && typeof Config.applyWallpaper === "function")
                Config.applyWallpaper();
            if (typeof BlurService !== "undefined" && typeof BlurService.applyBlur === "function")
                BlurService.applyBlur(Config.cfg ? Config.cfg.blurEnabled : true, Config.effectiveBlurStrength);
            if (typeof DockService !== "undefined" && typeof DockService.rebuildModel === "function")
                DockService.rebuildModel();
        });
    }

    function reloadPresetServices(appliedModules) {
        var mods = Array.isArray(appliedModules) ? appliedModules : ["appearance", "display", "power", "input", "apps", "notifications", "shortcuts"];
        if (typeof Config !== "undefined" && typeof Config.reload === "function")
            Config.reload();
        if (mods.indexOf("appearance") !== -1) {
            if (typeof Colors !== "undefined" && typeof Colors.reload === "function")
                Colors.reload();
            if (typeof BarAppletService !== "undefined" && typeof BarAppletService.reload === "function")
                BarAppletService.reload();
            if (typeof WindowService !== "undefined" && typeof WindowService.refresh === "function")
                WindowService.refresh();
        }
        if (mods.indexOf("display") !== -1) {
            if (typeof MonitorService !== "undefined" && typeof MonitorService.refresh === "function")
                MonitorService.refresh();
        }
        if (mods.indexOf("input") !== -1) {
            if (typeof KeyboardService !== "undefined" && typeof KeyboardService.loadSettings === "function")
                KeyboardService.loadSettings();
        }
        if (mods.indexOf("apps") !== -1) {
            if (typeof DefaultAppsService !== "undefined" && typeof DefaultAppsService.loadSettings === "function")
                DefaultAppsService.loadSettings();
        }
        if (mods.indexOf("shortcuts") !== -1) {
            if (typeof ShortcutsService !== "undefined" && typeof ShortcutsService.reload === "function")
                ShortcutsService.reload();
        }
        if (mods.indexOf("appearance") !== -1) {
            Qt.callLater(function() {
                if (typeof Colors !== "undefined" && typeof Colors.applyTemplates === "function")
                    Colors.applyTemplates();
                if (typeof Config !== "undefined" && typeof Config.applyWallpaper === "function")
                    Config.applyWallpaper();
                if (typeof BlurService !== "undefined" && typeof BlurService.applyBlur === "function")
                    BlurService.applyBlur(Config.cfg ? Config.cfg.blurEnabled : true, Config.effectiveBlurStrength);
                if (typeof DockService !== "undefined" && typeof DockService.rebuildModel === "function")
                    DockService.rebuildModel();
            });
        }
    }

    // =========================================================================
    // PRESETS PROCESSES (scope = presets)
    // =========================================================================
    Process {
        id: listProc
        command: ["python3", root.scriptPath, "--scope", "presets", "list"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text || text || "";
                if (out && out.trim().length > 0) {
                    try {
                        var parsed = JSON.parse(out.trim());
                        if (Array.isArray(parsed)) {
                            root.presets = parsed;
                            root.presetsLoaded();
                        }
                    } catch (e) {
                        console.log("Failed to parse presets list JSON:", e);
                    }
                }
                root.loading = false;
            }
        }

        onExited: root.loading = false
    }

    Process {
        id: actionProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text || text || "";
                if (out && out.trim().length > 0) {
                    try {
                        var parsed = JSON.parse(out.trim());
                        if (parsed && typeof parsed === "object") {
                            if (parsed.status === "ok") {
                                if (parsed.appliedId) {
                                    root.activePresetId = parsed.appliedId;
                                    root.lastStatusMessage = qsTr("Preset restored successfully");
                                    root.reloadPresetServices(parsed.appliedModules);
                                    root.presetApplied(parsed.appliedId, parsed.name || "");
                                } else if (parsed.deletedIds && Array.isArray(parsed.deletedIds)) {
                                    var delSet = {};
                                    for (var di = 0; di < parsed.deletedIds.length; di++)
                                        delSet[parsed.deletedIds[di]] = true;
                                    if (delSet[root.activeThemeId])
                                        root.activeThemeId = "";
                                    root.themes = (root.themes || []).filter(function(t) { return t && !delSet[t.id]; });
                                    root.themesBatchDeleted(parsed.count || parsed.deletedIds.length);
                                } else if (parsed.exportedIds && Array.isArray(parsed.exportedIds)) {
                                    root.themesBatchExported(parsed.count || parsed.exportedIds.length, parsed.path || "");
                                } else if (parsed.importedItems && Array.isArray(parsed.importedItems)) {
                                    root.themesBatchImported(parsed.count || parsed.importedItems.length);
                                } else if (parsed.deletedId) {
                                    if (root.activePresetId === parsed.deletedId)
                                        root.activePresetId = "";
                                    root.lastStatusMessage = qsTr("Preset deleted");
                                    root.presets = (root.presets || []).filter(function(p) { return p && p.id !== parsed.deletedId; });
                                    root.presetDeleted(parsed.deletedId);
                                } else if (parsed.exportedId) {
                                    root.lastStatusMessage = qsTr("Preset exported to %1").arg(parsed.path || "");
                                    root.presetExported(parsed.exportedId, parsed.path || "");
                                } else if (parsed.imported) {
                                    root.lastStatusMessage = qsTr("Preset '%1' imported").arg(parsed.imported.name || "");
                                    var impList = (root.presets || []).filter(function(p) { return p && p.id !== parsed.imported.id; });
                                    impList.unshift(parsed.imported);
                                    root.presets = impList;
                                    root.presetImported(parsed.imported.id, parsed.imported.name || "");
                                } else if (parsed.preset) {
                                    root.lastStatusMessage = qsTr("Preset saved successfully");
                                    var current = (root.presets || []).filter(function(p) { return p && p.id !== parsed.preset.id; });
                                    current.unshift(parsed.preset);
                                    root.presets = current;
                                    root.presetSaved(parsed.preset.id, parsed.preset.name || "");
                                }
                            } else if (parsed.message) {
                                root.lastStatusMessage = parsed.message;
                                root.presetError(parsed.message);
                            }
                        }
                    } catch (e) {
                        console.log("Preset action stdout parse error:", e);
                    }
                }
                root.loading = false;
                root.loadPresets();
            }
        }

        onExited: {
            root.loading = false;
            root.loadPresets();
        }
    }

    // =========================================================================
    // THEMES PROCESSES (scope = themes, Appearance ONLY)
    // =========================================================================
    Process {
        id: themesListProc
        command: ["python3", root.scriptPath, "--scope", "themes", "list"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text || text || "";
                if (out && out.trim().length > 0) {
                    try {
                        var parsed = JSON.parse(out.trim());
                        if (Array.isArray(parsed)) {
                            root.themes = parsed;
                            root.themesLoaded();
                        }
                    } catch (e) {
                        console.log("Failed to parse themes list JSON:", e);
                    }
                }
                root.themesLoading = false;
            }
        }

        onExited: root.themesLoading = false
    }

    Process {
        id: themeActionProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text || text || "";
                if (out && out.trim().length > 0) {
                    try {
                        var parsed = JSON.parse(out.trim());
                        if (parsed && typeof parsed === "object") {
                            if (parsed.status === "ok") {
                                if (parsed.appliedId) {
                                    root.activeThemeId = parsed.appliedId;
                                    root.reloadAppearanceServices();
                                    root.themeApplied(parsed.appliedId, parsed.name || "");
                                } else if (parsed.deletedIds && Array.isArray(parsed.deletedIds)) {
                                    var delSet = {};
                                    for (var di = 0; di < parsed.deletedIds.length; di++)
                                        delSet[parsed.deletedIds[di]] = true;
                                    if (delSet[root.activeThemeId])
                                        root.activeThemeId = "";
                                    root.themes = (root.themes || []).filter(function(t) { return t && !delSet[t.id]; });
                                    root.themesBatchDeleted(parsed.count || parsed.deletedIds.length);
                                } else if (parsed.exportedIds && Array.isArray(parsed.exportedIds)) {
                                    root.themesBatchExported(parsed.count || parsed.exportedIds.length, parsed.path || "");
                                } else if (parsed.importedItems && Array.isArray(parsed.importedItems)) {
                                    root.themesBatchImported(parsed.count || parsed.importedItems.length);
                                } else if (parsed.deletedId) {
                                    if (root.activeThemeId === parsed.deletedId)
                                        root.activeThemeId = "";
                                    root.themes = (root.themes || []).filter(function(t) { return t && t.id !== parsed.deletedId; });
                                    root.themeDeleted(parsed.deletedId);
                                } else if (parsed.exportedId) {
                                    root.themeExported(parsed.exportedId, parsed.path || "");
                                } else if (parsed.imported) {
                                    var impThemes = (root.themes || []).filter(function(t) { return t && t.id !== parsed.imported.id; });
                                    impThemes.unshift(parsed.imported);
                                    root.themes = impThemes;
                                    root.themeImported(parsed.imported.id, parsed.imported.name || "");
                                } else if (parsed.item || parsed.preset) {
                                    var saved = parsed.item || parsed.preset;
                                    var cur = (root.themes || []).filter(function(t) { return t && t.id !== saved.id; });
                                    cur.unshift(saved);
                                    root.themes = cur;
                                    root.themeSaved(saved.id, saved.name || "");
                                }
                            } else if (parsed.message) {
                                root.themeError(parsed.message);
                            }
                        }
                    } catch (e) {
                        console.log("Theme action stdout parse error:", e);
                    }
                }
                root.themesLoading = false;
                root.loadThemes();
            }
        }

        onExited: {
            root.themesLoading = false;
            root.loadThemes();
        }
    }

    // =========================================================================
    // PUBLIC API: PRESETS (Full Snapshots)
    // =========================================================================
    function loadPresets() {
        if (listProc.running) return;
        root.loading = true;
        listProc.command = ["python3", root.scriptPath, "--scope", "presets", "list"];
        listProc.running = true;
    }

    function saveCurrentPreset(name, modules) {
        root.loading = true;
        if (typeof Config !== "undefined" && typeof Config.save === "function")
            Config.save();
        var payload = {
            "name": name ? name.trim() : "",
            "modules": (modules && Array.isArray(modules) && modules.length > 0)
                ? modules
                : ["appearance", "display", "power", "input", "apps", "notifications", "shortcuts"]
        };
        actionProc.command = ["python3", root.scriptPath, "--scope", "presets", "save", JSON.stringify(payload)];
        actionProc.running = false;
        actionProc.running = true;
    }

    function overwritePreset(presetId, modules) {
        if (!presetId) return;
        root.loading = true;
        if (typeof Config !== "undefined" && typeof Config.save === "function")
            Config.save();
        var payload = { "id": presetId };
        if (modules && Array.isArray(modules) && modules.length > 0)
            payload["modules"] = modules;
        actionProc.command = ["python3", root.scriptPath, "--scope", "presets", "overwrite", JSON.stringify(payload)];
        actionProc.running = false;
        actionProc.running = true;
    }

    function applyPreset(presetId, modules) {
        if (!presetId) return;
        root.loading = true;
        var cmd = ["python3", root.scriptPath, "--scope", "presets", "apply", presetId];
        if (modules && Array.isArray(modules) && modules.length > 0)
            cmd.push(JSON.stringify(modules));
        actionProc.command = cmd;
        actionProc.running = false;
        actionProc.running = true;
    }

    function deletePreset(presetId) {
        if (!presetId) return;
        root.loading = true;
        actionProc.command = ["python3", root.scriptPath, "--scope", "presets", "delete", presetId];
        actionProc.running = false;
        actionProc.running = true;
    }

    function exportPreset(presetId, destPath) {
        if (!presetId || !destPath) return;
        root.loading = true;
        actionProc.command = ["python3", root.scriptPath, "--scope", "presets", "export", presetId, destPath];
        actionProc.running = false;
        actionProc.running = true;
    }

    function importPreset(srcPath) {
        if (!srcPath) return;
        root.loading = true;
        actionProc.command = ["python3", root.scriptPath, "--scope", "presets", "import", srcPath];
        actionProc.running = false;
        actionProc.running = true;
    }

    // =========================================================================
    // PUBLIC API: THEMES (Appearance ONLY)
    // =========================================================================
    function loadThemes() {
        if (themesListProc.running) return;
        root.themesLoading = true;
        themesListProc.command = ["python3", root.scriptPath, "--scope", "themes", "list"];
        themesListProc.running = true;
    }

    function saveCurrentTheme(name, modules) {
        root.themesLoading = true;
        if (typeof Config !== "undefined" && typeof Config.save === "function")
            Config.save();
        var payload = {
            "name": name ? name.trim() : "",
            "modules": (modules && Array.isArray(modules) && modules.length > 0)
                ? modules
                : ["wallpaper", "colors", "bar", "dock", "windows", "launcher", "apptheming"]
        };
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "save", JSON.stringify(payload)];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    function overwriteTheme(themeId, modules) {
        if (!themeId) return;
        root.themesLoading = true;
        if (typeof Config !== "undefined" && typeof Config.save === "function")
            Config.save();
        var payload = { "id": themeId };
        if (modules && Array.isArray(modules) && modules.length > 0)
            payload["modules"] = modules;
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "overwrite", JSON.stringify(payload)];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    function applyTheme(themeId) {
        if (!themeId) return;
        root.themesLoading = true;
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "apply", themeId];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    function deleteTheme(themeId) {
        if (!themeId) return;
        root.themesLoading = true;
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "delete", themeId];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    function exportTheme(themeId, destPath) {
        if (!themeId || !destPath) return;
        root.themesLoading = true;
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "export", themeId, destPath];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    function importTheme(srcPath) {
        if (!srcPath) return;
        root.themesLoading = true;
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "import", srcPath];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    function deleteThemesBatch(themeIds) {
        if (!themeIds || !Array.isArray(themeIds) || themeIds.length === 0) return;
        root.themesLoading = true;
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "delete_batch", JSON.stringify(themeIds)];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    function exportThemesBatch(themeIds, destPath) {
        if (!themeIds || !Array.isArray(themeIds) || themeIds.length === 0 || !destPath) return;
        root.themesLoading = true;
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "export_batch", JSON.stringify(themeIds), destPath];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    function importThemesBatch(srcPaths) {
        if (!srcPaths || !Array.isArray(srcPaths) || srcPaths.length === 0) return;
        root.themesLoading = true;
        themeActionProc.command = ["python3", root.scriptPath, "--scope", "themes", "import_batch", JSON.stringify(srcPaths)];
        themeActionProc.running = false;
        themeActionProc.running = true;
    }

    Component.onCompleted: {
        loadPresets();
        loadThemes();
    }
}
