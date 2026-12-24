//@ pragma UseQApplication
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
//@ pragma DefaultEnv QS_DROP_EXPENSIVE_FONTS=1
//@ pragma DefaultEnv QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Animations
import qs.Asura
import qs.Components
import qs.Modules
import qs.Modules.Bar
import qs.Modules.Clipboard
import qs.Modules.DesktopWidgets
import qs.Modules.Dock
import qs.Modules.Launcher
import qs.Modules.LockScreen
import qs.Modules.OSD
import qs.Services

ShellRoot {
    id: root

    readonly property string desiredBarPosition: Config.barPosition
    property string barPosition: Config.barPosition
    readonly property bool verticalMode: barPosition === "left" || barPosition === "right"
    property real barRelocateProgress: 0.0
    property bool barRelocateActive: false
    property string barRelocateFrom: "top"
    property string barRelocateTo: "top"
    property string _pendingBarPosition: ""
    property bool _barPositionReady: false

    function _startBarRelocate(fromPos, toPos) {
        barRevealAnim.stop();
        barRelocateFrom = fromPos;
        barRelocateTo = toPos;
        barRelocateProgress = 1.0;
        barRelocateActive = true;
    }

    onDesiredBarPositionChanged: {
        if (!_barPositionReady || !Config.ready || Motion.reduce || desiredBarPosition === barPosition) {
            barRevealAnim.stop();
            barRelocateActive = false;
            _pendingBarPosition = "";
            barPosition = desiredBarPosition;
            barRelocateProgress = 0.0;
            return;
        }
        if (barRelocateActive) {
            _pendingBarPosition = desiredBarPosition;
            return;
        }
        _startBarRelocate(barPosition, desiredBarPosition);
    }

    NumberAnimation {
        id: barRevealAnim
        target: root
        property: "barRelocateProgress"
        to: 0.0
        duration: Motion.dur(120)
        easing.type: Easing.OutCubic
    }

    readonly property string desiredDockPosition: Config.dockPosition
    property string dockPosition: Config.dockPosition
    property real dockRelocateProgress: 0.0
    property bool dockRelocateActive: false
    property string dockRelocateFrom: "bottom"
    property string dockRelocateTo: "bottom"
    property string _pendingDockPosition: ""

    function _startDockRelocate(fromPos, toPos) {
        dockRevealAnim.stop();
        dockRelocateFrom = fromPos;
        dockRelocateTo = toPos;
        dockRelocateProgress = 1.0;
        dockRelocateActive = true;
    }

    onDesiredDockPositionChanged: {
        if (!_barPositionReady || !Config.ready || !Config.dockEnabled || Motion.reduce || desiredDockPosition === dockPosition) {
            dockRevealAnim.stop();
            dockRelocateActive = false;
            _pendingDockPosition = "";
            dockPosition = desiredDockPosition;
            dockRelocateProgress = 0.0;
            return;
        }
        if (dockRelocateActive) {
            _pendingDockPosition = desiredDockPosition;
            return;
        }
        _startDockRelocate(dockPosition, desiredDockPosition);
    }

    NumberAnimation {
        id: dockRevealAnim
        target: root
        property: "dockRelocateProgress"
        to: 0.0
        duration: Motion.dur(120)
        easing.type: Easing.OutCubic
    }
    property real opacity: Config.effectiveBarOpacity
    property real generalOpacity: Config.effectiveGeneralOpacity
    property real widthS: Config.cfg.widthS
    property int barMode: Config.cfg.barMode
    property bool exclusiveMode: Config.ready ? (Config.cfg && Config.cfg.exclusiveMode !== false) : ((Config.cfg && Config.cfg.exclusiveMode !== undefined) ? Config.cfg.exclusiveMode : true)
    property bool autoHide: Config.ready ? (Config.cfg && Config.cfg.autoHide === true) : ((Config.cfg && Config.cfg.autoHide !== undefined) ? Config.cfg.autoHide : false)
    property bool colorsAutoGenerate: Config.cfg.colorsAutoGenerate
    property color background: Colors.cfg.background
    property color surface: Colors.cfg.surface
    property color surfaceVariant: Colors.cfg.surfaceVariant
    property color surfaceContainer: Colors.cfg.surfaceContainer
    property color primary: Colors.cfg.primary
    property color on_primary: Colors.cfg.on_primary
    property color text: Colors.cfg.text
    property color textSecondary: Colors.cfg.textSecondary
    property color secondary: Colors.cfg.secondary
    property color tertiary: Colors.cfg.tertiary
    property color shadow: Colors.cfg.shadow
    property color success: Colors.cfg.success
    property color warning: Colors.cfg.warning
    property color error: Colors.cfg.error
    property alias backgroundColor: root.background
    property alias textColor: root.text
    readonly property string launcherPosition: Config.effectiveLauncherPosition
    readonly property bool isCenterLauncher: launcherPosition === "center"

    function _matchesTargetMonitor(monitorName, screenObj) {
        if (!screenObj)
            return false;
        var target = (monitorName && monitorName !== "") ? monitorName : MenuService.getFocusedMonitorName();
        if (target === "" && Quickshell.screens && Quickshell.screens.length > 0)
            target = Quickshell.screens[0].name;
        return screenObj.name === target;
    }

    Variants {
        model: Quickshell.screens

        DesktopWidgetsLayer {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        DesktopContextMenu {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        DiyChromeSurface {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: !root.verticalMode ? Quickshell.screens : []

        Bar {
            required property var modelData

            screen: modelData
            WlrLayershell.namespace: "asura-bar-" + modelData.name
            barPosition: root.barPosition
            relocateProgress: root.barRelocateProgress
            mode: root.barMode
            bgOpacity: root.opacity
            on_primary: root.on_primary
            primary: root.primary
            secondary: root.secondary
            widthStages: root.widthS
            exclusiveMode: root.exclusiveMode
            autoHide: root.autoHide
        }
    }

    Variants {
        model: root.verticalMode ? Quickshell.screens : []

        VerticalBar {
            required property var modelData

            screen: modelData
            WlrLayershell.namespace: "asura-bar-vertical-" + modelData.name
            barPosition: root.barPosition
            relocateProgress: root.barRelocateProgress
            mode: root.barMode
            bgOpacity: root.opacity
            on_primary: root.on_primary
            primary: root.primary
            secondary: root.secondary
            widthStages: root.widthS
            exclusiveMode: root.exclusiveMode
            autoHide: root.autoHide
        }
    }

    Variants {
        model: root.barRelocateActive ? Quickshell.screens : []

        BarLiquidRelocateTransition {
            required property var modelData
            readonly property bool isPrimaryRelocateScreen: Quickshell.screens.length === 0 || modelData === Quickshell.screens[0]

            screen: modelData
            fromEdge: root.barRelocateFrom
            toEdge: root.barRelocateTo
            barMode: root.barMode
            widthStages: root.widthS
            barOpacity: root.opacity

            onLanded: {
                if (isPrimaryRelocateScreen)
                    root.barPosition = root.barRelocateTo;
            }
            onHandoffReady: {
                if (isPrimaryRelocateScreen)
                    barRevealAnim.restart();
            }
            onFinished: {
                if (!isPrimaryRelocateScreen)
                    return;
                root.barRelocateActive = false;
                root.barRelocateProgress = 0.0;
                if (root._pendingBarPosition !== "" && root._pendingBarPosition !== root.barPosition) {
                    var nextPos = root._pendingBarPosition;
                    root._pendingBarPosition = "";
                    root._startBarRelocate(root.barPosition, nextPos);
                }
            }
        }
    }

    Variants {
        model: Config.dockEnabled ? Quickshell.screens : []

        AppDock {
            required property var modelData
            screen: modelData
            dockPosition: root.dockPosition
            relocateProgress: root.dockRelocateProgress
        }
    }

    Variants {
        model: (Config.dockEnabled && root.dockRelocateActive) ? Quickshell.screens : []

        DockLiquidRelocateTransition {
            required property var modelData
            readonly property bool isPrimaryRelocateScreen: Quickshell.screens.length === 0 || modelData === Quickshell.screens[0]

            screen: modelData
            fromEdge: root.dockRelocateFrom
            toEdge: root.dockRelocateTo

            onLanded: {
                if (isPrimaryRelocateScreen)
                    root.dockPosition = root.dockRelocateTo;
            }
            onHandoffReady: {
                if (isPrimaryRelocateScreen)
                    dockRevealAnim.restart();
            }
            onFinished: {
                if (!isPrimaryRelocateScreen)
                    return;
                root.dockRelocateActive = false;
                root.dockRelocateProgress = 0.0;
                if (root._pendingDockPosition !== "" && root._pendingDockPosition !== root.dockPosition) {
                    var nextPos = root._pendingDockPosition;
                    root._pendingDockPosition = "";
                    root._startDockRelocate(root.dockPosition, nextPos);
                }
            }
        }
    }

    VolumeOSD {
        verticalMode: root.verticalMode
        background: root.background
        color1: root.primary
        color2: root.warning
    }

    BrightnessOSD {
        verticalMode: root.verticalMode
        background: root.background
        color1: root.primary
        color2: root.warning
    }

    Variants {
        model: Quickshell.screens

        NotificationToast {
            required property var modelData

            screen: modelData
            primary: root.primary
            secondary: root.secondary
            background: root.background
            surfaceContainer: root.surfaceContainer
            on_primary: root.on_primary
            text: root.text
            onNotificationClicked: {
                MenuService.toggleControlPanelRequested(modelData.name);
            }
        }

    }

    TimerTransitionPopup {
        id: timerTransitionPopup

        primary: root.primary
        background: root.background
        text: root.text
    }

    Connections {
        function onStateTransitionOccurred(icon, message) {
            timerTransitionPopup.show(icon, message);
        }

        target: TimerService
    }

    Loader {
        id: switcherLoader
        property bool keepLoaded: false
        property string pendingAction: ""
        active: keepLoaded
        onLoaded: {
            if (!item)
                return;
            var act = pendingAction;
            pendingAction = "";
            if (act === "open") item.openSwitcher();
            else if (act === "next") item.next();
            else if (act === "prev") item.prev();
        }
        sourceComponent: Component {
            WindowSwitcher {
                primary: root.primary
                secondary: root.secondary
                background: root.background
                surfaceContainer: root.surfaceContainer
                on_primary: root.on_primary
                text: root.text
                onIsOpenChanged: {
                    if (!isOpen && !closingAnimActive)
                        switcherLoader.keepLoaded = false;
                }
                onClosingAnimActiveChanged: {
                    if (!isOpen && !closingAnimActive)
                        switcherLoader.keepLoaded = false;
                }
            }
        }
    }

    IpcHandler {
        target: "switcher"

        function toggle() {
            if (switcherLoader.item) {
                if (switcherLoader.item.isOpen) switcherLoader.item.next();
                else switcherLoader.item.openSwitcher();
            } else {
                switcherLoader.pendingAction = "open";
                switcherLoader.keepLoaded = true;
            }
        }
        function open() {
            if (switcherLoader.item) {
                switcherLoader.item.openSwitcher();
            } else {
                switcherLoader.pendingAction = "open";
                switcherLoader.keepLoaded = true;
            }
        }
        function close() {
            if (switcherLoader.item)
                switcherLoader.item.isOpen = false;
        }
        function next() {
            if (switcherLoader.item) {
                switcherLoader.item.next();
            } else {
                switcherLoader.pendingAction = "next";
                switcherLoader.keepLoaded = true;
            }
        }
        function prev() {
            if (switcherLoader.item) {
                switcherLoader.item.prev();
            } else {
                switcherLoader.pendingAction = "prev";
                switcherLoader.keepLoaded = true;
            }
        }
        function select() {
            if (switcherLoader.item && switcherLoader.item.isOpen)
                switcherLoader.item.focusCurrent();
        }
    }

    Loader {
        id: shortcutsLoader
        property bool keepLoaded: false
        property string pendingMethod: ""
        property string pendingMonitor: ""
        active: keepLoaded
        onLoaded: {
            if (!item)
                return;
            var m = pendingMethod;
            var mon = pendingMonitor;
            pendingMethod = "";
            pendingMonitor = "";
            if (m === "toggle") item.toggle(mon);
            else if (m === "open") item.open(mon);
        }
        sourceComponent: Component {
            ShortcutsOSD {
                onIsOpenChanged: {
                    if (!isOpen && animProgress <= 0.001)
                        shortcutsLoader.keepLoaded = false;
                }
                onAnimProgressChanged: {
                    if (!isOpen && animProgress <= 0.001)
                        shortcutsLoader.keepLoaded = false;
                }
            }
        }
    }

    Connections {
        target: MenuService

        function onToggleShortcutsOverlayRequested(monitorName) {
            if (!shortcutsLoader.item) {
                shortcutsLoader.pendingMethod = "toggle";
                shortcutsLoader.pendingMonitor = monitorName || "";
                shortcutsLoader.keepLoaded = true;
            }
        }

        function onOpenShortcutsOverlayRequested(monitorName) {
            if (!shortcutsLoader.item) {
                shortcutsLoader.pendingMethod = "open";
                shortcutsLoader.pendingMonitor = monitorName || "";
                shortcutsLoader.keepLoaded = true;
            }
        }
    }

    Loader {
        id: settingsWindowLoader
        active: SettingsService.isOpen
        asynchronous: true
        sourceComponent: Component {
            SettingsWindow {
                primary: root.primary
                secondary: root.secondary
                background: root.background
                surfaceContainer: root.surfaceContainer
                on_primary: root.on_primary
                text: root.text
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: settingsTransitionLoader
            required property var modelData
            active: SettingsService.transitionMode !== ""
                && root._matchesTargetMonitor(SettingsService.transitionMonitor, modelData)
            sourceComponent: Component {
                SettingsLiquidTransition {
                    screen: settingsTransitionLoader.modelData
                    mode: SettingsService.transitionMode
                    onHandoffReady: SettingsService.notifyLiquidHandoffReady()
                    onCloseTakeoverReady: SettingsService.notifyCloseTakeoverReady()
                    onFinished: SettingsService.finishLiquidTransition()
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: lockScreenLoader
            required property var modelData
            property bool holdAlive: false
            active: LockScreenService.isLocked || holdAlive
            onLoaded: {
                if (item)
                    holdAlive = Qt.binding(function() { return Boolean(item && item.isUnlocking); });
            }
            sourceComponent: Component {
                LockScreen {
                    screen: lockScreenLoader.modelData
                }
            }
        }
    }

    IpcHandler {
        function lock() {
            LockScreenService.lock();
        }

        function toggle() {
            LockScreenService.toggle();
        }

        target: "lock"
    }

    Loader {
        id: clipboardLoader
        property bool keepLoaded: false
        property bool pendingOpen: false
        active: keepLoaded
        onLoaded: {
            if (item && pendingOpen) {
                pendingOpen = false;
                item.isOpen = true;
            }
        }
        sourceComponent: Component {
            ClipboardPanel {
                onIsOpenChanged: {
                    if (!isOpen)
                        clipboardLoader.keepLoaded = false;
                }
            }
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle() {
            if (clipboardLoader.item) {
                clipboardLoader.item.isOpen = !clipboardLoader.item.isOpen;
            } else {
                clipboardLoader.pendingOpen = true;
                clipboardLoader.keepLoaded = true;
            }
        }

        function open() {
            if (clipboardLoader.item) {
                clipboardLoader.item.isOpen = true;
            } else {
                clipboardLoader.pendingOpen = true;
                clipboardLoader.keepLoaded = true;
            }
        }

        function close() {
            if (clipboardLoader.item)
                clipboardLoader.item.isOpen = false;
        }
    }

    Variants {
        model: Quickshell.screens

        Loader {
            id: edgeLauncherLoader
            required property var modelData
            property bool holdAlive: false
            readonly property bool wantStandalone: AppLauncherState.launcherVisible
                && AppLauncherState.activeHostType === "standalone"
                && AppLauncherState.activeScreenName === modelData.name

            active: wantStandalone || holdAlive
            onLoaded: {
                if (item) {
                    holdAlive = Qt.binding(function() { return Boolean(item && item.showing); });
                }
            }
            sourceComponent: Component {
                EdgeLauncherWindow {
                    screen: edgeLauncherLoader.modelData
                }
            }
        }
    }

    Variants {
        model: root.isCenterLauncher ? Quickshell.screens : []

        Loader {
            id: centerLauncherLoader
            required property var modelData
            property bool keepLoaded: false
            property string pendingView: ""
            active: root.isCenterLauncher && keepLoaded
            onLoaded: {
                if (item && pendingView !== "") {
                    item.currentView = pendingView;
                    pendingView = "";
                    item.open();
                }
            }
            sourceComponent: Component {
                CenterLauncher {
                    screen: centerLauncherLoader.modelData
                    onIsOpenChanged: {
                        if (!isOpen)
                            centerLauncherLoader.keepLoaded = false;
                    }
                }
            }

            Connections {
                target: MenuService
                function onToggleLauncherRequested(monitorName) {
                    if (!centerLauncherLoader.item && root._matchesTargetMonitor(monitorName, centerLauncherLoader.modelData)) {
                        centerLauncherLoader.pendingView = "launcher";
                        centerLauncherLoader.keepLoaded = true;
                    }
                }
                function onOpenLauncherRequested(monitorName) {
                    if (!centerLauncherLoader.item && root._matchesTargetMonitor(monitorName, centerLauncherLoader.modelData)) {
                        centerLauncherLoader.pendingView = "launcher";
                        centerLauncherLoader.keepLoaded = true;
                    }
                }
                function onToggleWallpaperRequested(monitorName) {
                    if (!centerLauncherLoader.item && root._matchesTargetMonitor(monitorName, centerLauncherLoader.modelData)) {
                        centerLauncherLoader.pendingView = "wallpaper";
                        centerLauncherLoader.keepLoaded = true;
                    }
                }
                function onTogglePresetsRequested(monitorName) {
                    if (!centerLauncherLoader.item && root._matchesTargetMonitor(monitorName, centerLauncherLoader.modelData)) {
                        centerLauncherLoader.pendingView = "presets";
                        centerLauncherLoader.keepLoaded = true;
                    }
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        ScreenCorners {
            required property var modelData

            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        UpdateOverlay {
            required property var modelData

            screen: modelData
            isPrimaryMonitor: root._matchesTargetMonitor(UpdateService.targetMonitor, modelData)
        }
    }

    Variants {
        model: Quickshell.screens

        ThemeTransitionOverlay {
            required property var modelData
            required property int index

            screen: modelData
            isPrimaryMonitor: index === 0
        }
    }

    IpcHandler {
        target: "theme"

        function preview() {
            PresetService.previewThemeTransition();
        }
    }

    IpcHandler {
        target: "updater"

        function preview() {
            UpdateService.previewUpdateScreen();
        }

        function dismiss() {
            UpdateService.dismissOverlay();
        }
    }

    Component.onCompleted: {
        barPosition = Config.barPosition;
        dockPosition = Config.dockPosition;
        _barPositionReady = true;
        BlurService.applyBlur(Config.cfg.blurEnabled !== false, Config.effectiveBlurStrength);
    }
}

