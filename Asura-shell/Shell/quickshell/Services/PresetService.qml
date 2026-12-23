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

    // --- Seamless GPU Liquid Transition between Themes / Presets ---
    property bool transitionActive: false
    // "idle" | "capturing" | "holding" | "wiping"
    property string transitionPhase: "idle"
    property int transitionToken: 0
    property var transitionSnapshots: ({})
    property var transitionOrigins: ({})
    property var _pendingApplyJob: null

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
    // SEAMLESS THEME/PRESET TRANSITION ORCHESTRATOR (grim snapshot + GPU wipe)
    // =========================================================================
    function _launchPendingApplyJob() {
        var job = root._pendingApplyJob;
        root._pendingApplyJob = null;
        if (!job) return;
        if (job.kind === "preview") {
            wipeSettleTimer.interval = 120;
            wipeSettleTimer.restart();
            return;
        }
        if (job.kind === "theme") {
            themeActionProc.command = job.command;
            themeActionProc.running = false;
            themeActionProc.running = true;
        } else if (job.kind === "preset") {
            actionProc.command = job.command;
            actionProc.running = false;
            actionProc.running = true;
        }
    }

    function _beginSnapshotTransition(job) {
        if (captureSnapProc.running) {
            root._pendingApplyJob = job;
            return;
        }
        root._pendingApplyJob = job;
        root.transitionToken = root.transitionToken + 1;
        root.transitionPhase = "capturing";
        transitionFailsafeTimer.restart();

        var tok = String(root.transitionToken);
        var pySnap = [
            "import json, os, re, shutil, subprocess, sys",
            "tok = sys.argv[1]",
            "out = {'snapshots': {}, 'origins': {}}",
            "grim = shutil.which('grim')",
            "if not grim:",
            "    print(json.dumps(out)); sys.exit(0)",
            "cx = cy = None",
            "try:",
            "    r = subprocess.run(['hyprctl', 'cursorpos'], capture_output=True, text=True, timeout=0.6)",
            "    if r.returncode == 0:",
            "        parts = r.stdout.strip().split(',')",
            "        if len(parts) >= 2: cx, cy = float(parts[0]), float(parts[1])",
            "except Exception: pass",
            "mons = []",
            "try:",
            "    r = subprocess.run(['hyprctl', 'monitors', '-j'], capture_output=True, text=True, timeout=0.8)",
            "    if r.returncode == 0: mons = json.loads(r.stdout)",
            "except Exception: pass",
            "procs = []",
            "for m in mons:",
            "    name = str(m.get('name') or '')",
            "    if not name: continue",
            "    safe = re.sub(r'[^A-Za-z0-9_.-]', '_', name)",
            "    path = f'/tmp/asura-theme-snap-{safe}-{tok}.png'",
            "    mx = float(m.get('x', 0)); my = float(m.get('y', 0))",
            "    sc = float(m.get('scale', 1.0)) or 1.0",
            "    mw = float(m.get('width', 1920)) / sc; mh = float(m.get('height', 1080)) / sc",
            "    if int(m.get('transform', 0)) in (1, 3, 5, 7): mw, mh = mh, mw",
            "    ox, oy = 0.5, 0.5",
            "    if cx is not None and cy is not None and mx <= cx <= mx + mw and my <= cy <= my + mh:",
            "        ox = max(0.02, min(0.98, (cx - mx) / max(1.0, mw)))",
            "        oy = max(0.02, min(0.98, (cy - my) / max(1.0, mh)))",
            "    out['origins'][name] = {'x': round(ox, 4), 'y': round(oy, 4)}",
            "    p = subprocess.Popen([grim, '-o', name, path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)",
            "    procs.append((name, path, p))",
            "for name, path, p in procs:",
            "    try:",
            "        if p.wait(timeout=1.5) == 0 and os.path.isfile(path):",
            "            out['snapshots'][name] = path",
            "    except Exception:",
            "        try: p.kill()",
            "        except Exception: pass",
            "print(json.dumps(out))"
        ].join("\n");

        captureSnapProc.command = ["python3", "-c", pySnap, tok];
        captureSnapProc.running = true;
    }

    function _triggerLiquidWipe() {
        if (!root.transitionActive) return;
        wipeSettleTimer.interval = 220;
        wipeSettleTimer.restart();
    }

    function finishThemeTransition() {
        applyAfterHoldTimer.stop();
        wipeSettleTimer.stop();
        transitionFailsafeTimer.stop();
        root.transitionActive = false;
        root.transitionPhase = "idle";
        root.transitionSnapshots = ({});
        cleanupSnapProc.command = ["sh", "-c", "rm -f /tmp/asura-theme-snap-*.png"];
        cleanupSnapProc.running = true;
    }

    function previewThemeTransition() {
        if (root.transitionActive || captureSnapProc.running) return;
        root._beginSnapshotTransition({ "kind": "preview" });
    }

    Process {
        id: captureSnapProc
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                var raw = (this.text || text || "").trim();
                var hasSnaps = false;
                if (raw.length > 0) {
                    try {
                        var parsed = JSON.parse(raw);
                        if (parsed && parsed.snapshots && Object.keys(parsed.snapshots).length > 0) {
                            root.transitionSnapshots = parsed.snapshots;
                            root.transitionOrigins = parsed.origins || ({});
                            hasSnaps = true;
                        }
                    } catch (e) {
                        console.log("[PresetService] Snapshot parse error:", e);
                    }
                }
                if (hasSnaps) {
                    root.transitionActive = true;
                    root.transitionPhase = "holding";
                    applyAfterHoldTimer.restart();
                } else {
                    transitionFailsafeTimer.stop();
                    root.transitionPhase = "idle";
                    root._launchPendingApplyJob();
                }
            }
        }
    }

    Process {
        id: cleanupSnapProc
        running: false
    }

    // Wait ~2 frames after showing the frozen old desktop before mutating configs underneath
    Timer {
        id: applyAfterHoldTimer
        interval: 40
        repeat: false
        onTriggered: root._launchPendingApplyJob()
    }

    // Allow Config, Colors, Bar, Dock, Widgets & Wallpaper to settle before liquid wipe
    Timer {
        id: wipeSettleTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (root.transitionActive) {
                root.transitionPhase = "wiping";
            }
        }
    }

    // Safety net: overlay can NEVER stay frozen on screen even if a command fails
    Timer {
        id: transitionFailsafeTimer
        interval: 2800
        repeat: false
        onTriggered: {
            if (root.transitionActive && root.transitionPhase !== "wiping") {
                root.transitionPhase = "wiping";
            } else if (root.transitionPhase === "capturing") {
                root.transitionPhase = "idle";
                root._launchPendingApplyJob();
            }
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
                                    root._triggerLiquidWipe();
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
            if (root.transitionActive && root.transitionPhase === "holding" && !wipeSettleTimer.running) {
                root._triggerLiquidWipe();
            }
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
                                    root._triggerLiquidWipe();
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
            if (root.transitionActive && root.transitionPhase === "holding" && !wipeSettleTimer.running) {
                root._triggerLiquidWipe();
            }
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
        root._beginSnapshotTransition({ "kind": "preset", "command": cmd });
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
        var cmd = ["python3", root.scriptPath, "--scope", "themes", "apply", themeId];
        root._beginSnapshotTransition({ "kind": "theme", "command": cmd });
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
