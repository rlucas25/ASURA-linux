import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Asura
import qs.Services
import "EditModeMath.js" as EditMath

PanelWindow {
    id: layerWin

    readonly property string screenName: screen ? screen.name : ""
    readonly property bool isEditMonitor: (DesktopWidgetService.diyMonitorName === "" && screenName !== "")
        || (DesktopWidgetService.diyMonitorName === screenName)
    readonly property real editProgress: isEditMonitor ? DesktopWidgetService.editProgress : 0.0
    readonly property bool isEditingHere: isEditMonitor && DesktopWidgetService.diyModeActive

    readonly property real monW: width > 0 ? width : (screen ? screen.width : 1920)
    readonly property real monH: height > 0 ? height : (screen ? screen.height : 1080)

    readonly property var editViewport: {
        // React to Bar/Dock config changes cleanly
        var _bp = Config.barPosition;
        var _bt = Config.effectiveBarThickness;
        var _dp = Config.dockPosition;
        var _de = Config.dockEnabled;
        return DesktopWidgetService.viewportFor(screenName, monW, monH);
    }
    readonly property var editTransform: EditMath.atProgress(editViewport, editProgress)
    readonly property matrix4x4 editMatrix: Qt.matrix4x4(
        editTransform.scale, 0, 0, editTransform.x,
        0, editTransform.scale, 0, editTransform.y,
        0, 0, 1, 0,
        0, 0, 0, 1
    )
    readonly property var editCardGeom: EditMath.cardRect(editViewport, editProgress, monW, monH)
    readonly property rect editCard: Qt.rect(editCardGeom.x, editCardGeom.y, editCardGeom.width, editCardGeom.height)
    readonly property real editCardRadius: Config.m3CardRadius * editProgress

    readonly property var screenWidgetIds: {
        var _ids = DesktopWidgetService.widgetIds;
        return DesktopWidgetService.widgetIdsForScreen(screenName);
    }
    readonly property var screenWidgets: {
        var _rev = DesktopWidgetService.dataRevision;
        return DesktopWidgetService.widgetsForScreen(screenName);
    }

    // Wayland keyboard focus seed (from ii-p3drovfx): brief 120ms Exclusive pulse on Edit Mode entry
    // so Esc/Ctrl+Z/Delete work immediately without clicking first, then relaxes to OnDemand so
    // the real Bar, real Dock, and Overlay Chrome stay 100% clickable.
    property bool editFocusSeed: false
    Timer {
        id: editFocusSeedTimer
        interval: 120
        repeat: false
        onTriggered: layerWin.editFocusSeed = false
    }
    onIsEditingHereChanged: {
        if (isEditingHere) {
            layerWin.editFocusSeed = true;
            editFocusSeedTimer.restart();
            keyboardHost.forceActiveFocus();
        } else {
            layerWin.editFocusSeed = false;
            editFocusSeedTimer.stop();
        }
    }

    // Always sits strictly above wallpaper (Background) and strictly below normal windows, Bar, and Dock
    WlrLayershell.namespace: "asura-desktop-widgets-" + screenName
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: DesktopWidgetService.chromeSearchFocused
        ? WlrKeyboardFocus.None
        : (layerWin.editFocusSeed
            ? WlrKeyboardFocus.Exclusive
            : ((layerWin.isEditingHere || DesktopWidgetService.isManipulatingWidget) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None))
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    visible: true

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function _otherWidgetsFor(excludeId) {
        var out = [];
        var list = screenWidgets || [];
        for (var i = 0; i < list.length; i++) {
            var w = list[i];
            if (!w || w.id === excludeId)
                continue;
            out.push({
                "cx": Number(w.x) * monW,
                "cy": Number(w.y) * monH
            });
        }
        return out;
    }

    function _guideLabel(kind) {
        if (kind === "center") return qsTr("Center");
        if (kind === "bar") return qsTr("Bar");
        if (kind === "dock") return qsTr("Dock");
        if (kind === "margin") return qsTr("Margin");
        if (kind === "widget") return qsTr("Align");
        return "";
    }

    Item {
        id: keyboardHost
        anchors.fill: parent
        focus: layerWin.isEditingHere

        Keys.onPressed: (event) => {
            if (!layerWin.isEditingHere)
                return;

            // Escape ladder: close menu -> cancel gesture -> clear selection -> exit Edit Mode
            if (event.key === Qt.Key_Escape) {
                if (DesktopWidgetService.handleEscape())
                    event.accepted = true;
                return;
            }

            // Ctrl+Z / Ctrl+Shift+Z (Undo / Redo)
            if (event.key === Qt.Key_Z && (event.modifiers & Qt.ControlModifier)) {
                event.accepted = true;
                if (event.isAutoRepeat)
                    return;
                if (event.modifiers & Qt.ShiftModifier)
                    DesktopWidgetService.redo();
                else
                    DesktopWidgetService.undo();
                return;
            }

            // Ctrl+D (Duplicate selected widget)
            if (event.key === Qt.Key_D && (event.modifiers & Qt.ControlModifier) && DesktopWidgetService.selectedWidgetId !== "") {
                event.accepted = true;
                if (!event.isAutoRepeat)
                    DesktopWidgetService.duplicateWidget(DesktopWidgetService.selectedWidgetId);
                return;
            }

            // Delete / Backspace (Remove selected widget, bar applet, or unpin selected dock app)
            if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                if (DesktopWidgetService.selectedWidgetId !== "") {
                    event.accepted = true;
                    if (!event.isAutoRepeat)
                        DesktopWidgetService.removeWidget(DesktopWidgetService.selectedWidgetId);
                    return;
                }
                if (DesktopWidgetService.selectedBarAppletId !== "") {
                    event.accepted = true;
                    if (!event.isAutoRepeat) {
                        var apInfo = DesktopWidgetService.getSelectedBarApplet();
                        if (apInfo)
                            DesktopWidgetService.removeBarAppletDiy(apInfo.zone, apInfo.item.id);
                    }
                    return;
                }
                if (DesktopWidgetService.selectedDockAppId !== "" && DesktopWidgetService.selectedDockAppPinned) {
                    event.accepted = true;
                    if (!event.isAutoRepeat)
                        DesktopWidgetService.unpinDockAppDiy(DesktopWidgetService.selectedDockAppId);
                    return;
                }
            }

            // Arrow keys nudge selected widget, or reorder selected bar applet / pinned dock app
            if (DesktopWidgetService.selectedWidgetId !== "") {
                var stepPx = (event.modifiers & Qt.ShiftModifier) ? 12 : 2;
                var dx = 0;
                var dy = 0;
                if (event.key === Qt.Key_Left) dx = -stepPx;
                else if (event.key === Qt.Key_Right) dx = stepPx;
                else if (event.key === Qt.Key_Up) dy = -stepPx;
                else if (event.key === Qt.Key_Down) dy = stepPx;
                if (dx !== 0 || dy !== 0) {
                    DesktopWidgetService.nudgeSelectedWidget(dx / Math.max(1, layerWin.monW), dy / Math.max(1, layerWin.monH));
                    event.accepted = true;
                }
            } else if (DesktopWidgetService.selectedBarAppletId !== "") {
                var apDelta = (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                    ? -1
                    : ((event.key === Qt.Key_Right || event.key === Qt.Key_Down) ? 1 : 0);
                if (apDelta !== 0) {
                    DesktopWidgetService.stepBarAppletDiy(DesktopWidgetService.selectedBarZone, DesktopWidgetService.selectedBarAppletId, apDelta);
                    event.accepted = true;
                }
            } else if (DesktopWidgetService.selectedDockAppId !== "" && DesktopWidgetService.selectedDockAppPinned) {
                var dockDelta = (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                    ? -1
                    : ((event.key === Qt.Key_Right || event.key === Qt.Key_Down) ? 1 : 0);
                if (dockDelta !== 0) {
                    DesktopWidgetService.stepDockPinnedAppDiy(DesktopWidgetService.selectedDockAppId, dockDelta);
                    event.accepted = true;
                }
            }
        }

        // Unscaled live wallpaper texture sampled by EditModeCard's MultiEffect blur (loaded only while editing)
        Image {
            id: blurWallpaperSource
            anchors.fill: parent
            source: layerWin.editProgress > 0.001 ? Config.wallpaperUrl : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
            asynchronous: false
            smooth: true
            mipmap: true
            visible: false
        }

        // LAYER 1 (z: 5): Shrunk live wallpaper + subtle dot lattice grid
        Item {
            id: wallpaperTransformLayer
            anchors.fill: parent
            z: 5
            visible: layerWin.editProgress > 0.001
            transform: Matrix4x4 { matrix: layerWin.editMatrix }

            Image {
                anchors.fill: parent
                source: layerWin.editProgress > 0.001 ? Config.wallpaperUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
                asynchronous: false
                smooth: true
                mipmap: true
            }

            // Subtle Material 3 Dot Lattice Grid (drawn inside the card when Snap is active)
            Canvas {
                id: dotLattice
                anchors.fill: parent
                visible: layerWin.editProgress > 0.01 && DesktopWidgetService.snapEnabled
                opacity: layerWin.editProgress * 0.42
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    var step = 28;
                    ctx.fillStyle = Qt.alpha(Colors.cfg.textBright, 0.55);
                    for (var gx = step; gx < width; gx += step) {
                        for (var gy = step; gy < height; gy += step) {
                            ctx.beginPath();
                            ctx.arc(gx, gy, 1.35, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }
        }

        // LAYER 2 (z: 10): Inverted-mask blurred wallpaper surround + soft shadow pool + rounded card edge
        Loader {
            id: editCardLoader
            anchors.fill: parent
            z: 10
            enabled: false
            active: layerWin.editProgress > 0.001
            opacity: Math.max(0, Math.min(1, layerWin.editProgress))
            sourceComponent: EditModeCard {
                wallpaperLayer: blurWallpaperSource
                card: layerWin.editCard
                cardRadius: layerWin.editCardRadius
            }
        }

        // LAYER 3 (z: 20): Interactive Real Desktop Widgets + Magnetic Alignment Guides
        // Uses the EXACT SAME editMatrix as the wallpaper so coordinates stay 100% locked across 0..1!
        Item {
            id: desktopCanvas
            anchors.fill: parent
            z: 20
            transform: Matrix4x4 { matrix: layerWin.editMatrix }

            // Captures free-desktop right-click (outside DIY) and empty-click clearSelection (inside DIY)
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: (mouse) => {
                    if (layerWin.isEditingHere) {
                        DesktopWidgetService.closeWidgetMenu();
                        if (DesktopWidgetService.diyFocusTarget === "dock" && DesktopWidgetService.selectedDockAppId !== "") {
                            DesktopWidgetService.selectedDockAppId = "";
                            DesktopWidgetService.selectedDockAppPinned = false;
                        } else if (DesktopWidgetService.diyFocusTarget === "bar" && DesktopWidgetService.selectedBarAppletId !== "") {
                            DesktopWidgetService.selectedBarAppletId = "";
                            DesktopWidgetService.selectedBarZone = "";
                            DesktopWidgetService.appletConfigPopoverOpen = false;
                        } else {
                            DesktopWidgetService.clearSelection();
                            DesktopWidgetService.focusDesktop();
                        }
                        keyboardHost.forceActiveFocus();
                        return;
                    }
                    if (mouse.button === Qt.RightButton) {
                        var scrPt = mapToItem(keyboardHost, mouse.x, mouse.y);
                        DesktopWidgetService.openContextMenu(layerWin.screenName, scrPt.x, scrPt.y);
                    } else {
                        DesktopWidgetService.closeContextMenu();
                        if (MenuService.hasOpenMenu)
                            MenuService.closeAll();
                    }
                }
            }

            Item {
                id: widgetsOpacityHost
                anchors.fill: parent
                opacity: (layerWin.isEditingHere && DesktopWidgetService.diyFocusTarget !== "desktop") ? 0.45 : 1.0

                Behavior on opacity {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                Repeater {
                    model: layerWin.screenWidgetIds

                    delegate: DesktopWidgetItem {
                        required property string modelData
                        widgetData: {
                            var _rev = DesktopWidgetService.dataRevision;
                            return DesktopWidgetService.getWidgetById(modelData);
                        }
                        canvasWidth: layerWin.monW
                        canvasHeight: layerWin.monH
                        canvasContainer: desktopCanvas
                        editable: layerWin.isEditingHere
                        selected: layerWin.isEditingHere && DesktopWidgetService.selectedWidgetId === modelData
                        uiCompensation: 1.0 / Math.max(0.45, layerWin.editTransform.scale)
                        layoutMetrics: DesktopWidgetService.layoutMetricsFor(layerWin.screenName)
                        otherWidgets: layerWin._otherWidgetsFor(modelData)
                        onSnapGuidesChanged: (vList, hList) => {
                            DesktopWidgetService.setActiveSnapGuides(vList, hList);
                        }
                        onWidgetMenuRequested: (wId, canvasX, canvasY) => {
                            var scrPt = EditMath.screenPointFromCanvas(layerWin.editViewport, layerWin.editProgress, canvasX, canvasY);
                            DesktopWidgetService.openWidgetMenu(wId, layerWin.screenName, scrPt.x, scrPt.y);
                        }
                    }
                }
            }

            // Smart Magnetic Guide Lines in primary color (visible during widget drag or tray drag)
            Item {
                id: snapGuidesLayer
                anchors.fill: parent
                z: 80
                enabled: false
                visible: layerWin.isEditingHere

                Repeater {
                    model: DesktopWidgetService.activeVGuides

                    delegate: Item {
                        required property var modelData
                        x: modelData.pos
                        y: 0
                        width: Math.max(2, Math.round(2 / Math.max(0.45, layerWin.editTransform.scale)))
                        height: desktopCanvas.height

                        Rectangle {
                            anchors.fill: parent
                            color: Qt.alpha(Colors.cfg.primary, 0.94)
                        }

                        Rectangle {
                            visible: layerWin._guideLabel(modelData.kind) !== ""
                            anchors.top: parent.top
                            anchors.topMargin: Math.round(Config.barPosition === "top" ? (DesktopWidgetService.realBarExtent() + 14) : 14)
                            anchors.left: parent.right
                            anchors.leftMargin: Math.round(6 / Math.max(0.45, layerWin.editTransform.scale))
                            implicitWidth: vLbl.implicitWidth + Math.round(14 / Math.max(0.45, layerWin.editTransform.scale))
                            implicitHeight: Math.round(22 / Math.max(0.45, layerWin.editTransform.scale))
                            width: implicitWidth
                            height: implicitHeight
                            radius: Math.round(height / 2)
                            color: Colors.cfg.primary

                            Text {
                                id: vLbl
                                anchors.centerIn: parent
                                text: layerWin._guideLabel(modelData.kind)
                                font.family: "Google Sans"
                                font.pixelSize: Math.max(10, Math.round(11 / Math.max(0.45, layerWin.editTransform.scale)))
                                font.bold: true
                                color: Colors.cfg.on_primary
                            }
                        }
                    }
                }

                Repeater {
                    model: DesktopWidgetService.activeHGuides

                    delegate: Item {
                        required property var modelData
                        x: 0
                        y: modelData.pos
                        width: desktopCanvas.width
                        height: Math.max(2, Math.round(2 / Math.max(0.45, layerWin.editTransform.scale)))

                        Rectangle {
                            anchors.fill: parent
                            color: Qt.alpha(Colors.cfg.primary, 0.94)
                        }

                        Rectangle {
                            visible: layerWin._guideLabel(modelData.kind) !== ""
                            anchors.left: parent.left
                            anchors.leftMargin: Math.round(Config.barPosition === "left" ? (DesktopWidgetService.realBarExtent() + 14) : 14)
                            anchors.bottom: parent.top
                            anchors.bottomMargin: Math.round(6 / Math.max(0.45, layerWin.editTransform.scale))
                            implicitWidth: hLbl.implicitWidth + Math.round(14 / Math.max(0.45, layerWin.editTransform.scale))
                            implicitHeight: Math.round(22 / Math.max(0.45, layerWin.editTransform.scale))
                            width: implicitWidth
                            height: implicitHeight
                            radius: Math.round(height / 2)
                            color: Colors.cfg.primary

                            Text {
                                id: hLbl
                                anchors.centerIn: parent
                                text: layerWin._guideLabel(modelData.kind)
                                font.family: "Google Sans"
                                font.pixelSize: Math.max(10, Math.round(11 / Math.max(0.45, layerWin.editTransform.scale)))
                                font.bold: true
                                color: Colors.cfg.on_primary
                            }
                        }
                    }
                }
            }

            // Valid Edge Drop-Zone Highlights when dragging Bar or Dock between screen edges
            Item {
                id: edgeDropZonesLayer
                anchors.fill: parent
                z: 85
                enabled: false
                visible: layerWin.isEditingHere && DesktopWidgetService.edgeDragTarget !== ""

                readonly property real uiComp: 1.0 / Math.max(0.45, layerWin.editTransform.scale)
                readonly property string targetLabel: DesktopWidgetService.edgeDragTarget === "bar" ? qsTr("Bar") : qsTr("Dock")
                readonly property int bandThick: Math.round((DesktopWidgetService.edgeDragTarget === "bar" ? 64 : 84) * uiComp)

                Repeater {
                    model: [
                        { "id": "top", "label": qsTr("Top") },
                        { "id": "bottom", "label": qsTr("Bottom") },
                        { "id": "left", "label": qsTr("Left") },
                        { "id": "right", "label": qsTr("Right") }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isHot: DesktopWidgetService.hoveredDropEdge === modelData.id
                        readonly property bool isHoriz: modelData.id === "top" || modelData.id === "bottom"
                        readonly property int insetPad: Math.round(14 * edgeDropZonesLayer.uiComp)
                        readonly property int endClear: Math.round(edgeDropZonesLayer.bandThick + 22 * edgeDropZonesLayer.uiComp)

                        x: modelData.id === "right"
                            ? (desktopCanvas.width - edgeDropZonesLayer.bandThick - insetPad)
                            : (modelData.id === "left" ? insetPad : endClear)
                        y: modelData.id === "bottom"
                            ? (desktopCanvas.height - edgeDropZonesLayer.bandThick - insetPad)
                            : (modelData.id === "top" ? insetPad : endClear)
                        width: isHoriz ? Math.max(120, desktopCanvas.width - endClear * 2) : edgeDropZonesLayer.bandThick
                        height: isHoriz ? edgeDropZonesLayer.bandThick : Math.max(120, desktopCanvas.height - endClear * 2)
                        radius: Math.round(16 * edgeDropZonesLayer.uiComp)
                        color: isHot
                            ? Qt.alpha(Colors.cfg.primary, 0.34)
                            : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.42)
                        border.width: Math.max(2, Math.round((isHot ? 3 : 1.5) * edgeDropZonesLayer.uiComp))
                        border.color: isHot
                            ? Colors.cfg.primary
                            : Qt.alpha(Colors.cfg.textBright, 0.28)

                        Behavior on color { ColorAnimation { duration: 110 } }

                        Rectangle {
                            anchors.centerIn: parent
                            implicitWidth: edgeZoneLbl.implicitWidth + Math.round(24 * edgeDropZonesLayer.uiComp)
                            implicitHeight: Math.round(30 * edgeDropZonesLayer.uiComp)
                            width: implicitWidth
                            height: implicitHeight
                            radius: Math.round(height / 2)
                            color: isHot ? Colors.cfg.primary : Qt.alpha(Colors.m3SurfaceContainer, 0.90)

                            Text {
                                id: edgeZoneLbl
                                anchors.centerIn: parent
                                text: isHot
                                    ? qsTr("Move %1 to %2").arg(edgeDropZonesLayer.targetLabel).arg(modelData.label)
                                    : modelData.label
                                font.family: "Google Sans"
                                font.pixelSize: Math.max(11, Math.round(12 * edgeDropZonesLayer.uiComp))
                                font.bold: true
                                color: isHot ? Colors.cfg.on_primary : Colors.cfg.textBright
                            }
                        }
                    }
                }
            }
        }
    }
}
