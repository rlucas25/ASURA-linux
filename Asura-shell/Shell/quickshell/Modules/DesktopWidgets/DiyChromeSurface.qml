import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Asura
import qs.Services
import "EditModeMath.js" as EditMath
import "WidgetSnapMath.js" as SnapMath
import "Widgets/ClockWidgetConfig.js" as ClockConfig

// Transparent WlrLayer.Overlay chrome for unified DIY Mode:
// ONLY the floating top toolbar pill, active contextual inspector (+ config popover),
// wide dynamic bottom tray (Widgets / Bar Applets / Dock Apps), and active per-widget
// right-click menu are included in `mask: Region`.
// All clicks inside the shrunk desktop card pass straight through to the REAL
// DesktopWidgetsLayer, REAL Bar/VerticalBar, and REAL AppDock underneath!
PanelWindow {
    id: chromeWin

    readonly property string screenName: screen ? screen.name : ""
    readonly property bool isEditMonitor: (DesktopWidgetService.diyMonitorName === "" && screenName !== "")
        || (DesktopWidgetService.diyMonitorName === screenName)
    readonly property real progress: isEditMonitor ? DesktopWidgetService.editProgress : 0.0
    readonly property bool isOpen: isEditMonitor && (DesktopWidgetService.diyModeActive || progress > 0.001)
    readonly property bool widgetMenuHere: DesktopWidgetService.widgetMenuOpen
        && (DesktopWidgetService.widgetMenuScreen === "" || DesktopWidgetService.widgetMenuScreen === screenName)
    readonly property bool hasDockHere: DockService.shouldShowOnScreen(screenName)
    readonly property string focusTarget: DesktopWidgetService.diyFocusTarget

    readonly property real monW: width > 0 ? width : (screen ? screen.width : 1920)
    readonly property real monH: height > 0 ? height : (screen ? screen.height : 1080)

    readonly property var viewport: {
        var _bp = Config.barPosition;
        var _bt = Config.effectiveBarThickness;
        var _dp = Config.dockPosition;
        var _de = Config.dockEnabled;
        return DesktopWidgetService.viewportFor(screenName, monW, monH);
    }
    readonly property var cardGeom: EditMath.cardRect(viewport, progress, monW, monH)
    readonly property var areaGeom: EditMath.areaRect(viewport, progress, monW, monH)
    readonly property real activeScale: EditMath.atProgress(viewport, progress).scale

    readonly property var screenWidgets: {
        var _rev = DesktopWidgetService.dataRevision;
        return DesktopWidgetService.widgetsForScreen(screenName);
    }

    // Search & quick filter states for Bar Applets & Dock Apps trays
    property string appletSearchText: ""
    property string appletFilterMode: "all" // "all" | "available" | "active"
    property string appSearchText: ""
    property string appFilterMode: "all" // "all" | "open" | "pinned"

    // Reset search text, filter chips & focus when switching modes or leaving DIY
    onFocusTargetChanged: {
        appletSearchText = "";
        appletFilterMode = "all";
        appSearchText = "";
        appFilterMode = "all";
        DesktopWidgetService.chromeSearchFocused = false;
        if (appletSearchInput.activeFocus) appletSearchInput.focus = false;
        if (appSearchInput.activeFocus) appSearchInput.focus = false;
        if (focusTarget === "dock" && typeof GtkThemeService !== "undefined") {
            var entries = (DesktopEntries && DesktopEntries.applications && DesktopEntries.applications.values)
                ? DesktopEntries.applications.values : [];
            var iconNames = [];
            for (var i = 0; i < entries.length; i++) {
                if (entries[i] && !entries[i].noDisplay && entries[i].icon)
                    iconNames.push(String(entries[i].icon));
            }
            if (iconNames.length > 0)
                GtkThemeService.resolveIcons(iconNames);
        }
    }
    onIsOpenChanged: {
        if (!isOpen) {
            appletSearchText = "";
            appletFilterMode = "all";
            appSearchText = "";
            appFilterMode = "all";
            DesktopWidgetService.chromeSearchFocused = false;
        }
    }

    readonly property var filteredBarApplets: {
        var _l = BarAppletService.leftApplets;
        var _c = BarAppletService.centerApplets;
        var _r = BarAppletService.rightApplets;
        var q = String(appletSearchText || "").trim().toLowerCase();
        var fm = appletFilterMode;
        var all = BarAppletService.availableApplets || [];
        var out = [];
        for (var i = 0; i < all.length; i++) {
            var a = all[i];
            if (!a) continue;
            var onBar = _isAppletOnBar(a.type);
            if (fm === "available" && onBar)
                continue;
            if (fm === "active" && !onBar)
                continue;
            if (q !== "") {
                var hay = (String(a.name || "") + " " + String(a.type || "") + " " + String(a.description || "")).toLowerCase();
                if (hay.indexOf(q) === -1)
                    continue;
            }
            out.push(a);
        }
        return out;
    }

    readonly property var filteredDockApps: {
        var _p = DockService.pinnedItems;
        var _u = DockService.runningUnpinnedItems;
        var _cfgPins = Config.cfg ? Config.cfg.dockPinnedApps : [];
        var q = String(appSearchText || "").trim().toLowerCase();
        var fm = appFilterMode;
        var entries = (DesktopEntries && DesktopEntries.applications && DesktopEntries.applications.values)
            ? DesktopEntries.applications.values : [];
        var runningMap = {};
        for (var r = 0; r < _u.length; r++) {
            if (_u[r] && _u[r].key)
                runningMap[_u[r].key] = true;
        }
        for (var rp = 0; rp < _p.length; rp++) {
            if (_p[rp] && _p[rp].isRunning && _p[rp].key)
                runningMap[_p[rp].key] = true;
        }
        var seen = {};
        var list = [];
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i];
            if (!e || e.noDisplay || !e.id)
                continue;
            var cleanId = String(e.id).replace(/\.desktop$/i, "");
            var key = DockService._normId(cleanId);
            if (!key || seen[key])
                continue;
            seen[key] = true;
            var name = String(e.name || cleanId);
            var pinned = DockService.isPinned(cleanId);
            var running = Boolean(runningMap[key]);
            if (fm === "open" && !running)
                continue;
            if (fm === "pinned" && !pinned)
                continue;
            if (q !== "") {
                var hay = (name + " " + cleanId + " " + String(e.genericName || "")).toLowerCase();
                if (hay.indexOf(q) === -1)
                    continue;
            }
            list.push({
                "appId": cleanId,
                "key": key,
                "name": name,
                "icon": String(e.icon || IconService.getAppIcon(cleanId, name)),
                "pinned": pinned,
                "running": running
            });
        }
        list.sort(function(a, b) {
            if (a.running !== b.running) return a.running ? -1 : 1;
            if (a.pinned !== b.pinned) return a.pinned ? -1 : 1;
            return a.name.localeCompare(b.name);
        });
        return list;
    }

    // Bottom tray state: auto-shows live style previews for any multi-style desktop widget
    property bool forceWidgetCatalog: false
    readonly property var selectedDesktopWidget: {
        var _rev = DesktopWidgetService.dataRevision;
        return DesktopWidgetService.getWidgetById(DesktopWidgetService.selectedWidgetId);
    }
    readonly property var selectedWidgetMeta: selectedDesktopWidget ? DesktopWidgetService.getWidgetMeta(selectedDesktopWidget.type) : null
    readonly property bool selectedHasStyles: Boolean(selectedWidgetMeta && selectedWidgetMeta.styles && selectedWidgetMeta.styles.length > 0)
    readonly property bool showingStyleGallery: focusTarget === "desktop" && selectedHasStyles && !forceWidgetCatalog
    readonly property var selectedNormalizedOpts: selectedDesktopWidget
        ? DesktopWidgetService.getNormalizedOptions(selectedDesktopWidget.type, selectedDesktopWidget.mode, selectedDesktopWidget.options)
        : ({})

    function _previewOptionsForStyle(styleId) {
        var src = chromeWin.selectedNormalizedOpts || {};
        var out = {};
        var keys = Object.keys(src);
        for (var i = 0; i < keys.length; i++) out[keys[i]] = src[keys[i]];
        out.style = styleId;
        out.showBackground = false;
        return out;
    }

    Connections {
        target: DesktopWidgetService
        function onSelectedWidgetIdChanged() {
            chromeWin.forceWidgetCatalog = false;
        }
    }

    // Bottom tray drag-and-drop state (shared cleanly across Widgets, Bar Applets, and Dock Apps)
    property bool trayDragging: false
    property string trayDragKind: "" // "widget" | "applet" | "app"
    property var trayDragMeta: null
    property real trayGhostX: 0
    property real trayGhostY: 0
    property bool trayDropOverCard: false

    visible: isOpen
    color: "transparent"
    WlrLayershell.namespace: "asura-edit-chrome-" + screenName
    WlrLayershell.layer: WlrLayer.Overlay
    // Only grab keyboard focus while a tray search field is actively focused;
    // otherwise DesktopWidgetsLayer owns Esc, Ctrl+Z, Delete, arrows, and Ctrl-snap bypass.
    WlrLayershell.keyboardFocus: DesktopWidgetService.chromeSearchFocused
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Surgical input mask: ONLY chrome controls accept clicks; the shrunk card (Desktop + Bar + Dock) stays 100% live!
    mask: Region {
        item: toolbarPill
        Region {
            item: trayPanel
        }
        Region {
            item: inspectorMaskTarget
        }
        Region {
            item: barConfigMaskTarget
        }
        Region {
            item: dockAppMiniBarMaskTarget
        }
        Region {
            item: widgetMenuCloser
        }
    }

    function _otherWidgets() {
        var out = [];
        var list = screenWidgets || [];
        for (var i = 0; i < list.length; i++) {
            var w = list[i];
            if (!w) continue;
            out.push({
                "cx": Number(w.x) * monW,
                "cy": Number(w.y) * monH
            });
        }
        return out;
    }

    function _appletZoneForScreenPoint(sx, sy) {
        var canvasPt = EditMath.canvasPointFromScreen(viewport, progress, sx, sy);
        if (Config.isBarVertical) {
            var ry = canvasPt.y / Math.max(1, monH);
            return ry < 0.34 ? "left" : (ry > 0.66 ? "right" : "center");
        }
        var rx = canvasPt.x / Math.max(1, monW);
        return rx < 0.34 ? "left" : (rx > 0.66 ? "right" : "center");
    }

    function _isAppletOnBar(appletType) {
        var norm = BarAppletService.normalizeType(appletType);
        var all = [].concat(BarAppletService.leftApplets || [], BarAppletService.centerApplets || [], BarAppletService.rightApplets || []);
        for (var i = 0; i < all.length; i++) {
            if (all[i] && BarAppletService.normalizeType(all[i].type) === norm)
                return true;
        }
        return false;
    }

    Item {
        id: chromeRoot
        anchors.fill: parent
        opacity: Math.max(0, Math.min(1, chromeWin.progress))

        // Full-screen closer active ONLY while a widget's right-click menu is open
        Item {
            id: widgetMenuCloser
            x: 0
            y: 0
            width: chromeWin.widgetMenuHere ? parent.width : 0
            height: chromeWin.widgetMenuHere ? parent.height : 0
            z: 90

            MouseArea {
                anchors.fill: parent
                enabled: chromeWin.widgetMenuHere
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: DesktopWidgetService.closeWidgetMenu()
            }
        }

        // Per-widget right-click menu card (no anchors.fill so Loader never stretches the card to fullscreen!)
        Loader {
            id: widgetMenuLoader
            z: 95
            active: chromeWin.widgetMenuHere
            sourceComponent: EditWidgetContextMenu {
                widgetId: DesktopWidgetService.widgetMenuId
                surfaceWidth: chromeWin.monW
                surfaceHeight: chromeWin.monH
                anchorX: DesktopWidgetService.widgetMenuX
                anchorY: DesktopWidgetService.widgetMenuY
                onDismissed: DesktopWidgetService.closeWidgetMenu()
            }
        }

        // =====================================================================
        // 1. FLOATING M3 TOP PILL TOOLBAR (with Desktop | Bar | Dock switcher)
        // =====================================================================
        Rectangle {
            id: toolbarPill

            readonly property real pillW: Math.min(Math.max(360, chromeWin.areaGeom.width - 24), toolbarRow.implicitWidth + 18)
            readonly property real pillH: 46
            readonly property real topLimit: chromeWin.areaGeom.y + 8
            readonly property real idealY: chromeWin.cardGeom.y - pillH - 10

            width: pillW
            height: pillH
            x: Math.round(Math.max(chromeWin.areaGeom.x + 12,
                Math.min(chromeWin.areaGeom.x + chromeWin.areaGeom.width - pillW - 12,
                    chromeWin.cardGeom.x + (chromeWin.cardGeom.width - pillW) * 0.5)))
            y: Math.round(Math.max(topLimit, idealY))
            radius: Config.m3PillRadius(height)
            color: Qt.alpha(Colors.m3SurfaceContainer, 0.97)
            z: 50

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                anchors.topMargin: -1
                anchors.bottomMargin: -5
                radius: parent.radius + 3
                color: Qt.rgba(0, 0, 0, 0.30)
                z: -1
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            RowLayout {
                id: toolbarRow
                anchors.centerIn: parent
                spacing: 8

                // Mode mark + title
                RowLayout {
                    spacing: 7
                    Layout.leftMargin: 2

                    Rectangle {
                        implicitWidth: 30
                        implicitHeight: 30
                        radius: 15
                        color: Colors.m3SecondaryContainer

                        Text {
                            anchors.centerIn: parent
                            text: "dashboard_customize"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 17
                            color: Colors.m3OnSecondaryContainer
                        }
                    }

                    Text {
                        text: qsTr("DIY Mode")
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Colors.cfg.textBright
                    }
                }

                Rectangle {
                    implicitWidth: 1
                    implicitHeight: 20
                    color: Qt.alpha(Colors.cfg.textBright, 0.12)
                }

                // Target Switcher: Desktop | Bar | Dock
                Rectangle {
                    implicitWidth: targetSegRow.implicitWidth + 6
                    implicitHeight: 34
                    radius: Config.m3PillRadius(implicitHeight)
                    color: Colors.m3SurfaceContainerHigh

                    Row {
                        id: targetSegRow
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: chromeWin.hasDockHere
                                ? [
                                    { "id": "desktop", "label": qsTr("Desktop"), "icon": "widgets" },
                                    { "id": "bar", "label": qsTr("Bar"), "icon": "toolbar" },
                                    { "id": "dock", "label": qsTr("Dock"), "icon": "dock_to_bottom" }
                                ]
                                : [
                                    { "id": "desktop", "label": qsTr("Desktop"), "icon": "widgets" },
                                    { "id": "bar", "label": qsTr("Bar"), "icon": "toolbar" }
                                ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: chromeWin.focusTarget === modelData.id
                                implicitWidth: tgtItemRow.implicitWidth + 16
                                height: 28
                                width: implicitWidth
                                radius: Config.m3PillRadius(height)
                                color: active
                                    ? Colors.m3SecondaryContainer
                                    : (tgtMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.12) : "transparent")

                                Behavior on color { ColorAnimation { duration: 110 } }

                                Row {
                                    id: tgtItemRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        color: active
                                            ? Colors.m3OnSecondaryContainer
                                            : (tgtMa.containsMouse ? Colors.cfg.textBright : Qt.alpha(Colors.cfg.textBright, 0.80))
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        font.weight: active ? Font.Bold : Font.Medium
                                        color: active
                                            ? Colors.m3OnSecondaryContainer
                                            : (tgtMa.containsMouse ? Colors.cfg.textBright : Qt.alpha(Colors.cfg.textBright, 0.82))
                                    }
                                }

                                MouseArea {
                                    id: tgtMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.id === "desktop") DesktopWidgetService.focusDesktop();
                                        else if (modelData.id === "bar") DesktopWidgetService.focusBar();
                                        else if (modelData.id === "dock") DesktopWidgetService.focusDock();
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 1
                    implicitHeight: 20
                    color: Qt.alpha(Colors.cfg.textBright, 0.12)
                }

                // Snap & Dot Lattice Grid toggle button (Desktop mode only)
                Rectangle {
                    id: snapBtn
                    visible: chromeWin.focusTarget === "desktop"
                    implicitWidth: snapBtnRow.implicitWidth + 16
                    implicitHeight: 34
                    radius: Config.m3PillRadius(implicitHeight)
                    color: DesktopWidgetService.snapEnabled
                        ? Colors.m3SecondaryContainer
                        : (snapMa.containsMouse ? Colors.m3SurfaceContainerHigh : "transparent")

                    Behavior on color { ColorAnimation { duration: 110 } }

                    RowLayout {
                        id: snapBtnRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: DesktopWidgetService.snapEnabled ? "grid_guides" : "grid_off"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            color: DesktopWidgetService.snapEnabled ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        Text {
                            text: qsTr("Snap")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: DesktopWidgetService.snapEnabled ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                    }

                    MouseArea {
                        id: snapMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DesktopWidgetService.toggleSnapEnabled()
                    }
                }

                // Undo / Redo pill group
                Rectangle {
                    implicitWidth: histRow.implicitWidth + 6
                    implicitHeight: 34
                    radius: Config.m3PillRadius(implicitHeight)
                    color: Colors.m3SurfaceContainerHigh

                    Row {
                        id: histRow
                        anchors.centerIn: parent
                        spacing: 2

                        Rectangle {
                            width: 30
                            height: 28
                            radius: Config.m3PillRadius(height)
                            color: (DesktopWidgetService.canUndo && undoMa.containsMouse)
                                ? Colors.m3SecondaryContainer
                                : "transparent"
                            opacity: DesktopWidgetService.canUndo ? 1.0 : 0.36

                            Text {
                                anchors.centerIn: parent
                                text: "undo"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 17
                                color: (DesktopWidgetService.canUndo && undoMa.containsMouse)
                                    ? Colors.m3OnSecondaryContainer
                                    : Colors.cfg.textBright
                            }

                            MouseArea {
                                id: undoMa
                                anchors.fill: parent
                                enabled: DesktopWidgetService.canUndo
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DesktopWidgetService.undo()
                            }
                        }

                        Rectangle {
                            width: 30
                            height: 28
                            radius: Config.m3PillRadius(height)
                            color: (DesktopWidgetService.canRedo && redoMa.containsMouse)
                                ? Colors.m3SecondaryContainer
                                : "transparent"
                            opacity: DesktopWidgetService.canRedo ? 1.0 : 0.36

                            Text {
                                anchors.centerIn: parent
                                text: "redo"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 17
                                color: (DesktopWidgetService.canRedo && redoMa.containsMouse)
                                    ? Colors.m3OnSecondaryContainer
                                    : Colors.cfg.textBright
                            }

                            MouseArea {
                                id: redoMa
                                anchors.fill: parent
                                enabled: DesktopWidgetService.canRedo
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DesktopWidgetService.redo()
                            }
                        }
                    }
                }

                // Primary filled Done pill button
                Rectangle {
                    id: doneBtn
                    implicitWidth: doneRow.implicitWidth + 22
                    implicitHeight: 34
                    radius: Config.m3PillRadius(implicitHeight)
                    color: doneMa.containsMouse
                        ? Qt.lighter(Colors.cfg.primary, 1.08)
                        : Colors.cfg.primary

                    Behavior on color { ColorAnimation { duration: 110 } }

                    RowLayout {
                        id: doneRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: "check"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 17
                            color: Colors.cfg.on_primary
                        }

                        Text {
                            text: qsTr("Done")
                            font.family: "Google Sans"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: Colors.cfg.on_primary
                        }
                    }

                    MouseArea {
                        id: doneMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DesktopWidgetService.exitDiyMode()
                    }
                }
            }
        }

        // =====================================================================
        // 2. FLOATING CONTEXTUAL INSPECTOR SLOT (Widget / Bar+Applet / Dock+App)
        // =====================================================================
        readonly property var activeInspectorItem: {
            if (chromeWin.focusTarget === "bar") return barInspector;
            if (chromeWin.focusTarget === "dock") return dockInspector;
            return widgetInspector.visible ? widgetInspector : null;
        }

        Item {
            id: inspectorMaskTarget
            x: chromeRoot.activeInspectorItem ? chromeRoot.activeInspectorItem.x : 0
            y: chromeRoot.activeInspectorItem ? chromeRoot.activeInspectorItem.y : 0
            width: (chromeRoot.activeInspectorItem && chromeRoot.activeInspectorItem.visible) ? chromeRoot.activeInspectorItem.width : 0
            height: (chromeRoot.activeInspectorItem && chromeRoot.activeInspectorItem.visible) ? chromeRoot.activeInspectorItem.height : 0
            z: 55
        }

        Item {
            id: barConfigMaskTarget
            readonly property bool popOpen: barInspector.showConfigPopover
            x: popOpen ? (barInspector.x + barInspector.configCard.x) : 0
            y: popOpen ? (barInspector.y + barInspector.configCard.y) : 0
            width: popOpen ? barInspector.configCard.width : 0
            height: popOpen ? barInspector.configCard.height : 0
            z: 55
        }

        Item {
            id: dockAppMiniBarMaskTarget
            x: dockAppMiniBar.visible ? dockAppMiniBar.x : 0
            y: dockAppMiniBar.visible ? dockAppMiniBar.y : 0
            width: dockAppMiniBar.visible ? dockAppMiniBar.width : 0
            height: dockAppMiniBar.visible ? dockAppMiniBar.height : 0
            z: 55
        }

        DockAppMiniBar {
            id: dockAppMiniBar
            cardGeom: chromeWin.cardGeom
            z: 65
        }

        WidgetInspectorBar {
            id: widgetInspector
            visible: chromeWin.focusTarget === "desktop" && hasSelection
            styleGalleryActive: chromeWin.showingStyleGallery
            onStyleGalleryToggled: chromeWin.forceWidgetCatalog = !chromeWin.forceWidgetCatalog
            x: Math.round(Math.max(chromeWin.areaGeom.x + 12,
                Math.min(chromeWin.areaGeom.x + chromeWin.areaGeom.width - width - 12,
                    chromeWin.cardGeom.x + (chromeWin.cardGeom.width - width) * 0.5)))
            y: Math.round(trayPanel.y - height - 8)
            z: 60
        }

        BarAppletInspector {
            id: barInspector
            x: Math.round(Math.max(chromeWin.areaGeom.x + 12,
                Math.min(chromeWin.areaGeom.x + chromeWin.areaGeom.width - width - 12,
                    chromeWin.cardGeom.x + (chromeWin.cardGeom.width - width) * 0.5)))
            y: Math.round(trayPanel.y - height - 8)
            z: 60
        }

        DockInspectorBar {
            id: dockInspector
            x: Math.round(Math.max(chromeWin.areaGeom.x + 12,
                Math.min(chromeWin.areaGeom.x + chromeWin.areaGeom.width - width - 12,
                    chromeWin.cardGeom.x + (chromeWin.cardGeom.width - width) * 0.5)))
            y: Math.round(trayPanel.y - height - 8)
            z: 60
        }

        // =====================================================================
        // 3. WIDE DYNAMIC BOTTOM HORIZONTAL TRAY (Widgets / Bar Applets / Dock Apps)
        // =====================================================================
        Rectangle {
            id: trayPanel

            readonly property real trayW: Math.min(Math.max(460, chromeWin.areaGeom.width - 24), Math.max(540, Math.round(chromeWin.viewport.width)))
            readonly property real trayH: 140
            readonly property real restingY: chromeWin.areaGeom.y + chromeWin.areaGeom.height - trayH - 10
            readonly property real hiddenY: chromeWin.monH + 20

            width: trayW
            height: trayH
            x: Math.round(chromeWin.areaGeom.x + (chromeWin.areaGeom.width - trayW) * 0.5)
            y: Math.round(hiddenY + (restingY - hiddenY) * chromeWin.progress)
            radius: Config.m3ContainerRadius
            color: Qt.alpha(Colors.m3SurfaceContainerLow, 0.97)
            z: 50

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                anchors.topMargin: -2
                anchors.bottomMargin: -5
                radius: parent.radius + 3
                color: Qt.rgba(0, 0, 0, 0.30)
                z: -1
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: {
                    if (DesktopWidgetService.chromeSearchFocused) {
                        appletSearchInput.focus = false;
                        appSearchInput.focus = false;
                        DesktopWidgetService.chromeSearchFocused = false;
                    }
                }
            }

            // -----------------------------------------------------------------
            // TRAY A: DESKTOP WIDGETS CATALOG (2-row full-width studio layout)
            // -----------------------------------------------------------------
            Item {
                visible: chromeWin.focusTarget === "desktop"
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                clip: true

                Item {
                    id: widgetTrayHeader
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 30

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chromeWin.showingStyleGallery ? "palette" : "widgets"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 17
                            color: Colors.cfg.primary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chromeWin.showingStyleGallery
                                ? qsTr("%1 Styles").arg(chromeWin.selectedWidgetMeta ? chromeWin.selectedWidgetMeta.name : qsTr("Widget"))
                                : qsTr("Desktop Widgets")
                            font.family: "Google Sans"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: Colors.cfg.textBright
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: wBadgeLbl.implicitWidth + 14
                            height: 20
                            width: implicitWidth
                            radius: 10
                            color: Colors.m3SurfaceContainerHigh

                            Text {
                                id: wBadgeLbl
                                anchors.centerIn: parent
                                text: chromeWin.showingStyleGallery
                                    ? qsTr("%1 styles").arg((chromeWin.selectedWidgetMeta && chromeWin.selectedWidgetMeta.styles) ? chromeWin.selectedWidgetMeta.styles.length : 0)
                                    : (chromeWin.screenWidgets.length === 1
                                        ? qsTr("1 placed")
                                        : qsTr("%1 placed").arg(chromeWin.screenWidgets.length))
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: Colors.cfg.textSecondary
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chromeWin.showingStyleGallery
                                ? qsTr("Click a style to apply · Scroll for more")
                                : qsTr("Drag onto desktop, or click Bar / Dock above to edit them")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            color: Colors.cfg.textSecondary
                        }

                        // Quick toggle between Widget Style Gallery & Desktop Widgets Catalog
                        Rectangle {
                            visible: chromeWin.selectedHasStyles
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: trayModeSwitchRow.implicitWidth + 6
                            width: implicitWidth
                            height: 26
                            radius: Config.m3PillRadius(height)
                            color: Colors.m3SurfaceContainerHigh

                            Row {
                                id: trayModeSwitchRow
                                anchors.centerIn: parent
                                spacing: 2

                                Rectangle {
                                    implicitWidth: stylesTabLbl.implicitWidth + 16
                                    width: implicitWidth
                                    height: 20
                                    radius: Config.m3PillRadius(height)
                                    color: chromeWin.showingStyleGallery ? Colors.m3SecondaryContainer : "transparent"

                                    Text {
                                        id: stylesTabLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Styles")
                                        font.family: "Google Sans"
                                        font.pixelSize: 10
                                        font.weight: chromeWin.showingStyleGallery ? Font.DemiBold : Font.Medium
                                        color: chromeWin.showingStyleGallery ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: chromeWin.forceWidgetCatalog = false
                                    }
                                }

                                Rectangle {
                                    implicitWidth: widgetsTabLbl.implicitWidth + 16
                                    width: implicitWidth
                                    height: 20
                                    radius: Config.m3PillRadius(height)
                                    color: !chromeWin.showingStyleGallery ? Colors.m3SecondaryContainer : "transparent"

                                    Text {
                                        id: widgetsTabLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Widgets")
                                        font.family: "Google Sans"
                                        font.pixelSize: 10
                                        font.weight: !chromeWin.showingStyleGallery ? Font.DemiBold : Font.Medium
                                        color: !chromeWin.showingStyleGallery ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: chromeWin.forceWidgetCatalog = true
                                    }
                                }
                            }
                        }
                    }
                }

                // Generic Live Style Gallery (Clock, Media Player, Audio Spectrum, etc.)
                Flickable {
                    id: styleGalleryTrayFlick
                    visible: chromeWin.showingStyleGallery
                    anchors.top: widgetTrayHeader.bottom
                    anchors.topMargin: 8
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    contentWidth: styleGalleryRow.implicitWidth
                    contentHeight: height
                    clip: true
                    interactive: contentWidth > width

                    WheelHandler {
                        onWheel: (event) => {
                            if (styleGalleryTrayFlick.contentWidth <= styleGalleryTrayFlick.width)
                                return;
                            var step = (event.angleDelta.y !== 0 ? -event.angleDelta.y : -event.angleDelta.x) * 0.65;
                            styleGalleryTrayFlick.contentX = Math.max(0, Math.min(styleGalleryTrayFlick.contentWidth - styleGalleryTrayFlick.width, styleGalleryTrayFlick.contentX + step));
                        }
                    }

                    Row {
                        id: styleGalleryRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Repeater {
                            model: (chromeWin.selectedWidgetMeta && chromeWin.selectedWidgetMeta.styles) ? chromeWin.selectedWidgetMeta.styles : []

                            delegate: Rectangle {
                                id: stylePreviewCard
                                required property var modelData
                                readonly property string selType: chromeWin.selectedDesktopWidget ? chromeWin.selectedDesktopWidget.type : ""
                                readonly property string selMode: chromeWin.selectedDesktopWidget ? chromeWin.selectedDesktopWidget.mode : "default"
                                readonly property var prevOpts: chromeWin._previewOptionsForStyle(modelData.id)
                                readonly property bool isCurrent: String((chromeWin.selectedNormalizedOpts && chromeWin.selectedNormalizedOpts.style) || "") === modelData.id
                                readonly property var prevBaseSz: DesktopWidgetService.getWidgetBaseSize(selType, selMode, prevOpts)
                                readonly property real prevScale: Math.min(124 / Math.max(1, prevBaseSz.baseW), 44 / Math.max(1, prevBaseSz.baseH))

                                width: 146
                                height: 80
                                radius: Config.m3ItemRadius
                                color: isCurrent
                                    ? Colors.m3SecondaryContainer
                                    : (styleCardMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainerHigh)
                                border.width: isCurrent ? 2 : 1
                                border.color: isCurrent
                                    ? Colors.cfg.primary
                                    : (styleCardMa.containsMouse ? Qt.alpha(Colors.cfg.primary, 0.35) : Qt.alpha(Colors.cfg.textBright, 0.06))

                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }

                                // Live mini-preview stage
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.topMargin: 5
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width - 10
                                    height: 52
                                    radius: Math.max(8, Math.round(Config.m3ItemRadius * 0.65))
                                    color: Qt.alpha(Colors.m3SurfaceContainerLowest, 0.90)
                                    clip: true

                                    Loader {
                                        id: styleMiniLoader
                                        readonly property real renderScale: 0.5
                                        active: chromeWin.showingStyleGallery && chromeWin.selectedWidgetMeta !== null
                                        anchors.centerIn: parent
                                        width: Math.round(stylePreviewCard.prevBaseSz.baseW * renderScale)
                                        height: Math.round(stylePreviewCard.prevBaseSz.baseH * renderScale)
                                        scale: stylePreviewCard.prevScale / renderScale
                                        transformOrigin: Item.Center
                                        source: (chromeWin.selectedWidgetMeta && chromeWin.selectedWidgetMeta.component)
                                            ? Qt.resolvedUrl(chromeWin.selectedWidgetMeta.component)
                                            : ""

                                        function _syncPreview() {
                                            if (!item) return;
                                            item.widgetMode = stylePreviewCard.selMode;
                                            item.widgetOptions = stylePreviewCard.prevOpts;
                                            item.widgetScale = renderScale;
                                            item.previewMode = true;
                                        }

                                        onLoaded: _syncPreview()
                                    }

                                    Connections {
                                        target: stylePreviewCard
                                        function onPrevOptsChanged() { styleMiniLoader._syncPreview(); }
                                        function onPrevScaleChanged() { styleMiniLoader._syncPreview(); }
                                    }
                                }

                                // Label row at bottom of card
                                Row {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 5

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: stylePreviewCard.isCurrent ? "check_circle" : stylePreviewCard.modelData.icon
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 13
                                        color: stylePreviewCard.isCurrent ? Colors.cfg.primary : Colors.cfg.textSecondary
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: stylePreviewCard.modelData.label
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.weight: stylePreviewCard.isCurrent ? Font.DemiBold : Font.Medium
                                        color: stylePreviewCard.isCurrent ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                    }
                                }

                                MouseArea {
                                    id: styleCardMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (chromeWin.selectedDesktopWidget) {
                                            DesktopWidgetService.updateWidget(chromeWin.selectedDesktopWidget.id, {
                                                "options": { "style": stylePreviewCard.modelData.id }
                                            }, true, true);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Flickable {
                    id: widgetTrayFlick
                    visible: !chromeWin.showingStyleGallery
                    anchors.top: widgetTrayHeader.bottom
                    anchors.topMargin: 8
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    contentWidth: catalogRow.implicitWidth
                    contentHeight: height
                    clip: true
                    interactive: !chromeWin.trayDragging && contentWidth > width

                    WheelHandler {
                        onWheel: (event) => {
                            if (widgetTrayFlick.contentWidth <= widgetTrayFlick.width)
                                return;
                            var step = (event.angleDelta.y !== 0 ? -event.angleDelta.y : -event.angleDelta.x) * 0.65;
                            widgetTrayFlick.contentX = Math.max(0, Math.min(widgetTrayFlick.contentWidth - widgetTrayFlick.width, widgetTrayFlick.contentX + step));
                        }
                    }

                    Row {
                        id: catalogRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 14

                        Repeater {
                            model: DesktopWidgetService.widgetRegistry

                            delegate: Rectangle {
                                id: trayCard
                                required property var modelData
                                width: 254
                                height: 76
                                radius: Config.m3ItemRadius
                                color: trayCardMa.containsMouse
                                    ? Colors.m3SecondaryContainer
                                    : Colors.m3SurfaceContainerHigh

                                Behavior on color { ColorAnimation { duration: 120 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 11

                                    Rectangle {
                                        implicitWidth: 108
                                        implicitHeight: 60
                                        Layout.preferredWidth: 108
                                        Layout.preferredHeight: 60
                                        radius: Math.max(10, Math.round(Config.m3ItemRadius * 0.78))
                                        color: Qt.alpha(Colors.m3SurfaceContainerLowest, 0.85)
                                        clip: true

                                        Loader {
                                            readonly property var catSz: DesktopWidgetService.getWidgetBaseSize(modelData.type, modelData.defaultMode || "default", modelData.defaultOptions || ({}))
                                            readonly property real renderScale: 0.5
                                            readonly property real fitScale: Math.min(96 / Math.max(1, catSz.baseW), 48 / Math.max(1, catSz.baseH))
                                            anchors.centerIn: parent
                                            width: Math.round(catSz.baseW * renderScale)
                                            height: Math.round(catSz.baseH * renderScale)
                                            scale: fitScale / renderScale
                                            transformOrigin: Item.Center
                                            source: modelData.component ? Qt.resolvedUrl(modelData.component) : ""
                                            onLoaded: {
                                                if (item) {
                                                    item.widgetMode = modelData.defaultMode || "default";
                                                    if (modelData.defaultOptions)
                                                        item.widgetOptions = modelData.defaultOptions;
                                                    item.widgetScale = renderScale;
                                                    item.previewMode = true;
                                                }
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            text: modelData.name
                                            font.family: "Google Sans"
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            color: trayCardMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: modelData.description || qsTr("Add to desktop")
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            color: trayCardMa.containsMouse ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.82) : Colors.cfg.textSecondary
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                MouseArea {
                                    id: trayCardMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: chromeWin.trayDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                    property real downX: 0
                                    property real downY: 0

                                    onPressed: (mouse) => {
                                        DesktopWidgetService.closeWidgetMenu();
                                        var pt = trayCardMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        downX = pt.x;
                                        downY = pt.y;
                                        chromeWin.trayDragging = false;
                                        chromeWin.trayDragKind = "widget";
                                        chromeWin.trayDragMeta = modelData;
                                        chromeWin.trayGhostX = pt.x;
                                        chromeWin.trayGhostY = pt.y;
                                    }

                                    onPositionChanged: (mouse) => {
                                        if (!pressed)
                                            return;
                                        var pt = trayCardMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        chromeWin.trayGhostX = pt.x;
                                        chromeWin.trayGhostY = pt.y;

                                        if (!chromeWin.trayDragging) {
                                            if (Math.hypot(pt.x - downX, pt.y - downY) > 8) {
                                                chromeWin.trayDragging = true;
                                                DesktopWidgetService.isManipulatingWidget = true;
                                            }
                                        }

                                        if (chromeWin.trayDragging) {
                                            var inside = EditMath.pointInRect(chromeWin.cardGeom, pt.x, pt.y);
                                            chromeWin.trayDropOverCard = inside;
                                            if (inside) {
                                                var canvasPt = EditMath.canvasPointFromScreen(chromeWin.viewport, chromeWin.progress, pt.x, pt.y);
                                                var bSz = DesktopWidgetService.getWidgetBaseSize(modelData.type, modelData.defaultMode, modelData.defaultOptions);
                                                var bw = bSz ? bSz.baseW : 260;
                                                var bh = bSz ? bSz.baseH : 110;
                                                var snapActive = DesktopWidgetService.snapEnabled && !(mouse.modifiers & Qt.ControlModifier);
                                                var sn = SnapMath.computeSnapPosition(
                                                    canvasPt.x, canvasPt.y, bw * 0.5, bh * 0.5,
                                                    chromeWin.monW, chromeWin.monH,
                                                    DesktopWidgetService.layoutMetricsFor(chromeWin.screenName),
                                                    chromeWin._otherWidgets(),
                                                    12,
                                                    snapActive,
                                                    null
                                                );
                                                DesktopWidgetService.setActiveSnapGuides(sn.vGuides, sn.hGuides);
                                            } else {
                                                DesktopWidgetService.clearActiveSnapGuides();
                                            }
                                        }
                                    }

                                    function _finishWidgetTray(pt, modifiers, allowClick) {
                                        var wasDrag = chromeWin.trayDragging;
                                        var meta = chromeWin.trayDragMeta;
                                        chromeWin.trayDragging = false;
                                        chromeWin.trayDragKind = "";
                                        chromeWin.trayDragMeta = null;
                                        chromeWin.trayDropOverCard = false;
                                        DesktopWidgetService.clearActiveSnapGuides();
                                        DesktopWidgetService.isManipulatingWidget = false;

                                        if (!meta)
                                            return;

                                        if (!wasDrag) {
                                            if (allowClick)
                                                DesktopWidgetService.addWidget(meta.type, chromeWin.screenName);
                                            return;
                                        }

                                        if (EditMath.pointInRect(chromeWin.cardGeom, pt.x, pt.y)) {
                                            var canvasPt = EditMath.canvasPointFromScreen(chromeWin.viewport, chromeWin.progress, pt.x, pt.y);
                                            var bSz = DesktopWidgetService.getWidgetBaseSize(meta.type, meta.defaultMode, meta.defaultOptions);
                                            var bw = bSz ? bSz.baseW : 260;
                                            var bh = bSz ? bSz.baseH : 110;
                                            var snapActive = DesktopWidgetService.snapEnabled && !(modifiers & Qt.ControlModifier);
                                            var sn = SnapMath.computeSnapPosition(
                                                canvasPt.x, canvasPt.y, bw * 0.5, bh * 0.5,
                                                chromeWin.monW, chromeWin.monH,
                                                DesktopWidgetService.layoutMetricsFor(chromeWin.screenName),
                                                chromeWin._otherWidgets(),
                                                12,
                                                snapActive,
                                                null
                                            );
                                            DesktopWidgetService.addWidget(
                                                meta.type,
                                                chromeWin.screenName,
                                                sn.cx / Math.max(1, chromeWin.monW),
                                                sn.cy / Math.max(1, chromeWin.monH)
                                            );
                                        }
                                    }

                                    onReleased: (mouse) => {
                                        var pt = trayCardMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        _finishWidgetTray(pt, mouse.modifiers, true);
                                    }
                                    onCanceled: _finishWidgetTray({ x: -1, y: -1 }, 0, false)
                                }
                            }
                        }

                        Rectangle {
                            width: 168
                            height: 76
                            radius: Config.m3ItemRadius
                            color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.36)

                            Row {
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "add_circle"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    color: Qt.alpha(Colors.cfg.textSecondary, 0.60)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: qsTr("More widgets\ncoming soon")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Qt.alpha(Colors.cfg.textSecondary, 0.65)
                                    lineHeight: 1.2
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // TRAY B: BAR APPLETS CATALOG (2-row full-width studio layout)
            // -----------------------------------------------------------------
            Item {
                visible: chromeWin.focusTarget === "bar"
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                clip: true

                // Row 1: Compact Header (Left: Title + Count | Right: Filter Chips + Fixed 210px Search)
                Item {
                    id: barTrayHeader
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 30

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "toolbar"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 17
                            color: Colors.cfg.primary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Bar Applets")
                            font.family: "Google Sans"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: Colors.cfg.textBright
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: apCountLbl.implicitWidth + 12
                            height: 20
                            width: implicitWidth
                            radius: 10
                            color: Colors.m3SurfaceContainerHigh

                            Text {
                                id: apCountLbl
                                anchors.centerIn: parent
                                text: String(chromeWin.filteredBarApplets.length)
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: Colors.cfg.textSecondary
                            }
                        }

                        Text {
                            visible: barTrayHeader.width > 740
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Click or drag onto Bar")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            color: Colors.cfg.textSecondary
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        // Filter chips: All | Available | Active
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: apFilterRow.implicitWidth + 6
                            height: 28
                            width: implicitWidth
                            radius: Config.m3PillRadius(height)
                            color: Colors.m3SurfaceContainerHigh

                            Row {
                                id: apFilterRow
                                anchors.centerIn: parent
                                spacing: 2

                                Repeater {
                                    model: [
                                        { "id": "all", "label": qsTr("All") },
                                        { "id": "available", "label": qsTr("Available") },
                                        { "id": "active", "label": qsTr("Active") }
                                    ]

                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool active: chromeWin.appletFilterMode === modelData.id
                                        implicitWidth: apFLbl.implicitWidth + 14
                                        height: 22
                                        width: implicitWidth
                                        radius: Config.m3PillRadius(height)
                                        color: active
                                            ? Colors.m3SecondaryContainer
                                            : (apFMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : "transparent")

                                        Text {
                                            id: apFLbl
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.weight: active ? Font.DemiBold : Font.Medium
                                            color: active ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                        }

                                        MouseArea {
                                            id: apFMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: chromeWin.appletFilterMode = modelData.id
                                        }
                                    }
                                }
                            }
                        }

                        // Strictly fixed-width search pill (210px, never stretches!)
                        Rectangle {
                            id: apSearchPill
                            anchors.verticalCenter: parent.verticalCenter
                            width: 210
                            height: 30
                            radius: Config.m3PillRadius(height)
                            color: Colors.m3SurfaceContainerHigh
                            clip: true

                            Text {
                                id: apSearchIcon
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "search"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 15
                                color: Colors.cfg.textSecondary
                            }

                            Rectangle {
                                id: apSearchClearBtn
                                visible: appletSearchInput.text !== ""
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                radius: 9
                                color: apClrMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.cfg.textBright, 0.12)

                                Text {
                                    anchors.centerIn: parent
                                    text: "close"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 12
                                    color: Colors.cfg.textBright
                                }

                                MouseArea {
                                    id: apClrMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        appletSearchInput.text = "";
                                        chromeWin.appletSearchText = "";
                                    }
                                }
                            }

                            TextInput {
                                id: appletSearchInput
                                anchors.left: apSearchIcon.right
                                anchors.leftMargin: 6
                                anchors.right: apSearchClearBtn.visible ? apSearchClearBtn.left : parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: chromeWin.appletSearchText
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                color: Colors.cfg.textBright
                                selectionColor: Colors.m3SecondaryContainer
                                selectedTextColor: Colors.m3OnSecondaryContainer
                                clip: true
                                onTextChanged: chromeWin.appletSearchText = text
                                onActiveFocusChanged: DesktopWidgetService.chromeSearchFocused = activeFocus || appSearchInput.activeFocus
                                Keys.onEscapePressed: {
                                    if (text !== "") text = "";
                                    focus = false;
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: appletSearchInput.text === ""
                                    text: qsTr("Filter applets...")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Qt.alpha(Colors.cfg.textSecondary, 0.72)
                                }
                            }
                        }
                    }
                }

                // Row 2: 100% Full-Width Horizontal Bar Applets Strip + Visible M3 Scrollbar
                Item {
                    id: barStripContainer
                    anchors.top: barTrayHeader.bottom
                    anchors.topMargin: 6
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    function scrollBy(delta) {
                        var maxX = Math.max(0, appletTrayList.contentWidth - appletTrayList.width);
                        if (maxX <= 0)
                            return;
                        var base = apScrollAnim.running ? apScrollAnim.to : appletTrayList.contentX;
                        var next = Math.max(0, Math.min(maxX, base + delta));
                        apScrollAnim.stop();
                        apScrollAnim.from = appletTrayList.contentX;
                        apScrollAnim.to = next;
                        apScrollAnim.start();
                    }

                    NumberAnimation {
                        id: apScrollAnim
                        target: appletTrayList
                        property: "contentX"
                        duration: 150
                        easing.type: Easing.OutCubic
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (event) => {
                            var raw = event.angleDelta.y !== 0 ? -event.angleDelta.y : -event.angleDelta.x;
                            barStripContainer.scrollBy(raw * 1.15);
                        }
                    }

                    ListView {
                        id: appletTrayList
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10
                        orientation: ListView.Horizontal
                        spacing: 10
                        clip: true
                        interactive: !chromeWin.trayDragging
                        boundsBehavior: Flickable.StopAtBounds
                        model: chromeWin.filteredBarApplets

                        delegate: Item {
                            required property var modelData
                            width: 146
                            height: appletTrayList.height

                            readonly property bool onBar: {
                                var _l = BarAppletService.leftApplets;
                                var _c = BarAppletService.centerApplets;
                                var _r = BarAppletService.rightApplets;
                                return chromeWin._isAppletOnBar(modelData.type);
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 72
                                radius: Config.m3ItemRadius
                                color: onBar
                                    ? Colors.m3SecondaryContainer
                                    : (apCardMa.containsMouse ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                                Behavior on color { ColorAnimation { duration: 110 } }

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.topMargin: 8
                                    anchors.leftMargin: 10
                                    width: 34
                                    height: 34
                                    radius: 17
                                    color: onBar
                                        ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.14)
                                        : Colors.m3IconContainer

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.icon || "extension"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 22
                                        color: onBar ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                                    }
                                }

                                // Compact check badge on active applets; + badge ONLY on hover of inactive applets
                                Rectangle {
                                    visible: onBar || apCardMa.containsMouse
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.topMargin: 8
                                    anchors.rightMargin: 8
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: onBar ? Colors.cfg.primary : Colors.m3SecondaryContainer

                                    Text {
                                        anchors.centerIn: parent
                                        text: onBar ? "check" : "add"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 13
                                        color: onBar ? Colors.cfg.on_primary : Colors.m3OnSecondaryContainer
                                    }
                                }

                                Text {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottomMargin: 8
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    text: modelData.name
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: onBar ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: apCardMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: chromeWin.trayDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                    property real downX: 0
                                    property real downY: 0

                                    onPressed: (mouse) => {
                                        if (appletSearchInput.activeFocus) appletSearchInput.focus = false;
                                        var pt = apCardMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        downX = pt.x;
                                        downY = pt.y;
                                        chromeWin.trayDragging = false;
                                        chromeWin.trayDragKind = "applet";
                                        chromeWin.trayDragMeta = modelData;
                                        chromeWin.trayGhostX = pt.x;
                                        chromeWin.trayGhostY = pt.y;
                                    }

                                    onPositionChanged: (mouse) => {
                                        if (!pressed)
                                            return;
                                        var pt = apCardMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        chromeWin.trayGhostX = pt.x;
                                        chromeWin.trayGhostY = pt.y;
                                        if (!chromeWin.trayDragging) {
                                            var dy = downY - pt.y;
                                            if (dy > 14 && dy > Math.abs(pt.x - downX) * 0.7) {
                                                chromeWin.trayDragging = true;
                                                preventStealing = true;
                                            }
                                        }
                                        if (chromeWin.trayDragging) {
                                            var inside = EditMath.pointInRect(chromeWin.cardGeom, pt.x, pt.y);
                                            chromeWin.trayDropOverCard = inside;
                                            if (inside) {
                                                var canvasPt = EditMath.canvasPointFromScreen(chromeWin.viewport, chromeWin.progress, pt.x, pt.y);
                                                DesktopWidgetService.externalDragCanvasX = canvasPt.x;
                                                DesktopWidgetService.externalDragCanvasY = canvasPt.y;
                                                DesktopWidgetService.externalBarDragActive = true;
                                            } else {
                                                DesktopWidgetService.externalBarDragActive = false;
                                                DesktopWidgetService.hoveredBarZone = "";
                                            }
                                        }
                                    }

                                    function _finishAppletTray(pt, allowClick) {
                                        var wasDrag = chromeWin.trayDragging;
                                        var meta = chromeWin.trayDragMeta;
                                        var resolvedZone = DesktopWidgetService.resolvedBarDropZone;
                                        var resolvedIdx = DesktopWidgetService.resolvedBarDropIndex;
                                        var dropZone = DesktopWidgetService.hoveredBarZone;
                                        chromeWin.trayDragging = false;
                                        chromeWin.trayDragKind = "";
                                        chromeWin.trayDragMeta = null;
                                        chromeWin.trayDropOverCard = false;
                                        DesktopWidgetService.externalBarDragActive = false;
                                        DesktopWidgetService.resolvedBarDropZone = "";
                                        DesktopWidgetService.resolvedBarDropIndex = -1;
                                        DesktopWidgetService.hoveredBarZone = "";
                                        preventStealing = false;

                                        if (!meta)
                                            return;
                                        if (!wasDrag) {
                                            if (allowClick) {
                                                DesktopWidgetService.addBarAppletDiy(DesktopWidgetService.selectedBarZone || "right", meta.type);
                                            }
                                            return;
                                        }
                                        if (EditMath.pointInRect(chromeWin.cardGeom, pt.x, pt.y)) {
                                            var targetZone = resolvedZone || dropZone || chromeWin._appletZoneForScreenPoint(pt.x, pt.y);
                                            DesktopWidgetService.addBarAppletDiy(targetZone, meta.type, resolvedIdx >= 0 ? resolvedIdx : undefined);
                                        }
                                    }

                                    onReleased: (mouse) => {
                                        var pt = apCardMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        _finishAppletTray(pt, true);
                                    }
                                    onCanceled: _finishAppletTray({ x: -1, y: -1 }, false)
                                }
                            }
                        }
                    }

                    // Empty state when filter/search returns 0 applets
                    Row {
                        visible: chromeWin.filteredBarApplets.length === 0
                        anchors.centerIn: parent
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("No matching bar applets")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            color: Colors.cfg.textSecondary
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: resetApLbl.implicitWidth + 18
                            height: 26
                            width: implicitWidth
                            radius: Config.m3PillRadius(height)
                            color: resetApMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                            Text {
                                id: resetApLbl
                                anchors.centerIn: parent
                                text: qsTr("Reset filter")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: resetApMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                            }

                            MouseArea {
                                id: resetApMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    appletSearchInput.text = "";
                                    chromeWin.appletSearchText = "";
                                    chromeWin.appletFilterMode = "all";
                                }
                            }
                        }
                    }

                    // Left scroll chevron
                    Rectangle {
                        visible: appletTrayList.contentX > 2
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        radius: 14
                        color: apScrollLMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.94)
                        z: 10

                        Text {
                            anchors.centerIn: parent
                            text: "chevron_left"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: apScrollLMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        MouseArea {
                            id: apScrollLMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: barStripContainer.scrollBy(-300)
                        }
                    }

                    // Right scroll chevron
                    Rectangle {
                        visible: appletTrayList.contentWidth > appletTrayList.width && appletTrayList.contentX < (appletTrayList.contentWidth - appletTrayList.width - 2)
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -4
                        width: 28
                        height: 28
                        radius: 14
                        color: apScrollRMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.94)
                        z: 10

                        Text {
                            anchors.centerIn: parent
                            text: "chevron_right"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: apScrollRMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        MouseArea {
                            id: apScrollRMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: barStripContainer.scrollBy(300)
                        }
                    }

                    HorizontalTrayScrollBar {
                        flickable: appletTrayList
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 8
                    }
                }
            }

            // -----------------------------------------------------------------
            // TRAY C: DOCK APPS CATALOG (2-row full-width studio layout)
            // -----------------------------------------------------------------
            Item {
                visible: chromeWin.focusTarget === "dock"
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                clip: true

                // Row 1: Compact Header (Left: Title + Count | Right: Filter Chips + Fixed 210px Search)
                Item {
                    id: dockTrayHeader
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 30

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "dock_to_bottom"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 17
                            color: Colors.cfg.primary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Dock Apps")
                            font.family: "Google Sans"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: Colors.cfg.textBright
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: appCountLbl.implicitWidth + 12
                            height: 20
                            width: implicitWidth
                            radius: 10
                            color: Colors.m3SurfaceContainerHigh

                            Text {
                                id: appCountLbl
                                anchors.centerIn: parent
                                text: String(chromeWin.filteredDockApps.length)
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: Colors.cfg.textSecondary
                            }
                        }

                        Text {
                            visible: dockTrayHeader.width > 740
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Click or drag to pin on Dock")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            color: Colors.cfg.textSecondary
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        // Filter chips: All | Open | Pinned
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: appFilterRow.implicitWidth + 6
                            height: 28
                            width: implicitWidth
                            radius: Config.m3PillRadius(height)
                            color: Colors.m3SurfaceContainerHigh

                            Row {
                                id: appFilterRow
                                anchors.centerIn: parent
                                spacing: 2

                                Repeater {
                                    model: [
                                        { "id": "all", "label": qsTr("All") },
                                        { "id": "open", "label": qsTr("Open") },
                                        { "id": "pinned", "label": qsTr("Pinned") }
                                    ]

                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool active: chromeWin.appFilterMode === modelData.id
                                        implicitWidth: appFLbl.implicitWidth + 14
                                        height: 22
                                        width: implicitWidth
                                        radius: Config.m3PillRadius(height)
                                        color: active
                                            ? Colors.m3SecondaryContainer
                                            : (appFMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : "transparent")

                                        Text {
                                            id: appFLbl
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.weight: active ? Font.DemiBold : Font.Medium
                                            color: active ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                        }

                                        MouseArea {
                                            id: appFMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: chromeWin.appFilterMode = modelData.id
                                        }
                                    }
                                }
                            }
                        }

                        // Strictly fixed-width search pill (210px, never stretches!)
                        Rectangle {
                            id: appSearchPill
                            anchors.verticalCenter: parent.verticalCenter
                            width: 210
                            height: 30
                            radius: Config.m3PillRadius(height)
                            color: Colors.m3SurfaceContainerHigh
                            clip: true

                            Text {
                                id: appSearchIcon
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "search"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 15
                                color: Colors.cfg.textSecondary
                            }

                            Rectangle {
                                id: appSearchClearBtn
                                visible: appSearchInput.text !== ""
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                radius: 9
                                color: appClrMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.cfg.textBright, 0.12)

                                Text {
                                    anchors.centerIn: parent
                                    text: "close"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 12
                                    color: Colors.cfg.textBright
                                }

                                MouseArea {
                                    id: appClrMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        appSearchInput.text = "";
                                        chromeWin.appSearchText = "";
                                    }
                                }
                            }

                            TextInput {
                                id: appSearchInput
                                anchors.left: appSearchIcon.right
                                anchors.leftMargin: 6
                                anchors.right: appSearchClearBtn.visible ? appSearchClearBtn.left : parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: chromeWin.appSearchText
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                color: Colors.cfg.textBright
                                selectionColor: Colors.m3SecondaryContainer
                                selectedTextColor: Colors.m3OnSecondaryContainer
                                clip: true
                                onTextChanged: chromeWin.appSearchText = text
                                onActiveFocusChanged: DesktopWidgetService.chromeSearchFocused = activeFocus || appletSearchInput.activeFocus
                                Keys.onEscapePressed: {
                                    if (text !== "") text = "";
                                    focus = false;
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: appSearchInput.text === ""
                                    text: qsTr("Search apps...")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Qt.alpha(Colors.cfg.textSecondary, 0.72)
                                }
                            }
                        }
                    }
                }

                // Row 2: 100% Full-Width Horizontal Dock Apps Strip + Visible M3 Scrollbar
                Item {
                    id: dockStripContainer
                    anchors.top: dockTrayHeader.bottom
                    anchors.topMargin: 6
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    function scrollBy(delta) {
                        var maxX = Math.max(0, dockAppTrayList.contentWidth - dockAppTrayList.width);
                        if (maxX <= 0)
                            return;
                        var base = appScrollAnim.running ? appScrollAnim.to : dockAppTrayList.contentX;
                        var next = Math.max(0, Math.min(maxX, base + delta));
                        appScrollAnim.stop();
                        appScrollAnim.from = dockAppTrayList.contentX;
                        appScrollAnim.to = next;
                        appScrollAnim.start();
                    }

                    NumberAnimation {
                        id: appScrollAnim
                        target: dockAppTrayList
                        property: "contentX"
                        duration: 150
                        easing.type: Easing.OutCubic
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (event) => {
                            var raw = event.angleDelta.y !== 0 ? -event.angleDelta.y : -event.angleDelta.x;
                            dockStripContainer.scrollBy(raw * 1.15);
                        }
                    }

                    ListView {
                        id: dockAppTrayList
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10
                        orientation: ListView.Horizontal
                        spacing: 10
                        clip: true
                        interactive: !chromeWin.trayDragging
                        boundsBehavior: Flickable.StopAtBounds
                        model: chromeWin.filteredDockApps

                        delegate: Item {
                            required property var modelData
                            width: 108
                            height: dockAppTrayList.height

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 74
                                radius: Config.m3ItemRadius
                                color: modelData.pinned
                                    ? Colors.m3SecondaryContainer
                                    : (appTileMa.containsMouse ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                                Behavior on color { ColorAnimation { duration: 110 } }

                                // Crisp circular pin badge on pinned apps; + badge on hover of unpinned apps
                                Rectangle {
                                    visible: modelData.pinned || appTileMa.containsMouse
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.topMargin: 6
                                    anchors.rightMargin: 6
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: modelData.pinned ? Colors.cfg.primary : Colors.m3SecondaryContainer
                                    z: 2

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.pinned ? "keep" : "add"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 12
                                        color: modelData.pinned ? Colors.cfg.on_primary : Colors.m3OnSecondaryContainer
                                    }
                                }

                                // Larger 38x38 App icon centered near top
                                Item {
                                    anchors.top: parent.top
                                    anchors.topMargin: 6
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 38
                                    height: 38

                                    Image {
                                        id: trayAppImg
                                        anchors.fill: parent
                                        source: modelData.icon ? IconService.resolveLauncherIcon(modelData.icon) : ""
                                        sourceSize.width: 76
                                        sourceSize.height: 76
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                        asynchronous: true
                                    }

                                    Rectangle {
                                        visible: trayAppImg.status !== Image.Ready
                                        anchors.centerIn: parent
                                        width: 34
                                        height: 34
                                        radius: 17
                                        color: Colors.m3IconContainer

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.name ? modelData.name.charAt(0).toUpperCase() : "?"
                                            font.family: "Google Sans"
                                            font.pixelSize: 14
                                            font.bold: true
                                            color: Colors.cfg.primary
                                        }
                                    }
                                }

                                // App name at bottom with generous side padding
                                Text {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 6
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.name
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    font.weight: modelData.pinned ? Font.DemiBold : Font.Medium
                                    color: modelData.pinned
                                        ? Colors.m3OnSecondaryContainer
                                        : Colors.cfg.textBright
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: appTileMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: chromeWin.trayDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                    property real downX: 0
                                    property real downY: 0

                                    onPressed: (mouse) => {
                                        if (appSearchInput.activeFocus) appSearchInput.focus = false;
                                        var pt = appTileMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        downX = pt.x;
                                        downY = pt.y;
                                        chromeWin.trayDragging = false;
                                        chromeWin.trayDragKind = "app";
                                        chromeWin.trayDragMeta = modelData;
                                        chromeWin.trayGhostX = pt.x;
                                        chromeWin.trayGhostY = pt.y;
                                    }

                                    onPositionChanged: (mouse) => {
                                        if (!pressed)
                                            return;
                                        var pt = appTileMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        chromeWin.trayGhostX = pt.x;
                                        chromeWin.trayGhostY = pt.y;
                                        if (!chromeWin.trayDragging) {
                                            var dy = downY - pt.y;
                                            if (dy > 14 && dy > Math.abs(pt.x - downX) * 0.7) {
                                                chromeWin.trayDragging = true;
                                                preventStealing = true;
                                            }
                                        }
                                        if (chromeWin.trayDragging) {
                                            var inside = EditMath.pointInRect(chromeWin.cardGeom, pt.x, pt.y);
                                            chromeWin.trayDropOverCard = inside;
                                            DesktopWidgetService.hoveredBarZone = inside ? "dock" : "";
                                            if (inside) {
                                                var canvasPt = EditMath.canvasPointFromScreen(chromeWin.viewport, chromeWin.progress, pt.x, pt.y);
                                                DesktopWidgetService.externalDragCanvasX = canvasPt.x;
                                                DesktopWidgetService.externalDragCanvasY = canvasPt.y;
                                                DesktopWidgetService.externalDockDragActive = true;
                                            } else {
                                                DesktopWidgetService.externalDockDragActive = false;
                                            }
                                        }
                                    }

                                    function _finishAppTray(pt, allowClick) {
                                        var wasDrag = chromeWin.trayDragging;
                                        var meta = chromeWin.trayDragMeta;
                                        var resolvedIdx = DesktopWidgetService.resolvedDockDropIndex;
                                        chromeWin.trayDragging = false;
                                        chromeWin.trayDragKind = "";
                                        chromeWin.trayDragMeta = null;
                                        chromeWin.trayDropOverCard = false;
                                        DesktopWidgetService.externalDockDragActive = false;
                                        DesktopWidgetService.resolvedDockDropIndex = -1;
                                        DesktopWidgetService.hoveredBarZone = "";
                                        preventStealing = false;

                                        if (!meta)
                                            return;
                                        if (!wasDrag) {
                                            if (allowClick) {
                                                if (DockService.isPinned(meta.appId))
                                                    DesktopWidgetService.selectDockApp(meta.appId, true);
                                                else
                                                    DesktopWidgetService.pinDockAppDiy(meta.appId);
                                            }
                                            return;
                                        }
                                        if (EditMath.pointInRect(chromeWin.cardGeom, pt.x, pt.y)) {
                                            if (!DockService.isPinned(meta.appId))
                                                DesktopWidgetService.pinDockAppDiy(meta.appId, resolvedIdx >= 0 ? resolvedIdx : undefined);
                                            else
                                                DesktopWidgetService.selectDockApp(meta.appId, true);
                                        }
                                    }

                                    onReleased: (mouse) => {
                                        var pt = appTileMa.mapToItem(chromeRoot, mouse.x, mouse.y);
                                        _finishAppTray(pt, true);
                                    }
                                    onCanceled: _finishAppTray({ x: -1, y: -1 }, false)
                                }
                            }
                        }
                    }

                    // Empty state when filter/search returns 0 apps
                    Row {
                        visible: chromeWin.filteredDockApps.length === 0
                        anchors.centerIn: parent
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("No matching applications")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            color: Colors.cfg.textSecondary
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: resetAppLbl.implicitWidth + 18
                            height: 26
                            width: implicitWidth
                            radius: Config.m3PillRadius(height)
                            color: resetAppMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                            Text {
                                id: resetAppLbl
                                anchors.centerIn: parent
                                text: qsTr("Reset filter")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: resetAppMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                            }

                            MouseArea {
                                id: resetAppMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    appSearchInput.text = "";
                                    chromeWin.appSearchText = "";
                                    chromeWin.appFilterMode = "all";
                                }
                            }
                        }
                    }

                    // Left scroll chevron
                    Rectangle {
                        visible: dockAppTrayList.contentX > 2
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        radius: 14
                        color: appScrollLMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.94)
                        z: 10

                        Text {
                            anchors.centerIn: parent
                            text: "chevron_left"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: appScrollLMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        MouseArea {
                            id: appScrollLMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dockStripContainer.scrollBy(-320)
                        }
                    }

                    // Right scroll chevron
                    Rectangle {
                        visible: dockAppTrayList.contentWidth > dockAppTrayList.width && dockAppTrayList.contentX < (dockAppTrayList.contentWidth - dockAppTrayList.width - 2)
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -4
                        width: 28
                        height: 28
                        radius: 14
                        color: appScrollRMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.94)
                        z: 10

                        Text {
                            anchors.centerIn: parent
                            text: "chevron_right"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: appScrollRMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        MouseArea {
                            id: appScrollRMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dockStripContainer.scrollBy(320)
                        }
                    }

                    HorizontalTrayScrollBar {
                        flickable: dockAppTrayList
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 8
                    }
                }
            }
        }

        // =====================================================================
        // 4. FLOATING DRAG GHOSTS (Widget / Bar Applet / Dock App)
        // =====================================================================
        // Widget drag ghost
        Item {
            id: widgetTrayGhost
            visible: chromeWin.trayDragging && chromeWin.trayDragKind === "widget" && chromeWin.trayDragMeta !== null
            readonly property var bSz: (chromeWin.trayDragKind === "widget" && chromeWin.trayDragMeta)
                ? DesktopWidgetService.getWidgetBaseSize(chromeWin.trayDragMeta.type, chromeWin.trayDragMeta.defaultMode, chromeWin.trayDragMeta.defaultOptions)
                : null
            width: Math.round((bSz ? bSz.baseW : 260) * chromeWin.activeScale)
            height: Math.round((bSz ? bSz.baseH : 110) * chromeWin.activeScale)
            x: chromeWin.trayGhostX - (width * 0.5)
            y: chromeWin.trayGhostY - (height * 0.5)
            opacity: chromeWin.trayDropOverCard ? 0.94 : 0.68
            z: 120

            Rectangle {
                anchors.fill: parent
                anchors.margins: -6
                radius: Config.m3CardRadius
                color: Qt.alpha(Colors.cfg.primary, 0.12)
                border.width: 2
                border.color: Qt.alpha(Colors.cfg.primary, 0.80)
            }

            Loader {
                anchors.fill: parent
                source: (chromeWin.trayDragKind === "widget" && chromeWin.trayDragMeta && chromeWin.trayDragMeta.component)
                    ? Qt.resolvedUrl(chromeWin.trayDragMeta.component)
                    : ""
                onLoaded: {
                    if (item && chromeWin.trayDragMeta) {
                        item.widgetMode = chromeWin.trayDragMeta.defaultMode || "minimal";
                        if (chromeWin.trayDragMeta.defaultOptions)
                            item.widgetOptions = chromeWin.trayDragMeta.defaultOptions;
                        item.widgetScale = chromeWin.activeScale;
                        item.previewMode = true;
                    }
                }
            }
        }

        // Bar Applet drag ghost
        Rectangle {
            visible: chromeWin.trayDragging && chromeWin.trayDragKind === "applet" && chromeWin.trayDragMeta !== null
            implicitWidth: apGhostRow.implicitWidth + 24
            implicitHeight: 38
            width: implicitWidth
            height: implicitHeight
            x: Math.round(chromeWin.trayGhostX - width * 0.5)
            y: Math.round(chromeWin.trayGhostY - height * 0.5)
            radius: Config.m3PillRadius(height)
            color: chromeWin.trayDropOverCard ? Colors.cfg.primary : Colors.m3SurfaceContainerHigh
            opacity: chromeWin.trayDropOverCard ? 0.96 : 0.78
            z: 120

            Row {
                id: apGhostRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (chromeWin.trayDragKind === "applet" && chromeWin.trayDragMeta) ? (chromeWin.trayDragMeta.icon || "extension") : ""
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 18
                    color: chromeWin.trayDropOverCard ? Colors.cfg.on_primary : Colors.cfg.primary
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (chromeWin.trayDragKind === "applet" && chromeWin.trayDragMeta) ? (chromeWin.trayDragMeta.name || "") : ""
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: chromeWin.trayDropOverCard ? Colors.cfg.on_primary : Colors.cfg.textBright
                }
            }
        }

        // Dock App drag ghost
        Rectangle {
            visible: chromeWin.trayDragging && chromeWin.trayDragKind === "app" && chromeWin.trayDragMeta !== null
            width: 58
            height: 58
            x: Math.round(chromeWin.trayGhostX - width * 0.5)
            y: Math.round(chromeWin.trayGhostY - height * 0.5)
            radius: Config.m3ItemRadius
            color: chromeWin.trayDropOverCard ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh
            border.width: 2
            border.color: chromeWin.trayDropOverCard ? Colors.cfg.primary : Qt.alpha(Colors.cfg.textBright, 0.35)
            opacity: chromeWin.trayDropOverCard ? 0.96 : 0.78
            z: 120

            Image {
                anchors.centerIn: parent
                width: 38
                height: 38
                source: (chromeWin.trayDragKind === "app" && chromeWin.trayDragMeta && chromeWin.trayDragMeta.icon)
                    ? IconService.resolveLauncherIcon(chromeWin.trayDragMeta.icon)
                    : ""
                sourceSize.width: 76
                sourceSize.height: 76
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }
        }
    }
}
