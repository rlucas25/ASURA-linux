pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Asura
import "../Modules/DesktopWidgets/EditModeMath.js" as EditMath
import "../Modules/DesktopWidgets/Widgets/ClockWidgetConfig.js" as ClockConfig
import "../Modules/DesktopWidgets/Widgets/MediaWidgetConfig.js" as MediaConfig
import "../Modules/DesktopWidgets/Widgets/SpectrumWidgetConfig.js" as SpectrumConfig
import "../Modules/DesktopWidgets/Widgets/SystemMonitorWidgetConfig.js" as SysMonConfig
import "../Modules/DesktopWidgets/Widgets/BatteryWidgetConfig.js" as BatteryConfig
import "../Modules/DesktopWidgets/Widgets/TasksWidgetConfig.js" as TasksConfig

Singleton {
    id: root

    // Extensible widget catalog — add future desktop widgets here without duplicating editor logic
    readonly property var widgetRegistry: [
        {
            "type": "clock",
            "name": qsTr("Clock"),
            "description": qsTr("Customizable timepiece with styles, orientation & date"),
            "icon": "schedule",
            "defaultMode": "minimal",
            "minScale": 0.2,
            "maxScale": 5.0,
            "defaultScale": 1.0,
            "component": "Widgets/ClockDesktopWidget.qml",
            "styles": ClockConfig.STYLES,
            "orientations": ClockConfig.ORIENTATIONS,
            "defaultOptions": {
                "style": "simple",
                "orientation": "horizontal",
                "showDate": false
            },
            "modes": [
                {
                    "id": "minimal",
                    "label": qsTr("Minimal"),
                    "desc": qsTr("Clean hours & minutes"),
                    "baseW": 276,
                    "baseH": 108
                },
                {
                    "id": "stacked",
                    "label": qsTr("Stacked"),
                    "desc": qsTr("Editorial hours over minutes"),
                    "baseW": 182,
                    "baseH": 224
                },
                {
                    "id": "clock_date",
                    "label": qsTr("Clock + Date"),
                    "desc": qsTr("Time with weekday & date"),
                    "baseW": 356,
                    "baseH": 146
                }
            ]
        },
        {
            "type": "media",
            "name": qsTr("Media Player"),
            "description": qsTr("Now playing art, controls & progress in 4 styles"),
            "icon": "music_note",
            "defaultMode": "default",
            "minScale": 0.35,
            "maxScale": 3.5,
            "defaultScale": 1.0,
            "component": "Widgets/MediaDesktopWidget.qml",
            "styles": MediaConfig.STYLES,
            "orientations": MediaConfig.ORIENTATIONS,
            "defaultOptions": MediaConfig.DEFAULT_OPTIONS,
            "modes": [
                {
                    "id": "default",
                    "label": qsTr("Default"),
                    "desc": qsTr("Interactive media player"),
                    "baseW": 356,
                    "baseH": 130
                }
            ]
        },
        {
            "type": "spectrum",
            "name": qsTr("Audio Spectrum"),
            "description": qsTr("Live reactive Cava audio visualizer in 6 styles"),
            "icon": "graphic_eq",
            "defaultMode": "default",
            "minScale": 0.3,
            "maxScale": 5.0,
            "defaultScale": 1.0,
            "component": "Widgets/SpectrumDesktopWidget.qml",
            "styles": SpectrumConfig.STYLES,
            "orientations": SpectrumConfig.ORIENTATIONS,
            "defaultOptions": SpectrumConfig.DEFAULT_OPTIONS,
            "modes": [
                {
                    "id": "default",
                    "label": qsTr("Default"),
                    "desc": qsTr("Reactive audio spectrum"),
                    "baseW": 380,
                    "baseH": 102
                }
            ]
        },
        {
            "type": "sysmon",
            "name": qsTr("System Monitor"),
            "description": qsTr("Live CPU, RAM, GPU & temperature telemetry"),
            "icon": "monitoring",
            "defaultMode": "default",
            "minScale": 0.35,
            "maxScale": 3.5,
            "defaultScale": 1.0,
            "component": "Widgets/SystemMonitorDesktopWidget.qml",
            "styles": SysMonConfig.STYLES,
            "orientations": SysMonConfig.ORIENTATIONS,
            "defaultOptions": SysMonConfig.DEFAULT_OPTIONS,
            "modes": [
                {
                    "id": "default",
                    "label": qsTr("Default"),
                    "desc": qsTr("System telemetry"),
                    "baseW": 396,
                    "baseH": 114
                }
            ]
        },
        {
            "type": "battery",
            "name": qsTr("Battery & Power"),
            "description": qsTr("Host charge, liquid wave, power profile & Bluetooth"),
            "icon": "battery_charging_full",
            "defaultMode": "default",
            "minScale": 0.35,
            "maxScale": 3.5,
            "defaultScale": 1.0,
            "component": "Widgets/BatteryDesktopWidget.qml",
            "styles": BatteryConfig.STYLES,
            "orientations": BatteryConfig.ORIENTATIONS,
            "defaultOptions": BatteryConfig.DEFAULT_OPTIONS,
            "modes": [
                {
                    "id": "default",
                    "label": qsTr("Default"),
                    "desc": qsTr("Battery & power monitor"),
                    "baseW": 308,
                    "baseH": 166
                }
            ]
        },
        {
            "type": "tasks",
            "name": qsTr("Tasks / To-Do"),
            "description": qsTr("Interactive desktop checklist synced with TaskService"),
            "icon": "checklist",
            "defaultMode": "default",
            "minScale": 0.35,
            "maxScale": 3.5,
            "defaultScale": 1.0,
            "component": "Widgets/TasksDesktopWidget.qml",
            "styles": TasksConfig.STYLES,
            "defaultOptions": TasksConfig.DEFAULT_OPTIONS,
            "modes": [
                {
                    "id": "default",
                    "label": qsTr("Default"),
                    "desc": qsTr("Interactive task list"),
                    "baseW": 286,
                    "baseH": 216
                }
            ]
        }
    ]

    // Active widgets store (stable ID array avoids Repeater teardown during drags)
    property var widgets: []
    property var widgetIds: []
    property int dataRevision: 0

    // Native Edit Mode (DIY) state driven by ONE shared animated scalar across surfaces
    property bool diyModeActive: false
    property string diyMonitorName: ""
    property real editProgress: diyModeActive ? 1.0 : 0.0
    Behavior on editProgress {
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    property string selectedWidgetId: ""
    property bool distortModeActive: false
    property bool isManipulatingWidget: false
    property bool snapEnabled: Config.desktopWidgetsSnap

    onSelectedWidgetIdChanged: {
        distortModeActive = false;
    }
    onDiyModeActiveChanged: {
        if (!diyModeActive)
            distortModeActive = false;
    }

    // Unified DIY focus & selection across Desktop Widgets, Real Bar, and Real Dock
    property string diyFocusTarget: "desktop" // "desktop" | "bar" | "dock"
    property string selectedBarAppletId: ""
    property string selectedBarZone: "" // "left" | "center" | "right"
    property string selectedDockAppId: ""
    property bool selectedDockAppPinned: false
    property real selectedDockItemScreenX: 0
    property real selectedDockItemScreenY: 0
    property rect selectedDockCapsuleScreenRect: Qt.rect(0, 0, 0, 0)
    property bool appletConfigPopoverOpen: false

    // Active drag feedback for moving Bar/Dock between valid edges or dragging applets
    property string edgeDragTarget: "" // "" | "bar" | "dock"
    property string hoveredDropEdge: "" // "" | "top" | "bottom" | "left" | "right"
    property string hoveredBarZone: "" // "" | "left" | "center" | "right"
    property bool chromeSearchFocused: false

    // Live cross-surface tray-drag pointer bridge (canvas coordinates + real-geometry resolved slots)
    property bool externalBarDragActive: false
    property bool externalDockDragActive: false
    property real externalDragCanvasX: -1
    property real externalDragCanvasY: -1
    property string resolvedBarDropZone: ""
    property int resolvedBarDropIndex: -1
    property int resolvedDockDropIndex: -1

    // Shared active snap guide lines (drawn on DesktopWidgetsLayer during widget or tray drags)
    property var activeVGuides: []
    property var activeHGuides: []

    // Undo / Redo history (up to 50 immutable snapshots per Edit Mode session)
    property var _undoStack: []
    property var _redoStack: []
    readonly property bool canUndo: _undoStack.length > 0
    readonly property bool canRedo: _redoStack.length > 0

    // Wallpaper right-click context menu state (outside DIY Mode)
    property bool contextMenuOpen: false
    property string contextMenuScreen: ""
    property real contextMenuX: 0
    property real contextMenuY: 0
    property int contextMenuRevision: 0

    // Per-widget right-click context menu state (inside DIY Mode)
    property bool widgetMenuOpen: false
    property string widgetMenuId: ""
    property string widgetMenuScreen: ""
    property real widgetMenuX: 0
    property real widgetMenuY: 0

    // Temporary empty-workspace parking & lock state (prevents switching workspaces during DIY Mode)
    property int _savedWorkspaceId: 0
    property int _tempWorkspaceId: 0
    property int _lockedWorkspaceId: 0
    property string _parkedMonitorName: ""
    property bool _workspaceLockArmed: false
    property double _lastBounceMs: 0

    Process {
        id: submapEnterProc
        command: [
            "hyprctl", "eval",
            "hl.define_submap(\"asura_diy\", function() hl.bind(\"SUPER + ALT + F12\", function() hl.dispatch(hl.dsp.submap(\"reset\")) end) end); hl.dispatch(hl.dsp.submap(\"asura_diy\"))"
        ]
        running: false
    }

    function _enterDiySubmap() {
        submapEnterProc.running = false;
        submapEnterProc.running = true;
    }

    function _exitDiySubmap() {
        submapEnterProc.running = false;
        Hyprland.dispatch('hl.dsp.submap("reset")');
    }

    function _dispatchFocusMonitor(monName) {
        if (!monName)
            return;
        var safeMon = String(monName).replace(/\\/g, "\\\\").replace(/"/g, "\\\"");
        Hyprland.dispatch('hl.dsp.focus({monitor = "' + safeMon + '"})');
    }

    function _dispatchFocusWorkspace(wsId) {
        if (!(wsId > 0))
            return;
        Hyprland.dispatch('hl.dsp.focus({workspace = ' + Math.round(wsId) + '})');
    }

    function _dispatchToggleSpecial(specName) {
        var clean = String(specName || "").trim();
        if (clean.indexOf("special:") === 0)
            clean = clean.substring(8);
        if (!clean)
            clean = "special";
        var safeSpec = clean.replace(/\\/g, "\\\\").replace(/'/g, "\\'");
        Hyprland.dispatch("hl.dsp.workspace.toggle_special('" + safeSpec + "')");
    }

    Timer {
        id: workspaceLockArmTimer
        interval: 260
        repeat: false
        onTriggered: {
            if (root.diyModeActive && root._lockedWorkspaceId > 0)
                root._workspaceLockArmed = true;
        }
    }

    signal cancelActiveGestureRequested()

    Timer {
        id: saveDebounceTimer
        interval: 180
        repeat: false
        onTriggered: root._commitToConfig()
    }

    // -------------------------------------------------------------------------
    // Real Bar & Dock Insets (single source of truth for both surfaces)
    // -------------------------------------------------------------------------
    function realBarExtent() {
        var thick = Config.effectiveBarThickness;
        var mode = (Config.cfg && Config.cfg.barMode !== undefined) ? Config.cfg.barMode : 1;
        var floatGap = (mode === 0 || mode === 2) ? 6 : 0;
        return thick + floatGap;
    }

    function realDockExtent(screenName) {
        if (!DockService.shouldShowOnScreen(screenName))
            return 0;
        var iconSz = (Config.cfg && Config.cfg.dockIconSize) ? Config.cfg.dockIconSize : 44;
        var dockThick = (iconSz + 12) + 16;
        var barOff = (Config.dockPosition === Config.barPosition) ? Config.effectiveBarThickness : 0;
        return dockThick + barOff;
    }

    function insetsFor(screenName) {
        var insets = { "top": 0, "bottom": 0, "left": 0, "right": 0 };
        var barPos = Config.barPosition;
        var barExt = realBarExtent();
        if (barPos in insets)
            insets[barPos] += barExt;

        var dockExt = realDockExtent(screenName);
        if (dockExt > 0) {
            var dockPos = Config.dockPosition;
            if (dockPos in insets) {
                // If Dock shares the same edge as Bar, dockExt already includes barOffset
                insets[dockPos] = (dockPos === barPos) ? Math.max(insets[dockPos], dockExt) : (insets[dockPos] + dockExt);
            }
        }
        return insets;
    }

    function viewportFor(screenName, screenWidth, screenHeight) {
        // Real Bar and real Dock now shrink INSIDE the desktop card alongside widgets,
        // so outer screen insets are 0 and the card uses the full centered workspace area.
        return EditMath.viewportGeometry({
            "screenWidth": screenWidth,
            "screenHeight": screenHeight,
            "insetTop": 0,
            "insetBottom": 0,
            "insetLeft": 0,
            "insetRight": 0,
            "toolbarHeight": 46,
            "inspectorHeight": 50,
            "inspectorGap": 8,
            "trayHeight": 140,
            "margin": 22,
            "edgeMargin": 10,
            "bandGap": 10
        });
    }

    function layoutMetricsFor(screenName) {
        return {
            "safeMargin": 24,
            "elementGap": 14,
            "barPosition": Config.barPosition,
            "barExtent": realBarExtent(),
            "dockEnabled": DockService.shouldShowOnScreen(screenName),
            "dockPosition": Config.dockPosition,
            "dockExtent": realDockExtent(screenName)
        };
    }

    function setActiveSnapGuides(vGuides, hGuides) {
        root.activeVGuides = vGuides || [];
        root.activeHGuides = hGuides || [];
    }

    function clearActiveSnapGuides() {
        if (root.activeVGuides.length > 0)
            root.activeVGuides = [];
        if (root.activeHGuides.length > 0)
            root.activeHGuides = [];
    }

    function toggleSnapEnabled() {
        var next = !root.snapEnabled;
        root.snapEnabled = next;
        if (Config.cfg) {
            Config.cfg.desktopWidgetsSnap = next;
            Config.save();
        }
    }

    // -------------------------------------------------------------------------
    // Serialization, Registry & Undo/Redo
    // -------------------------------------------------------------------------
    function _cloneWidget(w) {
        if (!w || typeof w !== "object")
            return null;
        var type = String(w.type || "clock");
        var meta = getWidgetMeta(type);
        if (!meta)
            return null;
        var modeId = String(w.mode || meta.defaultMode);
        if (!getModeMeta(type, modeId))
            modeId = meta.defaultMode;
        var opts = {};
        if (w.options && typeof w.options === "object") {
            var keys = Object.keys(w.options);
            for (var i = 0; i < keys.length; i++) {
                opts[keys[i]] = w.options[keys[i]];
            }
        }
        if (type === "clock") {
            var normClock = ClockConfig.normalizeClockOptions(opts, modeId, Boolean(Config.cfg && Config.cfg.clock24h));
            opts.style = normClock.style;
            opts.orientation = normClock.orientation;
            opts.showDate = normClock.showDate;
            opts.use24h = normClock.use24h;
            opts.showBackground = normClock.showBackground;
        } else if (type === "media") {
            var normMedia = MediaConfig.normalizeMediaOptions(opts);
            opts.style = normMedia.style;
            opts.orientation = normMedia.orientation;
            opts.showControls = normMedia.showControls;
            opts.showProgress = normMedia.showProgress;
            opts.hideWhenIdle = normMedia.hideWhenIdle;
            opts.showBackground = normMedia.showBackground;
        } else if (type === "spectrum") {
            var normSpec = SpectrumConfig.normalizeSpectrumOptions(opts);
            opts.style = normSpec.style;
            opts.orientation = normSpec.orientation;
            opts.edge = normSpec.edge;
            opts.barCount = normSpec.barCount;
            opts.spectrumOpacity = normSpec.spectrumOpacity;
            opts.mirror = normSpec.mirror;
            opts.peakCaps = normSpec.peakCaps;
            opts.hideWhenIdle = normSpec.hideWhenIdle;
            opts.showBackground = normSpec.showBackground;
        } else if (type === "sysmon") {
            var normSys = SysMonConfig.normalizeSysMonOptions(opts);
            opts.style = normSys.style;
            opts.orientation = normSys.orientation;
            opts.showCpu = normSys.showCpu;
            opts.showRam = normSys.showRam;
            opts.showGpu = normSys.showGpu;
            opts.showTemp = normSys.showTemp;
            opts.showLabels = normSys.showLabels;
            opts.showBackground = normSys.showBackground;
        } else if (type === "battery") {
            var normBat = BatteryConfig.normalizeBatteryOptions(opts);
            opts.style = normBat.style;
            opts.orientation = normBat.orientation;
            opts.showBluetooth = normBat.showBluetooth;
            opts.showDetails = normBat.showDetails;
            opts.showBackground = normBat.showBackground;
        } else if (type === "tasks") {
            var normTasks = TasksConfig.normalizeTasksOptions(opts);
            opts.style = normTasks.style;
            opts.maxItems = normTasks.maxItems;
            opts.showCompleted = normTasks.showCompleted;
            opts.showHeader = normTasks.showHeader;
            opts.showBackground = normTasks.showBackground;
        } else {
            opts.showBackground = Boolean(opts.showBackground === true);
        }
        var rawTone = String(opts.colorTone || "primary");
        opts.colorTone = (rawTone === "light" || rawTone === "dark") ? rawTone : "primary";
        // Universal 3D Perspective / 4-Corner Free Distort options
        opts.tiltX = (typeof opts.tiltX === "number" && !isNaN(opts.tiltX)) ? Math.max(-55, Math.min(55, Math.round(opts.tiltX))) : 0;
        opts.tiltY = (typeof opts.tiltY === "number" && !isNaN(opts.tiltY)) ? Math.max(-55, Math.min(55, Math.round(opts.tiltY))) : 0;
        opts.skewX = (typeof opts.skewX === "number" && !isNaN(opts.skewX)) ? Math.max(-40, Math.min(40, Math.round(opts.skewX))) : 0;
        opts.skewY = (typeof opts.skewY === "number" && !isNaN(opts.skewY)) ? Math.max(-40, Math.min(40, Math.round(opts.skewY))) : 0;
        var cornerKeys = ["cornerTL", "cornerTR", "cornerBR", "cornerBL"];
        for (var ci = 0; ci < cornerKeys.length; ci++) {
            var ck = cornerKeys[ci];
            var rawC = opts[ck];
            var cx = (rawC && typeof rawC.x === "number" && !isNaN(rawC.x)) ? Math.max(-0.65, Math.min(0.65, rawC.x)) : 0;
            var cy = (rawC && typeof rawC.y === "number" && !isNaN(rawC.y)) ? Math.max(-0.65, Math.min(0.65, rawC.y)) : 0;
            opts[ck] = { "x": cx, "y": cy };
        }
        var nx = (typeof w.x === "number" && !isNaN(w.x)) ? w.x : 0.5;
        var ny = (typeof w.y === "number" && !isNaN(w.y)) ? w.y : 0.35;
        var sc = (typeof w.scale === "number" && !isNaN(w.scale)) ? w.scale : meta.defaultScale;
        var rot = (typeof w.rotation === "number" && !isNaN(w.rotation)) ? w.rotation : 0;
        return {
            "id": String(w.id || ("dw_" + Date.now() + "_" + Math.floor(Math.random() * 10000))),
            "type": type,
            "screen": String(w.screen || ""),
            "x": Math.max(0.02, Math.min(0.98, nx)),
            "y": Math.max(0.02, Math.min(0.98, ny)),
            "scale": Math.max(meta.minScale, Math.min(meta.maxScale, sc)),
            "rotation": rot,
            "mode": modeId,
            "options": opts
        };
    }

    function _deepCloneJson(obj) {
        try {
            return JSON.parse(JSON.stringify(obj));
        } catch (e) {
            return obj;
        }
    }

    function snapshotWidgets() {
        var out = [];
        for (var i = 0; i < root.widgets.length; i++) {
            var c = _cloneWidget(root.widgets[i]);
            if (c)
                out.push(c);
        }
        return out;
    }

    function snapshotState() {
        return {
            "kind": "asura_diy_state",
            "widgets": snapshotWidgets(),
            "barPosition": Config.barPosition,
            "barMode": (Config.cfg && Config.cfg.barMode !== undefined) ? Config.cfg.barMode : 1,
            "barApplets": {
                "left": _deepCloneJson(BarAppletService.leftApplets || []),
                "center": _deepCloneJson(BarAppletService.centerApplets || []),
                "right": _deepCloneJson(BarAppletService.rightApplets || [])
            },
            "dockPosition": Config.dockPosition,
            "dockVisibilityMode": Config.dockVisibilityMode,
            "dockShowLauncher": Config.dockShowLauncher,
            "dockMagnification": Config.dockMagnification,
            "dockIconSize": (Config.cfg && Config.cfg.dockIconSize) ? Config.cfg.dockIconSize : 44,
            "dockPinnedApps": Config.cfg ? Config.toArray(Config.cfg.dockPinnedApps) : []
        };
    }

    function pushUndoSnapshot(beforeSnapshot) {
        if (!root.diyModeActive || !beforeSnapshot)
            return;
        root._undoStack = EditMath.undoPush(root._undoStack, beforeSnapshot);
        root._redoStack = [];
    }

    function undo() {
        if (!root.canUndo)
            return;
        var current = snapshotState();
        var popped = EditMath.undoPop(root._undoStack);
        root._undoStack = popped.stack;
        if (!popped.entry)
            return;
        root._redoStack = EditMath.undoPush(root._redoStack, current);
        _applyStateSnapshot(popped.entry);
    }

    function redo() {
        if (!root.canRedo)
            return;
        var current = snapshotState();
        var popped = EditMath.undoPop(root._redoStack);
        root._redoStack = popped.stack;
        if (!popped.entry)
            return;
        root._undoStack = EditMath.undoPush(root._undoStack, current);
        _applyStateSnapshot(popped.entry);
    }

    function _applyWidgetSnapshot(snapList) {
        var restored = [];
        var src = snapList || [];
        for (var i = 0; i < src.length; i++) {
            var c = _cloneWidget(src[i]);
            if (c)
                restored.push(c);
        }
        root.widgets = restored;
        _rebuildIdsIfChanged(restored);
        if (root.selectedWidgetId !== "" && !getWidgetById(root.selectedWidgetId))
            root.selectedWidgetId = "";
        root.dataRevision++;
    }

    function _applyStateSnapshot(entry) {
        if (!entry)
            return;
        if (Array.isArray(entry)) {
            _applyWidgetSnapshot(entry);
            saveDebounceTimer.stop();
            _commitToConfig();
            return;
        }
        if (entry.widgets)
            _applyWidgetSnapshot(entry.widgets);

        if (entry.barApplets && typeof BarAppletService !== "undefined") {
            var prevJson = JSON.stringify({
                "left": BarAppletService.leftApplets || [],
                "center": BarAppletService.centerApplets || [],
                "right": BarAppletService.rightApplets || []
            });
            var nextJson = JSON.stringify(entry.barApplets);
            if (prevJson !== nextJson) {
                BarAppletService.leftApplets = _deepCloneJson(entry.barApplets.left || []);
                BarAppletService.centerApplets = _deepCloneJson(entry.barApplets.center || []);
                BarAppletService.rightApplets = _deepCloneJson(entry.barApplets.right || []);
                BarAppletService.saveConfig();
            }
        }

        if (Config.cfg) {
            if (entry.barPosition !== undefined)
                Config.cfg.barPosition = String(entry.barPosition);
            if (entry.barMode !== undefined)
                Config.cfg.barMode = Number(entry.barMode);
            if (entry.dockPosition !== undefined)
                Config.cfg.dockPosition = String(entry.dockPosition);
            if (entry.dockVisibilityMode !== undefined)
                Config.cfg.dockVisibilityMode = String(entry.dockVisibilityMode);
            if (entry.dockShowLauncher !== undefined)
                Config.cfg.dockShowLauncher = Boolean(entry.dockShowLauncher);
            if (entry.dockMagnification !== undefined)
                Config.cfg.dockMagnification = Boolean(entry.dockMagnification);
            if (entry.dockIconSize !== undefined)
                Config.cfg.dockIconSize = Number(entry.dockIconSize);
            if (entry.dockPinnedApps !== undefined)
                Config.cfg.dockPinnedApps = _deepCloneJson(entry.dockPinnedApps);
            Config.cfg.desktopWidgets = snapshotWidgets();
            saveDebounceTimer.stop();
            Config.save();
            if (typeof DockService !== "undefined")
                DockService.rebuildModel();
        }

        // Revalidate Bar & Dock selections after undo/redo
        if (root.selectedBarAppletId !== "" && !getSelectedBarApplet()) {
            root.selectedBarAppletId = "";
            root.selectedBarZone = "";
            root.appletConfigPopoverOpen = false;
        }
        if (root.selectedDockAppId !== "" && !getSelectedDockItem()) {
            root.selectedDockAppId = "";
            root.selectedDockAppPinned = false;
        }
    }

    function _rebuildIdsIfChanged(list) {
        var nextIds = [];
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].id)
                nextIds.push(list[i].id);
        }
        var same = nextIds.length === root.widgetIds.length;
        if (same) {
            for (var j = 0; j < nextIds.length; j++) {
                if (nextIds[j] !== root.widgetIds[j]) {
                    same = false;
                    break;
                }
            }
        }
        if (!same)
            root.widgetIds = nextIds;
    }

    function _syncFromConfig() {
        var raw = Config.cfg ? Config.toArray(Config.cfg.desktopWidgets) : [];
        var normalized = [];
        for (var i = 0; i < raw.length; i++) {
            var item = _cloneWidget(raw[i]);
            if (item)
                normalized.push(item);
        }
        root.widgets = normalized;
        _rebuildIdsIfChanged(normalized);
        root.snapEnabled = Config.desktopWidgetsSnap;
        root.dataRevision++;
    }

    function _commitToConfig() {
        if (!Config.cfg)
            return;
        Config.cfg.desktopWidgets = snapshotWidgets();
        Config.save();
    }

    function getWidgetMeta(type) {
        for (var i = 0; i < widgetRegistry.length; i++) {
            if (widgetRegistry[i].type === type)
                return widgetRegistry[i];
        }
        return null;
    }

    function getModeMeta(type, modeId) {
        var meta = getWidgetMeta(type);
        if (!meta || !meta.modes || meta.modes.length === 0)
            return null;
        for (var i = 0; i < meta.modes.length; i++) {
            if (meta.modes[i].id === modeId)
                return meta.modes[i];
        }
        return meta.modes[0];
    }

    function getWidgetBaseSize(type, modeId, options) {
        var hasBg = Boolean(options && options.showBackground === true);
        var bgPad = hasBg ? 32 : 0;
        if (type === "clock") {
            var norm = ClockConfig.normalizeClockOptions(options, modeId, Boolean(Config.cfg && Config.cfg.clock24h));
            var sz = ClockConfig.computeClockBaseSize(norm);
            return {
                "baseW": sz.baseW + bgPad,
                "baseH": sz.baseH + bgPad
            };
        }
        if (type === "media") {
            var mNorm = MediaConfig.normalizeMediaOptions(options);
            var mSz = MediaConfig.computeMediaBaseSize(mNorm);
            return {
                "baseW": mSz.baseW + bgPad,
                "baseH": mSz.baseH + bgPad
            };
        }
        if (type === "spectrum") {
            var sNorm = SpectrumConfig.normalizeSpectrumOptions(options);
            var sSz = SpectrumConfig.computeSpectrumBaseSize(sNorm);
            return {
                "baseW": sSz.baseW + bgPad,
                "baseH": sSz.baseH + bgPad
            };
        }
        if (type === "sysmon") {
            var smNorm = SysMonConfig.normalizeSysMonOptions(options);
            var smSz = SysMonConfig.computeSysMonBaseSize(smNorm);
            return {
                "baseW": smSz.baseW + bgPad,
                "baseH": smSz.baseH + bgPad
            };
        }
        if (type === "battery") {
            var bNorm = BatteryConfig.normalizeBatteryOptions(options);
            var bSz = BatteryConfig.computeBatteryBaseSize(bNorm);
            return {
                "baseW": bSz.baseW + bgPad,
                "baseH": bSz.baseH + bgPad
            };
        }
        if (type === "tasks") {
            var tNorm = TasksConfig.normalizeTasksOptions(options);
            var tSz = TasksConfig.computeTasksBaseSize(tNorm);
            return {
                "baseW": tSz.baseW + bgPad,
                "baseH": tSz.baseH + bgPad
            };
        }
        var m = getModeMeta(type, modeId);
        return {
            "baseW": (m ? Number(m.baseW || 260) : 260) + bgPad,
            "baseH": (m ? Number(m.baseH || 110) : 110) + bgPad
        };
    }

    function getNormalizedOptions(type, modeId, options) {
        var out;
        if (type === "clock")
            out = ClockConfig.normalizeClockOptions(options, modeId, Boolean(Config.cfg && Config.cfg.clock24h));
        else if (type === "media")
            out = MediaConfig.normalizeMediaOptions(options);
        else if (type === "spectrum")
            out = SpectrumConfig.normalizeSpectrumOptions(options);
        else if (type === "sysmon")
            out = SysMonConfig.normalizeSysMonOptions(options);
        else if (type === "battery")
            out = BatteryConfig.normalizeBatteryOptions(options);
        else if (type === "tasks")
            out = TasksConfig.normalizeTasksOptions(options);
        else {
            out = {};
            if (options && typeof options === "object") {
                var ks = Object.keys(options);
                for (var i = 0; i < ks.length; i++) out[ks[i]] = options[ks[i]];
            }
            out.showBackground = Boolean(out.showBackground === true);
        }
        var rt = String((options && options.colorTone) ? options.colorTone : "primary");
        out.colorTone = (rt === "light" || rt === "dark") ? rt : "primary";
        return out;
    }

    function resolveWidgetAccent(colorTone) {
        return resolveWidgetPalette(colorTone).inkAccent;
    }

    function resolveWidgetPalette(colorTone) {
        var t = String(colorTone || "primary");
        var cfg = Colors.cfg;
        var pri = cfg ? cfg.primary : "#89b4fa";
        var sec = (cfg && cfg.secondary) ? cfg.secondary : pri;
        var ter = (cfg && cfg.tertiary) ? cfg.tertiary : sec;
        var warm = (cfg && cfg.base09) ? cfg.base09 : "#fab387";
        var succ = (cfg && cfg.success) ? cfg.success : ((cfg && cfg.base0B) ? cfg.base0B : "#a6e3a1");
        var warn = (cfg && cfg.base0A) ? cfg.base0A : "#f9e2af";
        var err = (cfg && cfg.error) ? cfg.error : ((cfg && cfg.base08) ? cfg.base08 : "#f38ba8");
        var bright = cfg ? cfg.textBright : "#f5f5f7";
        var dark = Colors.m3SurfaceContainerLowest;
        if (t === "light") {
            return {
                "inkPrimary": bright,
                "inkSecondary": Qt.alpha(bright, 0.72),
                "inkAccent": bright,
                "onAccent": dark,
                "surfaceContainer": Qt.alpha(bright, 0.16),
                "onSurfaceContainer": bright,
                "accent2": Qt.alpha(bright, 0.86),
                "accent3": Qt.alpha(bright, 0.72),
                "accentWarm": Qt.alpha(bright, 0.80),
                "accentSuccess": bright,
                "accentWarning": Qt.alpha(bright, 0.84),
                "accentError": Qt.tint(bright, Qt.alpha(err, 0.45))
            };
        }
        if (t === "dark") {
            var dk1 = Qt.tint(dark, Qt.alpha(pri, 0.28));
            return {
                "inkPrimary": dark,
                "inkSecondary": Qt.alpha(dark, 0.72),
                "inkAccent": dk1,
                "onAccent": bright,
                "surfaceContainer": Qt.alpha(dark, 0.16),
                "onSurfaceContainer": dark,
                "accent2": Qt.tint(dark, Qt.alpha(sec, 0.34)),
                "accent3": Qt.tint(dark, Qt.alpha(ter, 0.34)),
                "accentWarm": Qt.tint(dark, Qt.alpha(warm, 0.36)),
                "accentSuccess": Qt.tint(dark, Qt.alpha(succ, 0.34)),
                "accentWarning": Qt.tint(dark, Qt.alpha(warn, 0.36)),
                "accentError": Qt.tint(dark, Qt.alpha(err, 0.42))
            };
        }
        return {
            "inkPrimary": bright,
            "inkSecondary": Qt.alpha(bright, 0.72),
            "inkAccent": pri,
            "onAccent": dark,
            "surfaceContainer": Colors.m3SecondaryContainer,
            "onSurfaceContainer": Colors.m3OnSecondaryContainer,
            "accent2": sec,
            "accent3": ter,
            "accentWarm": warm,
            "accentSuccess": succ,
            "accentWarning": warn,
            "accentError": err
        };
    }

    function getStyleMeta(type, styleId) {
        if (type === "clock") return ClockConfig.getStyleMeta(styleId);
        if (type === "media") return MediaConfig.getStyleMeta(styleId);
        if (type === "spectrum") return SpectrumConfig.getStyleMeta(styleId);
        if (type === "sysmon") return SysMonConfig.getStyleMeta(styleId);
        if (type === "battery") return BatteryConfig.getStyleMeta(styleId);
        if (type === "tasks") return TasksConfig.getStyleMeta(styleId);
        return null;
    }

    function getWidgetById(widgetId) {
        if (!widgetId)
            return null;
        for (var i = 0; i < root.widgets.length; i++) {
            if (root.widgets[i] && root.widgets[i].id === widgetId)
                return root.widgets[i];
        }
        return null;
    }

    function _isPrimaryScreen(screenName) {
        if (typeof DockService !== "undefined" && DockService.primaryScreenName)
            return DockService.primaryScreenName === screenName;
        var screens = Quickshell.screens || [];
        return screens.length > 0 && screens[0].name === screenName;
    }

    function widgetsForScreen(screenName) {
        var out = [];
        var screens = Quickshell.screens || [];
        var singleScreen = screens.length <= 1;
        var isPrimary = _isPrimaryScreen(screenName);
        for (var i = 0; i < root.widgets.length; i++) {
            var w = root.widgets[i];
            if (!w) continue;
            if (w.screen === screenName || (w.screen === "" && (singleScreen || isPrimary))) {
                out.push(w);
            }
        }
        return out;
    }

    function widgetIdsForScreen(screenName) {
        var _ids = root.widgetIds;
        var out = [];
        var screens = Quickshell.screens || [];
        var singleScreen = screens.length <= 1;
        var isPrimary = _isPrimaryScreen(screenName);
        for (var i = 0; i < _ids.length; i++) {
            var w = getWidgetById(_ids[i]);
            if (!w) continue;
            if (w.screen === screenName || (w.screen === "" && (singleScreen || isPrimary))) {
                out.push(w.id);
            }
        }
        return out;
    }

    // -------------------------------------------------------------------------
    // Widget CRUD
    // -------------------------------------------------------------------------
    function addWidget(type, screenName, normX, normY) {
        var meta = getWidgetMeta(type);
        if (!meta)
            return null;

        var before = snapshotState();
        var targetScreen = screenName || MenuService.getFocusedMonitorName() || "";
        var xPos = (typeof normX === "number" && !isNaN(normX)) ? normX : 0.5;
        var yPos = (typeof normY === "number" && !isNaN(normY)) ? normY : 0.34;

        if (normX === undefined && normY === undefined) {
            var existing = widgetsForScreen(targetScreen);
            for (var k = 0; k < existing.length; k++) {
                if (Math.abs(existing[k].x - xPos) < 0.03 && Math.abs(existing[k].y - yPos) < 0.03) {
                    xPos = Math.min(0.82, xPos + 0.035);
                    yPos = Math.min(0.76, yPos + 0.045);
                }
            }
        }

        var defaultOpts = {};
        if (type === "clock") {
            defaultOpts = ClockConfig.normalizeClockOptions(meta.defaultOptions, meta.defaultMode, Boolean(Config.cfg && Config.cfg.clock24h));
        }

        var created = _cloneWidget({
            "id": "dw_" + Date.now() + "_" + Math.floor(Math.random() * 10000),
            "type": type,
            "screen": targetScreen,
            "x": Math.max(0.05, Math.min(0.95, xPos)),
            "y": Math.max(0.05, Math.min(0.95, yPos)),
            "scale": meta.defaultScale,
            "rotation": 0,
            "mode": meta.defaultMode,
            "options": defaultOpts
        });
        if (!created)
            return null;

        pushUndoSnapshot(before);
        var next = root.widgets.slice();
        next.push(created);
        root.widgets = next;
        _rebuildIdsIfChanged(next);
        root.dataRevision++;
        root.selectedWidgetId = created.id;
        _commitToConfig();
        return created;
    }

    function duplicateWidget(widgetId) {
        var src = getWidgetById(widgetId);
        if (!src)
            return null;
        var before = snapshotState();
        var copy = _cloneWidget(src);
        if (!copy)
            return null;
        copy.id = "dw_" + Date.now() + "_" + Math.floor(Math.random() * 10000);
        copy.x = Math.min(0.92, copy.x + 0.03);
        copy.y = Math.min(0.88, copy.y + 0.04);

        pushUndoSnapshot(before);
        var next = root.widgets.slice();
        next.push(copy);
        root.widgets = next;
        _rebuildIdsIfChanged(next);
        root.dataRevision++;
        root.selectedWidgetId = copy.id;
        _commitToConfig();
        return copy;
    }

    function updateWidget(widgetId, patch, persistNow, recordUndo) {
        if (!widgetId || !patch)
            return;
        var before = (recordUndo === true) ? snapshotState() : null;
        var next = root.widgets.slice();
        var changed = false;
        for (var i = 0; i < next.length; i++) {
            var w = next[i];
            if (!w || w.id !== widgetId)
                continue;
            var merged = _cloneWidget(w);
            if (!merged)
                continue;
            var meta = getWidgetMeta(merged.type);
            if (patch.x !== undefined)
                merged.x = Math.max(0.02, Math.min(0.98, Number(patch.x)));
            if (patch.y !== undefined)
                merged.y = Math.max(0.02, Math.min(0.98, Number(patch.y)));
            if (patch.scale !== undefined && meta)
                merged.scale = Math.max(meta.minScale, Math.min(meta.maxScale, Number(patch.scale)));
            if (patch.rotation !== undefined)
                merged.rotation = Number(patch.rotation);
            if (patch.mode !== undefined && getModeMeta(merged.type, patch.mode))
                merged.mode = String(patch.mode);
            if (patch.options && typeof patch.options === "object") {
                var optKeys = Object.keys(patch.options);
                for (var oi = 0; oi < optKeys.length; oi++) {
                    merged.options[optKeys[oi]] = patch.options[optKeys[oi]];
                }
            }
            next[i] = merged;
            changed = true;
            break;
        }
        if (!changed)
            return;
        if (before)
            pushUndoSnapshot(before);
        root.widgets = next;
        root.dataRevision++;
        if (persistNow === false) {
            saveDebounceTimer.restart();
        } else {
            saveDebounceTimer.stop();
            _commitToConfig();
        }
    }

    function removeWidget(widgetId) {
        if (!widgetId)
            return;
        var before = snapshotState();
        var next = [];
        var removed = false;
        for (var i = 0; i < root.widgets.length; i++) {
            if (root.widgets[i] && root.widgets[i].id !== widgetId)
                next.push(root.widgets[i]);
            else if (root.widgets[i] && root.widgets[i].id === widgetId)
                removed = true;
        }
        if (!removed)
            return;
        pushUndoSnapshot(before);
        root.widgets = next;
        _rebuildIdsIfChanged(next);
        root.dataRevision++;
        if (root.selectedWidgetId === widgetId)
            root.selectedWidgetId = "";
        if (root.widgetMenuId === widgetId)
            closeWidgetMenu();
        saveDebounceTimer.stop();
        _commitToConfig();
    }

    function nudgeSelectedWidget(dxNorm, dyNorm) {
        if (!root.selectedWidgetId)
            return;
        var w = getWidgetById(root.selectedWidgetId);
        if (!w)
            return;
        updateWidget(w.id, {
            "x": w.x + dxNorm,
            "y": w.y + dyNorm
        }, true, true);
    }

    function selectWidget(widgetId) {
        var idStr = widgetId || "";
        root.selectedWidgetId = idStr;
        if (idStr !== "") {
            root.diyFocusTarget = "desktop";
            root.selectedBarAppletId = "";
            root.selectedBarZone = "";
            root.selectedDockAppId = "";
            root.selectedDockAppPinned = false;
            root.appletConfigPopoverOpen = false;
        }
    }

    function clearSelection() {
        root.selectedWidgetId = "";
        root.selectedBarAppletId = "";
        root.selectedBarZone = "";
        root.selectedDockAppId = "";
        root.selectedDockAppPinned = false;
        root.appletConfigPopoverOpen = false;
    }

    function focusDesktop() {
        root.closeWidgetMenu();
        root.diyFocusTarget = "desktop";
        root.selectedBarAppletId = "";
        root.selectedBarZone = "";
        root.selectedDockAppId = "";
        root.selectedDockAppPinned = false;
        root.appletConfigPopoverOpen = false;
        root.hoveredBarZone = "";
    }

    function focusBar() {
        root.closeWidgetMenu();
        root.diyFocusTarget = "bar";
        root.selectedWidgetId = "";
        root.selectedBarAppletId = "";
        root.selectedBarZone = "";
        root.selectedDockAppId = "";
        root.selectedDockAppPinned = false;
        root.appletConfigPopoverOpen = false;
    }

    function focusDock() {
        root.closeWidgetMenu();
        root.diyFocusTarget = "dock";
        root.selectedWidgetId = "";
        root.selectedBarAppletId = "";
        root.selectedBarZone = "";
        root.selectedDockAppId = "";
        root.selectedDockAppPinned = false;
        root.appletConfigPopoverOpen = false;
        root.hoveredBarZone = "";
    }

    function selectBarApplet(zone, appletId) {
        root.closeWidgetMenu();
        root.diyFocusTarget = "bar";
        root.selectedWidgetId = "";
        root.selectedDockAppId = "";
        root.selectedDockAppPinned = false;
        if (root.selectedBarAppletId !== (appletId || ""))
            root.appletConfigPopoverOpen = false;
        root.selectedBarZone = zone || "";
        root.selectedBarAppletId = appletId || "";
    }

    function selectDockApp(appId, isPinned) {
        root.closeWidgetMenu();
        root.diyFocusTarget = "dock";
        root.selectedWidgetId = "";
        root.selectedBarAppletId = "";
        root.selectedBarZone = "";
        root.appletConfigPopoverOpen = false;
        root.selectedDockAppId = appId || "";
        root.selectedDockAppPinned = Boolean(isPinned);
    }

    function getSelectedBarApplet() {
        if (!root.selectedBarAppletId || typeof BarAppletService === "undefined")
            return null;
        var zones = [
            { "name": "left", "list": BarAppletService.leftApplets || [] },
            { "name": "center", "list": BarAppletService.centerApplets || [] },
            { "name": "right", "list": BarAppletService.rightApplets || [] }
        ];
        for (var z = 0; z < zones.length; z++) {
            var list = zones[z].list;
            for (var i = 0; i < list.length; i++) {
                if (list[i] && list[i].id === root.selectedBarAppletId) {
                    return {
                        "zone": zones[z].name,
                        "index": i,
                        "count": list.length,
                        "item": list[i]
                    };
                }
            }
        }
        return null;
    }

    function getSelectedDockItem() {
        if (!root.selectedDockAppId || typeof DockService === "undefined")
            return null;
        var targetNorm = DockService._normId(root.selectedDockAppId);
        var pinned = DockService.pinnedItems || [];
        for (var i = 0; i < pinned.length; i++) {
            var p = pinned[i];
            if (p && (DockService._normId(p.appId) === targetNorm || DockService._normId(p.key) === targetNorm)) {
                return { "pinned": true, "index": i, "count": pinned.length, "item": p };
            }
        }
        var unpinned = DockService.runningUnpinnedItems || [];
        for (var j = 0; j < unpinned.length; j++) {
            var u = unpinned[j];
            if (u && (DockService._normId(u.appId) === targetNorm || DockService._normId(u.key) === targetNorm)) {
                return { "pinned": false, "index": j, "count": unpinned.length, "item": u };
            }
        }
        return null;
    }

    // -------------------------------------------------------------------------
    // Unified DIY Mutations for Bar & Dock (all recorded in Undo/Redo stack)
    // -------------------------------------------------------------------------
    function commitEdgeMove(target, newEdge) {
        var validEdges = ["top", "bottom", "left", "right"];
        if (validEdges.indexOf(newEdge) === -1 || !Config.cfg) {
            root.edgeDragTarget = "";
            root.hoveredDropEdge = "";
            return;
        }
        if (target === "bar" && Config.barPosition !== newEdge) {
            pushUndoSnapshot(snapshotState());
            Config.cfg.barPosition = newEdge;
            Config.save();
        } else if (target === "dock" && Config.dockPosition !== newEdge) {
            pushUndoSnapshot(snapshotState());
            Config.cfg.dockPosition = newEdge;
            Config.save();
        }
        root.edgeDragTarget = "";
        root.hoveredDropEdge = "";
    }

    function setBarModeDiy(modeVal) {
        if (!Config.cfg || Config.cfg.barMode === modeVal)
            return;
        pushUndoSnapshot(snapshotState());
        Config.cfg.barMode = modeVal;
        Config.save();
    }

    function addBarAppletDiy(zone, type, insertIndex) {
        var targetZone = zone || (root.selectedBarZone || "right");
        pushUndoSnapshot(snapshotState());
        var created = BarAppletService.addApplet(targetZone, type, undefined, insertIndex);
        if (created && created.id)
            root.selectBarApplet(targetZone, created.id);
        return created;
    }

    function removeBarAppletDiy(zone, id) {
        if (!zone || !id)
            return;
        pushUndoSnapshot(snapshotState());
        BarAppletService.removeApplet(zone, id);
        if (root.selectedBarAppletId === id) {
            root.selectedBarAppletId = "";
            root.selectedBarZone = "";
            root.appletConfigPopoverOpen = false;
        }
    }

    function toggleBarAppletVisibilityDiy(zone, id) {
        if (!zone || !id)
            return;
        pushUndoSnapshot(snapshotState());
        BarAppletService.toggleVisibility(zone, id);
    }

    function toggleBarAppletBackgroundDiy(zone, id) {
        if (!zone || !id)
            return;
        pushUndoSnapshot(snapshotState());
        BarAppletService.toggleBackground(zone, id);
    }

    function stepBarAppletDiy(zone, id, delta) {
        var info = getSelectedBarApplet();
        if (!info || info.item.id !== id)
            return;
        if (delta < 0 && info.index > 0) {
            pushUndoSnapshot(snapshotState());
            BarAppletService.moveAppletUp(info.zone, info.index);
        } else if (delta > 0 && info.index < info.count - 1) {
            pushUndoSnapshot(snapshotState());
            BarAppletService.moveAppletDown(info.zone, info.index);
        }
    }

    function moveBarAppletDiy(fromZone, fromIndex, appletId, toZone, toIndex) {
        if (!fromZone || !toZone || !appletId)
            return;
        if (fromZone === toZone && (toIndex === fromIndex || toIndex === fromIndex + 1))
            return;
        pushUndoSnapshot(snapshotState());
        BarAppletService.dropMove(fromZone, fromIndex, appletId, toZone, toIndex);
        root.selectedBarZone = toZone;
        root.selectedBarAppletId = appletId;
    }

    function transferBarAppletDiy(id, fromZone, toZone) {
        if (!id || !fromZone || !toZone || fromZone === toZone)
            return;
        pushUndoSnapshot(snapshotState());
        BarAppletService.transferApplet(id, fromZone, toZone, -1);
        root.selectedBarZone = toZone;
        root.selectedBarAppletId = id;
    }

    function setDockVisibilityModeDiy(modeStr) {
        if (!Config.cfg || Config.dockVisibilityMode === modeStr)
            return;
        pushUndoSnapshot(snapshotState());
        Config.cfg.dockVisibilityMode = modeStr;
        Config.save();
    }

    function toggleDockShowLauncherDiy() {
        if (!Config.cfg)
            return;
        pushUndoSnapshot(snapshotState());
        Config.cfg.dockShowLauncher = !Boolean(Config.cfg.dockShowLauncher);
        Config.save();
    }

    function toggleDockMagnificationDiy() {
        if (!Config.cfg)
            return;
        pushUndoSnapshot(snapshotState());
        Config.cfg.dockMagnification = !Config.dockMagnification;
        Config.save();
    }

    function setDockIconSizeDiy(px) {
        if (!Config.cfg || Number(Config.cfg.dockIconSize) === Number(px))
            return;
        pushUndoSnapshot(snapshotState());
        Config.cfg.dockIconSize = Number(px);
        Config.save();
    }

    function pinDockAppDiy(appId, insertIndex) {
        if (!appId || DockService.isPinned(appId))
            return;
        pushUndoSnapshot(snapshotState());
        DockService.pinApp(appId, insertIndex);
        root.selectDockApp(appId, true);
    }

    function unpinDockAppDiy(appId) {
        if (!appId || !DockService.isPinned(appId))
            return;
        pushUndoSnapshot(snapshotState());
        DockService.unpinApp(appId);
        var nextItem = getSelectedDockItem();
        if (nextItem) {
            root.selectedDockAppPinned = nextItem.pinned;
        } else {
            root.selectedDockAppId = "";
            root.selectedDockAppPinned = false;
        }
    }

    function moveDockPinnedAppDiy(fromIndex, toIndex) {
        if (fromIndex === toIndex || fromIndex < 0 || toIndex < 0)
            return;
        pushUndoSnapshot(snapshotState());
        DockService.movePinnedApp(fromIndex, toIndex);
    }

    function stepDockPinnedAppDiy(appId, delta) {
        var info = getSelectedDockItem();
        if (!info || !info.pinned)
            return;
        var nextIdx = info.index + delta;
        if (nextIdx < 0 || nextIdx >= info.count)
            return;
        moveDockPinnedAppDiy(info.index, nextIdx);
    }

    // -------------------------------------------------------------------------
    // Menus & Escape Precedence Ladder
    // -------------------------------------------------------------------------
    function openContextMenu(screenName, x, y) {
        if (root.diyModeActive)
            return;
        MenuService.closeAll();
        root.contextMenuScreen = screenName || MenuService.getFocusedMonitorName() || "";
        root.contextMenuX = x;
        root.contextMenuY = y;
        root.contextMenuOpen = true;
        root.contextMenuRevision++;
    }

    function closeContextMenu() {
        root.contextMenuOpen = false;
    }

    function openWidgetMenu(widgetId, screenName, x, y) {
        if (!root.diyModeActive || !widgetId)
            return;
        root.selectWidget(widgetId);
        root.widgetMenuId = widgetId;
        root.widgetMenuScreen = screenName || root.diyMonitorName || MenuService.getFocusedMonitorName() || "";
        root.widgetMenuX = x;
        root.widgetMenuY = y;
        root.widgetMenuOpen = true;
    }

    function closeWidgetMenu() {
        root.widgetMenuOpen = false;
        root.widgetMenuId = "";
    }

    function handleEscape() {
        var action = EditMath.resolveEscape({
            "menuOpen": root.widgetMenuOpen,
            "desktopMenuOpen": root.contextMenuOpen,
            "popoverOpen": root.appletConfigPopoverOpen,
            "gestureInFlight": root.isManipulatingWidget || root.edgeDragTarget !== "",
            "hasItemSelection": root.selectedWidgetId !== "" || root.selectedBarAppletId !== "" || root.selectedDockAppId !== "",
            "selectionCount": (root.selectedWidgetId !== "" || root.selectedBarAppletId !== "" || root.selectedDockAppId !== "") ? 1 : 0,
            "focusTarget": root.diyFocusTarget
        });
        if (action === "closeMenu") {
            root.closeWidgetMenu();
            root.closeContextMenu();
            root.appletConfigPopoverOpen = false;
            return true;
        }
        if (action === "cancelGesture") {
            root.cancelActiveGestureRequested();
            root.isManipulatingWidget = false;
            root.edgeDragTarget = "";
            root.hoveredDropEdge = "";
            root.hoveredBarZone = "";
            root.externalBarDragActive = false;
            root.externalDockDragActive = false;
            root.resolvedBarDropZone = "";
            root.resolvedBarDropIndex = -1;
            root.resolvedDockDropIndex = -1;
            root.clearActiveSnapGuides();
            return true;
        }
        if (action === "clearSelection") {
            root.clearSelection();
            return true;
        }
        if (action === "clearFocusTarget") {
            root.focusDesktop();
            return true;
        }
        if (action === "exit" && root.diyModeActive) {
            root.exitDiyMode();
            return true;
        }
        return false;
    }

    // -------------------------------------------------------------------------
    // Temporary Empty-Workspace Parking (mirrors ii-p3drovfx)
    // -------------------------------------------------------------------------
    function _parkToEmptyWorkspaceIfNeeded(targetScreen) {
        root._savedWorkspaceId = 0;
        root._tempWorkspaceId = 0;
        root._lockedWorkspaceId = 0;
        root._parkedMonitorName = "";
        root._workspaceLockArmed = false;
        if (!targetScreen || typeof DockService === "undefined")
            return;

        var mons = DockService.monitorsInfo || [];
        var mon = null;
        for (var i = 0; i < mons.length; i++) {
            if (mons[i] && mons[i].name === targetScreen) {
                mon = mons[i];
                break;
            }
        }
        if (!mon)
            return;

        // Close any open special workspace first so the desktop is unobstructed
        var specName = String(mon.activeSpecialWorkspaceName || "").trim();
        if (specName !== "") {
            root._dispatchToggleSpecial(specName);
        }

        var activeWs = mon.activeWorkspaceId || 0;
        if (activeWs <= 0)
            return;

        var clients = DockService.runningClients || [];
        var hasWindowsHere = false;
        var occupiedWs = {};
        for (var c = 0; c < clients.length; c++) {
            var cl = clients[c];
            if (!cl) continue;
            var cw = cl.workspaceId || 0;
            if (cw > 0)
                occupiedWs[cw] = true;
            if (cw === activeWs && (!cl.monitorName || cl.monitorName === targetScreen))
                hasWindowsHere = true;
        }
        for (var m = 0; m < mons.length; m++) {
            if (mons[m] && mons[m].activeWorkspaceId > 0)
                occupiedWs[mons[m].activeWorkspaceId] = true;
        }

        if (!hasWindowsHere) {
            root._lockedWorkspaceId = activeWs;
            root._parkedMonitorName = targetScreen;
            workspaceLockArmTimer.restart();
            return;
        }

        // Allocate a clean high-numbered temporary empty workspace (91..140)
        var tempWs = 91;
        while (occupiedWs[tempWs] && tempWs < 140)
            tempWs++;

        root._savedWorkspaceId = activeWs;
        root._tempWorkspaceId = tempWs;
        root._lockedWorkspaceId = tempWs;
        root._parkedMonitorName = targetScreen;
        root._dispatchFocusMonitor(targetScreen);
        root._dispatchFocusWorkspace(tempWs);
        workspaceLockArmTimer.restart();
    }

    function _restoreParkedWorkspace() {
        var saved = root._savedWorkspaceId;
        var temp = root._tempWorkspaceId;
        var monName = root._parkedMonitorName;
        root._savedWorkspaceId = 0;
        root._tempWorkspaceId = 0;
        root._parkedMonitorName = "";
        if (saved <= 0 || temp <= 0 || !monName)
            return;

        // Only restore if the monitor is still parked on our temporary workspace
        var mons = (typeof DockService !== "undefined" && DockService.monitorsInfo) ? DockService.monitorsInfo : [];
        var stillOnTemp = true;
        for (var i = 0; i < mons.length; i++) {
            if (mons[i] && mons[i].name === monName) {
                var curWs = mons[i].activeWorkspaceId || 0;
                stillOnTemp = (curWs === temp || curWs === saved);
                break;
            }
        }
        if (stillOnTemp) {
            root._dispatchFocusMonitor(monName);
            root._dispatchFocusWorkspace(saved);
        }
    }

    // -------------------------------------------------------------------------
    // Enter / Exit DIY Mode
    // -------------------------------------------------------------------------
    function enterDiyMode(screenName) {
        if (root.diyModeActive)
            return;
        root.closeContextMenu();
        root.closeWidgetMenu();
        MenuService.closeAll();
        var targetScreen = screenName || MenuService.getFocusedMonitorName() || "";
        root.diyMonitorName = targetScreen;
        root.diyFocusTarget = "desktop";
        root.clearSelection();
        root.isManipulatingWidget = false;
        root.edgeDragTarget = "";
        root.hoveredDropEdge = "";
        root.hoveredBarZone = "";
        root.externalBarDragActive = false;
        root.externalDockDragActive = false;
        root.resolvedBarDropZone = "";
        root.resolvedBarDropIndex = -1;
        root.resolvedDockDropIndex = -1;
        root.chromeSearchFocused = false;
        root.clearActiveSnapGuides();
        root._undoStack = [];
        root._redoStack = [];
        root._parkToEmptyWorkspaceIfNeeded(targetScreen);
        root._enterDiySubmap();
        root.diyModeActive = true;
    }

    function exitDiyMode() {
        if (!root.diyModeActive)
            return;
        workspaceLockArmTimer.stop();
        root._workspaceLockArmed = false;
        root._lockedWorkspaceId = 0;
        root._exitDiySubmap();
        saveDebounceTimer.stop();
        root._commitToConfig();
        root.closeWidgetMenu();
        root.isManipulatingWidget = false;
        root.edgeDragTarget = "";
        root.hoveredDropEdge = "";
        root.hoveredBarZone = "";
        root.externalBarDragActive = false;
        root.externalDockDragActive = false;
        root.resolvedBarDropZone = "";
        root.resolvedBarDropIndex = -1;
        root.resolvedDockDropIndex = -1;
        root.chromeSearchFocused = false;
        root.clearSelection();
        root.diyFocusTarget = "desktop";
        root.clearActiveSnapGuides();
        root.diyModeActive = false;
        root._restoreParkedWorkspace();
    }

    function openDefaultTerminal() {
        var cmd = "";
        if (typeof DefaultAppsService !== "undefined" && DefaultAppsService.currentApps && DefaultAppsService.currentApps.terminal) {
            cmd = String(DefaultAppsService.currentApps.terminal).trim();
        }
        if (!cmd && Config.cfg && Config.cfg.defaultApps && Config.cfg.defaultApps.terminal) {
            cmd = String(Config.cfg.defaultApps.terminal).trim();
        }
        if (!cmd)
            cmd = "kitty";

        if (typeof DefaultAppsService !== "undefined" && typeof DefaultAppsService.testLaunch === "function") {
            DefaultAppsService.testLaunch(cmd);
        } else {
            var safeCmd = cmd.replace(/\\/g, "\\\\").replace(/"/g, "\\\"");
            Hyprland.dispatch('hl.dsp.exec_cmd("' + safeCmd + '")');
        }
    }

    Connections {
        target: Config
        function onReadyChanged() {
            if (Config.ready)
                root._syncFromConfig();
        }
    }

    Connections {
        target: Config.cfg
        function onDesktopWidgetsChanged() {
            if (!root.isManipulatingWidget && !saveDebounceTimer.running)
                root._syncFromConfig();
        }
        function onDesktopWidgetsSnapChanged() {
            root.snapEnabled = Config.desktopWidgetsSnap;
        }
    }

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            if (!root.diyModeActive || !root._workspaceLockArmed || root._lockedWorkspaceId <= 0)
                return;
            var curWs = (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id !== undefined)
                ? Hyprland.focusedWorkspace.id : 0;
            if (curWs !== root._lockedWorkspaceId) {
                var now = Date.now();
                if (now - root._lastBounceMs < 80)
                    return;
                root._lastBounceMs = now;
                if (root._parkedMonitorName)
                    root._dispatchFocusMonitor(root._parkedMonitorName);
                root._dispatchFocusWorkspace(root._lockedWorkspaceId);
            }
        }
    }

    Connections {
        target: DockService
        function onMonitorsInfoChanged() {
            if (!root.diyModeActive || !root._workspaceLockArmed || !root._parkedMonitorName)
                return;
            var mons = DockService.monitorsInfo || [];
            for (var i = 0; i < mons.length; i++) {
                var m = mons[i];
                if (m && m.name === root._parkedMonitorName) {
                    var spec = String(m.activeSpecialWorkspaceName || "").trim();
                    if (spec !== "") {
                        var now = Date.now();
                        if (now - root._lastBounceMs >= 80) {
                            root._lastBounceMs = now;
                            root._dispatchToggleSpecial(spec);
                        }
                    }
                    break;
                }
            }
        }
    }

    Connections {
        target: MenuService
        function onCloseAllRequested() {
            root.closeContextMenu();
        }
    }

    IpcHandler {
        target: "widgets"
        function diy() {
            root.enterDiyMode(MenuService.getFocusedMonitorName());
        }
        function toggleDiy() {
            if (root.diyModeActive)
                root.exitDiyMode();
            else
                root.enterDiyMode(MenuService.getFocusedMonitorName());
        }
    }

    Component.onCompleted: {
        if (Config.ready)
            root._syncFromConfig();
    }

    Component.onDestruction: {
        if (root.diyModeActive)
            root._exitDiySubmap();
    }
}
