import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
pragma Singleton

Singleton {
    id: root

    readonly property alias cfg: adapter
    readonly property bool ready: file.loaded
    property bool reloading: false
    readonly property string wallpaperUrl: toFileUrl(adapter.wallpaper)
    readonly property string wallpaperCleanPath: toLocalPath(adapter.wallpaper)
    readonly property real effectiveGeneralOpacity: (adapter.generalOpacity !== undefined && adapter.generalOpacity >= 0) ? Math.max(0, Math.min(1, adapter.generalOpacity)) : 0.85
    readonly property real effectiveBarOpacity: (adapter.barFollowsGeneralOpacity !== false) ? effectiveGeneralOpacity : ((adapter.opacity !== undefined && adapter.opacity >= 0) ? Math.max(0, Math.min(1, adapter.opacity)) : 1)
    readonly property string effectiveBlurStrength: (adapter.blurStrength !== undefined) ? adapter.blurStrength : "3"
    readonly property bool effectiveBarMeltEnabled: (adapter.barMeltEnabled !== undefined) ? adapter.barMeltEnabled : true
    readonly property int effectiveBarMeltRadius: (adapter.barMeltRadius !== undefined && adapter.barMeltRadius > 0) ? adapter.barMeltRadius : 16
    readonly property string effectiveBarMeltStyle: (adapter.barMeltStyle !== undefined) ? adapter.barMeltStyle : "organic"
    readonly property bool effectiveBarLiquidPhysicsEnabled: (adapter.barLiquidPhysicsEnabled !== undefined) ? adapter.barLiquidPhysicsEnabled : true
    readonly property real effectiveBarLiquidIntensity: (adapter.barLiquidIntensity !== undefined && adapter.barLiquidIntensity >= 0) ? Math.max(0.0, Math.min(0.15, adapter.barLiquidIntensity)) : 0.06
    readonly property bool effectiveBarOrganicOutlineEnabled: (adapter.barOrganicOutlineEnabled !== undefined) ? adapter.barOrganicOutlineEnabled : true
    readonly property real effectiveMotionSpeed: (adapter.motionSpeed !== undefined && adapter.motionSpeed > 0) ? Math.max(0.4, Math.min(2.5, adapter.motionSpeed)) : 1.0
    readonly property bool effectiveReduceMotion: (adapter.reduceMotion !== undefined) ? adapter.reduceMotion : false
    readonly property int effectiveGeneralRadius: (adapter.generalRadius !== undefined && adapter.generalRadius >= 0) ? adapter.generalRadius : 20
    readonly property real effectiveGeneralRadiusRatio: Math.max(0, Math.min(1, effectiveGeneralRadius / 36.0))
    readonly property int effectiveMenuRadius: Math.round(effectiveGeneralRadius * 0.75)
    readonly property int effectiveCardRadius: Math.round(effectiveGeneralRadius * 0.7)
    // Material Design 3 unified curvature scale (calibrated so Modern = 20px matches M3 Expressive defaults)
    readonly property int m3CardRadius: Math.min(36, Math.max(0, effectiveGeneralRadius))
    readonly property int m3ContainerRadius: Math.min(36, Math.round(effectiveGeneralRadius * 1.1))
    readonly property int m3ItemRadius: Math.min(28, Math.round(effectiveGeneralRadius * 0.7))
    readonly property int m3SegmentInnerRadius: Math.round(effectiveGeneralRadius * 0.2)
    readonly property int m3SegmentHorizontalInnerRadius: Math.round(effectiveGeneralRadius * 0.3)

    function m3PillRadius(minorDimension) {
        if (minorDimension <= 0 || effectiveGeneralRadius <= 0)
            return 0;
        var half = minorDimension / 2.0;
        if (effectiveGeneralRadius >= 20)
            return Math.round(half);
        return Math.round(half * (effectiveGeneralRadius / 20.0));
    }

    function m3ClampedCardRadius(minorDimension) {
        if (minorDimension <= 0 || m3CardRadius <= 0)
            return 0;
        return Math.min(Math.round(minorDimension / 2.0), m3CardRadius);
    }
    readonly property real effectiveBarRadiusRatio: (adapter.barFollowsGeneralRadius !== false)
        ? effectiveGeneralRadiusRatio
        : Math.max(0, Math.min(1, ((adapter.barCapsuleRadius !== undefined && adapter.barCapsuleRadius >= 0) ? adapter.barCapsuleRadius : 24) / 24.0))
    readonly property real effectiveBarWidgetCapsuleRatio: (adapter.barWidgetCapsuleFollowsBarRadius !== false)
        ? Math.pow(effectiveBarRadiusRatio, 0.72)
        : Math.max(0, Math.min(1, ((adapter.barWidgetCapsuleRadius !== undefined && adapter.barWidgetCapsuleRadius >= 0) ? adapter.barWidgetCapsuleRadius : 24) / 24.0))
    readonly property int effectiveBarCapsuleRadius: Math.round((effectiveBarThickness / 2.0) * effectiveBarRadiusRatio)
    readonly property int effectiveControlPanelRadius: Math.round(effectiveGeneralRadius * 0.9)
    readonly property string barPosition: (adapter.barPosition && adapter.barPosition !== "") ? adapter.barPosition : "top"
    readonly property bool isBarVertical: barPosition === "left" || barPosition === "right"
    readonly property bool dockEnabled: adapter.dockEnabled !== false
    readonly property string dockPosition: (adapter.dockPosition && adapter.dockPosition !== "") ? adapter.dockPosition : "bottom"
    readonly property bool isDockVertical: dockPosition === "left" || dockPosition === "right"
    readonly property string dockVisibilityMode: (adapter.dockVisibilityMode && adapter.dockVisibilityMode !== "") ? adapter.dockVisibilityMode : "dodge"
    readonly property string dockMonitorMode: (adapter.dockMonitorMode && adapter.dockMonitorMode !== "") ? adapter.dockMonitorMode : "primary"
    readonly property bool dockShowLauncher: adapter.dockShowLauncher === true
    readonly property bool dockMagnification: adapter.dockMagnification !== false
    readonly property string effectiveLauncherPosition: {
        var raw = (adapter.launcherPosition !== undefined && adapter.launcherPosition !== null)
            ? String(adapter.launcherPosition).trim().toLowerCase()
            : "bottom";
        if (raw === "" || raw === "default" || raw === "bar" || raw === "bottom")
            return "bottom";
        if (raw === "top" || raw === "left" || raw === "right")
            return raw;
        if (raw === "center" || raw === "centralizado" || raw === "zen" || raw === "zen mode")
            return "center";
        return "bottom";
    }
    readonly property string effectiveLauncherMode: {
        var rawMode = (adapter.launcherMode !== undefined && adapter.launcherMode !== null)
            ? String(adapter.launcherMode).trim().toLowerCase()
            : "";
        if (rawMode === "zen" || rawMode === "zen mode")
            return "zen";
        if (rawMode === "default")
            return "default";
        var rawPos = (adapter.launcherPosition !== undefined && adapter.launcherPosition !== null)
            ? String(adapter.launcherPosition).trim().toLowerCase()
            : "";
        if (rawPos === "zen" || rawPos === "zen mode")
            return "zen";
        return "default";
    }
    readonly property var desktopWidgets: toArray(adapter.desktopWidgets)
    readonly property bool desktopWidgetsSnap: adapter.desktopWidgetsSnap !== false
    readonly property real effectiveDockOpacity: (adapter.dockFollowsGeneralOpacity !== false)
        ? effectiveGeneralOpacity
        : ((adapter.dockOpacity !== undefined && adapter.dockOpacity >= 0) ? Math.max(0, Math.min(1, adapter.dockOpacity)) : 0.9)
    readonly property int effectiveDockRadius: (adapter.dockFollowsGeneralRadius !== false)
        ? m3ContainerRadius
        : ((adapter.dockRadius !== undefined && adapter.dockRadius >= 0) ? Math.min(36, Math.max(0, adapter.dockRadius)) : 22)
    readonly property bool isBarHorizontal: !isBarVertical
    readonly property int effectiveBarThickness: (adapter.barThickness !== undefined && adapter.barThickness > 0) ? adapter.barThickness : 36
    readonly property real barScale: effectiveBarThickness / 30
    readonly property real effectiveBarIconScale: (adapter.barIconScale !== undefined && adapter.barIconScale > 0) ? Math.max(0.6, Math.min(1.6, adapter.barIconScale)) : 1
    readonly property real barIconScale: effectiveBarIconScale
    readonly property int effectiveBarEdgeSpacing: (adapter.barEdgeSpacing !== undefined && adapter.barEdgeSpacing >= 0) ? adapter.barEdgeSpacing : 16
    readonly property int effectiveBarCapsulePadding: (adapter.barCapsulePadding !== undefined && adapter.barCapsulePadding >= 0) ? adapter.barCapsulePadding : 6
    readonly property int effectiveBarWidgetSpacing: (adapter.barWidgetSpacing !== undefined && adapter.barWidgetSpacing >= 0) ? adapter.barWidgetSpacing : 8
    readonly property int effectiveBarCapsuleWidgetSpacing: (adapter.barCapsuleWidgetSpacing !== undefined && adapter.barCapsuleWidgetSpacing >= 0) ? adapter.barCapsuleWidgetSpacing : 4
    readonly property bool effectiveBarWidgetHoverTextEnabled: (adapter.barWidgetHoverTextEnabled !== undefined) ? adapter.barWidgetHoverTextEnabled : true
    readonly property bool barWidgetHoverTextEnabled: effectiveBarWidgetHoverTextEnabled
    readonly property bool effectiveBarHoverMenusEnabled: (adapter.barHoverMenusEnabled !== undefined) ? adapter.barHoverMenusEnabled : false
    readonly property bool barHoverMenusEnabled: effectiveBarHoverMenusEnabled

    function barInnerRadius(minorDimension) {
        if (minorDimension <= 0 || effectiveBarWidgetCapsuleRatio <= 0)
            return 0;
        return Math.round((minorDimension / 2.0) * effectiveBarWidgetCapsuleRatio);
    }

    function scaledRadius(maxRadius) {
        if (maxRadius <= 0 || effectiveGeneralRadiusRatio <= 0)
            return 0;
        return Math.round(maxRadius * effectiveGeneralRadiusRatio);
    }

    function toArray(val) {
        if (!val)
            return [];
        if (Array.isArray(val))
            return val.slice();
        if (typeof val.length === "number") {
            var out = [];
            for (var i = 0; i < val.length; i++)
                out.push(val[i]);
            return out;
        }
        return [];
    }

    function toFileUrl(path) {
        if (!path)
            return "";

        var s = path.toString().trim();
        if (s.startsWith("file://")) {
            if (s.startsWith("file://~/")) {
                var h = Quickshell.env("HOME") || "";
                return "file://" + h + s.substring(8);
            }
            return s;
        }
        if (s.startsWith("~/")) {
            var home = Quickshell.env("HOME") || "";
            s = home + s.substring(1);
        }
        return "file://" + s;
    }

    function toLocalPath(path) {
        if (!path)
            return "";

        var s = path.toString().trim().replace(/^file:\/\//, "").replace(/^file:/, "");
        if (s.startsWith("~/")) {
            var home = Quickshell.env("HOME") || "";
            s = home + s.substring(1);
        }
        return s;
    }

    function applyEcoMode(enabled) {
        var isEnabled = (enabled !== undefined) ? (enabled === true) : (adapter.ecoMode === true);
        if (ecoGameModeProc.running)
            ecoGameModeProc.running = false;

        var cmd = isEnabled ? "if [ ! -f /tmp/gamemode_on ]; then bash ~/.config/hypr/scripts/gamemode.sh; fi" : "if [ -f /tmp/gamemode_on ]; then bash ~/.config/hypr/scripts/gamemode.sh; fi";
        ecoGameModeProc.command = ["bash", "-c", cmd];
        ecoGameModeProc.running = true;
    }

    function save() {
        if (saveDebounceTimer.running)
            saveDebounceTimer.stop();

        if (root.ready)
            file.writeAdapter();

    }

    function saveDebounced(delay) {
        if (delay !== undefined && delay > 0)
            saveDebounceTimer.interval = delay;
        else
            saveDebounceTimer.interval = 100;
        saveDebounceTimer.restart();
    }

    function applyWallpaper() {
        if (wallpaperService)
            wallpaperService.applyWallpaper();

    }

    function reload() {
        if (saveDebounceTimer.running)
            saveDebounceTimer.stop();

        root.reloading = true;
        file.reload();
        Qt.callLater(function() {
            root.reloading = false;
        });
    }

    Component.onCompleted: {
        if (!file.text())
            file.writeAdapter();

        Qt.callLater(function() {
            if (adapter.wallpaper) {
                wallpaperService.applyWallpaper();
                if (adapter.colorsAutoGenerate)
                    Colors.generateDynamicColors(adapter.wallpaper, adapter.isDarkMode, adapter.scheme);

            }
        });
    }

    WallpaperService {
        id: wallpaperService
    }

    FileView {
        id: file

        path: Quickshell.env("HOME") + "/.config/asura/config.json"
        watchChanges: true
        preload: true
        blockLoading: true
        onFileChanged: reload()
        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound)
                file.writeAdapter();
            else
                reload();
        }

        JsonAdapter {
            id: adapter

            property string barPosition: "top"
            property int barThickness: 36
            property real barIconScale: 1
            property int barMode: 1
            property bool exclusiveMode: true
            property bool autoHide: false
            property real opacity: 1
            property real generalOpacity: 0.85
            property bool barFollowsGeneralOpacity: true
            property bool blurEnabled: true
            property string blurStrength: "3"
            property bool barMeltEnabled: true
            property int barMeltRadius: 16
            property string barMeltStyle: "organic"
            property bool barLiquidPhysicsEnabled: true
            property real barLiquidIntensity: 0.06
            property bool barOrganicOutlineEnabled: true
            property real motionSpeed: 1.0
            property bool reduceMotion: false
            property int generalRadius: 20
            property bool barFollowsGeneralRadius: true
            property int barCapsuleRadius: 24
            property bool barWidgetCapsuleFollowsBarRadius: true
            property int barWidgetCapsuleRadius: 24
            property int barEdgeSpacing: 16
            property int barCapsulePadding: 6
            property int barWidgetSpacing: 8
            property int barCapsuleWidgetSpacing: 4
            property real widthS: 0.85
            property bool dockEnabled: true
            property string dockPosition: "bottom"
            property string dockVisibilityMode: "dodge"
            property string dockMonitorMode: "primary"
            property bool dockShowLauncher: false
            property string dockLauncherPosition: "start"
            property bool dockShowRunningUnpinned: true
            property bool dockMagnification: true
            property int dockIconSize: 44
            property int dockSpacing: 8
            property int dockEdgeMargin: 0
            property bool dockFollowsGeneralOpacity: true
            property real dockOpacity: 0.9
            property bool dockFollowsGeneralRadius: true
            property int dockRadius: 22
            property var dockPinnedApps: ["org.gnome.Nautilus", "kitty", "vivaldi-stable", "code"]
            property var desktopWidgets: []
            property bool desktopWidgetsSnap: true
            property string theme: "ocean"
            property string primarySlot: "base0D"
            property string launcherPosition: "bottom"
            property string launcherMode: "default"
            property var launcherHiddenApps: []
            property bool launcherCommandsNoPrefix: false
            property bool launcherCalculatorNoPrefix: false
            property bool launcherWebSearchNoPrefix: false
            property bool colorsAutoGenerate: true
            property bool isDarkMode: true
            property bool appThemingEnabled: true
            property var disabledTemplates: []
            property var defaultApps: ({
            })
            property string clockFormat: "time_calendar"
            property bool clock24h: false
            property bool weekStartsOnMonday: false
            property bool hardwareHidePercent: false
            property bool hardwareShowAbsolute: false
            property bool barWidgetHoverTextEnabled: true
            property bool barHoverMenusEnabled: false
            property bool barVisualizerEnabled: false
            property string barVisualizerType: "bars"
            property real barVisualizerHeight: 0.75
            property real barVisualizerOpacity: 0.45
            property string barVisualizerBarsOrigin: "bottom"
            property int barVisualizerDensity: 10
            property int barVisualizerGap: 2
            property int barVisualizerSmoothing: 2
            property string wallpaperFolder: "/Pictures/Wallpapers"
            property string wallpaper: (typeof Quickshell.shellPath === "function") ? Quickshell.shellPath("Assets/Wallpapers/spacex-orbit.jpg").toString().replace(/^file:\/\//, "") : (Quickshell.env("HOME") + "/.local/share/asura/Shell/quickshell/Assets/Wallpapers/spacex-orbit.jpg")
            property var favoriteWallpapers: []
            property var favoritePresets: []
            property string wallpaperAnimation: "wave"
            property real wallpaperAnimationDuration: 1
            property string scheme: "tonal-spot"
            property int pomodoroWork: 25
            property int pomodoroShortBreak: 5
            property int pomodoroLongBreak: 15
            property bool soundEffects: true
            property bool alertsPopups: true
            property string notificationSound: "message.oga"
            property int notificationTimeout: 4500
            property string notificationPosition: "top_right"
            property bool notificationPrivacy: false
            property bool ecoMode: false
            property bool nightLightEnabled: false
            property int nightLightTemp: 3500
            property bool nightLightScheduleEnabled: false
            property int nightLightStartHour: 19
            property int nightLightStartMinute: 0
            property int nightLightEndHour: 6
            property int nightLightEndMinute: 0
            property bool autoPowerSaverEnabled: false
            property int autoPowerSaverThreshold: 20
            property bool autoUpdate: true
            property int configVersion: 1
            property int workspacesCount: 3
            property bool workspacesShowNumbers: true
            property bool workspacesFollowBarRadius: true
            property string workspacesNumberStyle: "roman"
            property string recordingsFolder: "~/Videos/Recordings"
            property var customKeybinds: []

            onIsDarkModeChanged: {
                if (root.ready && adapter.colorsAutoGenerate && adapter.wallpaper)
                    Colors.generateDynamicColors(adapter.wallpaper, adapter.isDarkMode, adapter.scheme);

            }
            onSchemeChanged: {
                if (root.ready && adapter.colorsAutoGenerate && adapter.wallpaper)
                    Colors.generateDynamicColors(adapter.wallpaper, adapter.isDarkMode, adapter.scheme);

            }
            onThemeChanged: {
                if (root.ready && !root.reloading && adapter.theme && !adapter.colorsAutoGenerate)
                    Colors.loadPalette(adapter.theme);

            }
            onPrimarySlotChanged: {
                if (root.ready && adapter.primarySlot) {
                    if (typeof Colors !== "undefined" && Colors.primarySlot !== adapter.primarySlot)
                        Colors.setPrimarySlot(adapter.primarySlot);

                }
            }
            onWallpaperChanged: {
                if (root.ready && !root.reloading) {
                    if (adapter.colorsAutoGenerate && adapter.wallpaper)
                        Colors.generateDynamicColors(adapter.wallpaper, adapter.isDarkMode, adapter.scheme);

                    Qt.callLater(function() {
                        wallpaperService.applyWallpaper();
                    });
                }
            }
            onLauncherHiddenAppsChanged: {
            }
            onEcoModeChanged: {
                if (root.ready && !root.reloading)
                    root.applyEcoMode(adapter.ecoMode);

            }
        }

    }

    // Debounce timer for continuous inputs (sliders, position updates)
    Timer {
        id: saveDebounceTimer

        interval: 100
        repeat: false
        onTriggered: {
            if (root.ready)
                file.writeAdapter();

        }
    }

    Process {
        id: ecoGameModeProc

        running: false
        onExited: running = false
    }

}
