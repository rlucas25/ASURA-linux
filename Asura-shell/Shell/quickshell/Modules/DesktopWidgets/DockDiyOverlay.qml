import QtQuick
import qs.Asura
import qs.Services
import "EditModeMath.js" as EditMath

Item {
    id: dockOverlay

    required property bool isVertical
    required property bool isEditingHere
    required property string dockPosition
    required property int capsulePad
    required property int tileSize
    required property int iconSpacing
    required property real pinnedStartOffset
    required property real runningStartOffset
    required property real flickOffset
    required property var editCardGeom
    required property var editViewport
    required property real editProgress
    required property real uiCompensation
    required property var screenRef
    property bool trayDropHovered: false

    visible: isEditingHere
    z: 30

    readonly property bool dockFocused: DesktopWidgetService.diyFocusTarget === "dock"
    readonly property bool externalDragging: isEditingHere && DesktopWidgetService.externalDockDragActive
    property string dragMode: "none" // "none" | "edge" | "app"
    property var pressedApp: null // { appId, name, icon, pinned, index }
    property int dropTargetIndex: -1
    property real insertLinePos: -1
    property real externalInsertLinePos: -1
    property real dragPointerLocalX: 0
    property real dragPointerLocalY: 0
    property bool pendingUnpin: false
    property var _dragBeforeSnap: null
    property bool _dragMutated: false
    property real _lastLiveMovePos: -9999

    readonly property real activeIndicatorPos: externalDragging
        ? externalInsertLinePos
        : ((dragMode === "app" && !pendingUnpin) ? insertLinePos : -1)

    function _findPinnedIndex(appId) {
        var norm = DockService._normId(appId);
        var pinned = DockService.pinnedItems || [];
        for (var i = 0; i < pinned.length; i++) {
            if (pinned[i] && (DockService._normId(pinned[i].appId) === norm || DockService._normId(pinned[i].key) === norm))
                return i;
        }
        return -1;
    }

    function _hitTestSlot(lx, ly) {
        var pos = (isVertical ? ly : lx) - capsulePad + flickOffset;
        var step = tileSize + iconSpacing;
        var pinned = DockService.pinnedItems || [];
        for (var i = 0; i < pinned.length; i++) {
            var s0 = pinnedStartOffset + i * step;
            if (pos >= (s0 - 3) && pos <= (s0 + tileSize + 3)) {
                return {
                    "appId": pinned[i].appId,
                    "name": pinned[i].name,
                    "icon": pinned[i].icon || "",
                    "pinned": true,
                    "index": i
                };
            }
        }
        var running = DockService.runningUnpinnedItems || [];
        for (var j = 0; j < running.length; j++) {
            var r0 = runningStartOffset + j * step;
            if (pos >= (r0 - 3) && pos <= (r0 + tileSize + 3)) {
                return {
                    "appId": running[j].appId,
                    "name": running[j].name,
                    "icon": running[j].icon || "",
                    "pinned": false,
                    "index": j
                };
            }
        }
        return null;
    }

    function _computeInsertTarget(lx, ly) {
        var pinned = DockService.pinnedItems || [];
        var pos = (isVertical ? ly : lx) - capsulePad + flickOffset;
        var res = EditMath.resolveDockInsertIndex(pinned.length, pinnedStartOffset, tileSize, iconSpacing, pos);
        var indLocal = Math.max(4, Math.min((isVertical ? height : width) - 4, capsulePad - flickOffset + res.indicator));
        return { "index": res.index, "indicator": indLocal };
    }

    function _computeReorderTarget(lx, ly, curIdx) {
        var pinned = DockService.pinnedItems || [];
        if (pinned.length === 0)
            return { "index": 0, "indicator": -1 };
        var pos = (isVertical ? ly : lx) - capsulePad + flickOffset;
        var step = tileSize + iconSpacing;
        var rel = pos - pinnedStartOffset;
        var rawIdx = Math.floor((rel + step * 0.5) / Math.max(1, step));
        var clamped = Math.max(0, Math.min(pinned.length - 1, rawIdx));
        var edgeCoord = capsulePad - flickOffset + pinnedStartOffset + clamped * step;
        if (clamped > curIdx)
            edgeCoord += tileSize + 2;
        else
            edgeCoord -= 2;
        return {
            "index": clamped,
            "indicator": Math.max(4, Math.min((isVertical ? height : width) - 4, edgeCoord))
        };
    }

    function _updateExternalTrayDrop() {
        if (!externalDragging) {
            externalInsertLinePos = -1;
            return;
        }
        var lx = DesktopWidgetService.externalDragCanvasX - dockOverlay.x;
        var ly = DesktopWidgetService.externalDragCanvasY - dockOverlay.y;
        var res = _computeInsertTarget(lx, ly);
        DesktopWidgetService.resolvedDockDropIndex = res.index;
        externalInsertLinePos = res.indicator;
    }

    function _perpendicularDistance(lx, ly) {
        if (isVertical) {
            if (lx < 0) return -lx;
            if (lx > width) return lx - width;
            return 0;
        }
        if (ly < 0) return -ly;
        if (ly > height) return ly - height;
        return 0;
    }

    function _cancelGesture() {
        if (_dragMutated && _dragBeforeSnap) {
            DesktopWidgetService._applyStateSnapshot(_dragBeforeSnap);
        }
        dragMode = "none";
        pressedApp = null;
        dropTargetIndex = -1;
        insertLinePos = -1;
        pendingUnpin = false;
        _dragBeforeSnap = null;
        _dragMutated = false;
        _lastLiveMovePos = -9999;
        if (DesktopWidgetService.edgeDragTarget === "dock") {
            DesktopWidgetService.edgeDragTarget = "";
            DesktopWidgetService.hoveredDropEdge = "";
        }
    }

    function _syncSelectedItemScreenAnchor() {
        if (!isEditingHere || DesktopWidgetService.selectedDockAppId === "")
            return;
        var capScreen = EditMath.transformRect(editViewport, editProgress, {
            "x": dockOverlay.x,
            "y": dockOverlay.y,
            "width": dockOverlay.width,
            "height": dockOverlay.height
        });
        DesktopWidgetService.selectedDockCapsuleScreenRect = Qt.rect(capScreen.x, capScreen.y, capScreen.width, capScreen.height);

        var info = DesktopWidgetService.getSelectedDockItem();
        var step = tileSize + iconSpacing;
        var localCx = dockOverlay.width * 0.5;
        var localCy = dockOverlay.height * 0.5;
        if (info) {
            var baseOff = info.pinned ? pinnedStartOffset : runningStartOffset;
            var axisCenter = capsulePad - flickOffset + baseOff + info.index * step + tileSize * 0.5;
            if (isVertical)
                localCy = axisCenter;
            else
                localCx = axisCenter;
        }
        var pt = EditMath.screenPointFromCanvas(editViewport, editProgress, dockOverlay.x + localCx, dockOverlay.y + localCy);
        DesktopWidgetService.selectedDockItemScreenX = pt.x;
        DesktopWidgetService.selectedDockItemScreenY = pt.y;
    }

    onXChanged: _syncSelectedItemScreenAnchor()
    onYChanged: _syncSelectedItemScreenAnchor()
    onWidthChanged: _syncSelectedItemScreenAnchor()
    onHeightChanged: _syncSelectedItemScreenAnchor()
    onEditProgressChanged: _syncSelectedItemScreenAnchor()
    onTileSizeChanged: _syncSelectedItemScreenAnchor()
    onFlickOffsetChanged: _syncSelectedItemScreenAnchor()

    Connections {
        target: DesktopWidgetService
        function onCancelActiveGestureRequested() {
            dockOverlay._cancelGesture();
        }
        function onSelectedDockAppIdChanged() {
            dockOverlay._syncSelectedItemScreenAnchor();
        }
        function onExternalDockDragActiveChanged() {
            dockOverlay._updateExternalTrayDrop();
        }
        function onExternalDragCanvasXChanged() {
            if (dockOverlay.externalDragging)
                dockOverlay._updateExternalTrayDrop();
        }
        function onExternalDragCanvasYChanged() {
            if (dockOverlay.externalDragging)
                dockOverlay._updateExternalTrayDrop();
        }
    }

    Connections {
        target: DockService
        function onPinnedItemsChanged() {
            dockOverlay._syncSelectedItemScreenAnchor();
        }
        function onRunningUnpinnedItemsChanged() {
            dockOverlay._syncSelectedItemScreenAnchor();
        }
    }

    // Main Dock Selection & Hover Outline
    Rectangle {
        anchors.fill: parent
        radius: Math.min(Math.round(Math.min(width, height) / 2), Config.effectiveDockRadius)
        color: (dockOverlay.trayDropHovered || dockOverlay.externalDragging)
            ? Qt.alpha(Colors.cfg.primary, 0.20)
            : (dockOverlay.dockFocused
                ? Qt.alpha(Colors.cfg.primary, 0.08)
                : (dockDiyMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : "transparent"))
        border.width: (dockOverlay.dockFocused || dockOverlay.trayDropHovered || dockOverlay.externalDragging)
            ? Math.max(2, Math.round(2 * dockOverlay.uiCompensation))
            : (dockDiyMa.containsMouse ? Math.max(1, Math.round(1.5 * dockOverlay.uiCompensation)) : 0)
        border.color: (dockOverlay.dockFocused || dockOverlay.trayDropHovered || dockOverlay.externalDragging)
            ? Qt.alpha(Colors.cfg.primary, 0.94)
            : Qt.alpha(Colors.cfg.textBright, 0.42)

        Behavior on color { ColorAnimation { duration: 120 } }
    }

    // Smoothly Animated Insertion Line Indicator (for BOTH internal reorder and bottom-tray drops!)
    Rectangle {
        id: dockInsertIndicator
        visible: dockOverlay.activeIndicatorPos >= 0
        x: dockOverlay.isVertical ? 6 : Math.round(dockOverlay.activeIndicatorPos - width / 2)
        y: dockOverlay.isVertical ? Math.round(dockOverlay.activeIndicatorPos - height / 2) : 6
        width: dockOverlay.isVertical ? Math.max(8, dockOverlay.width - 12) : Math.max(4, Math.round(3.5 * dockOverlay.uiCompensation))
        height: dockOverlay.isVertical ? Math.max(4, Math.round(3.5 * dockOverlay.uiCompensation)) : Math.max(8, dockOverlay.height - 12)
        radius: 3
        color: Colors.cfg.primary

        Behavior on x {
            enabled: !dockOverlay.isVertical && dockInsertIndicator.visible
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }
        Behavior on y {
            enabled: dockOverlay.isVertical && dockInsertIndicator.visible
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }
    }

    // Floating dragged-app ghost pill (follows pointer freely; turns red "Drop to unpin" when pulled off Dock)
    Rectangle {
        visible: dockOverlay.dragMode === "app" && dockOverlay.pressedApp !== null
        x: Math.round(dockOverlay.dragPointerLocalX - width * 0.5)
        y: Math.round(dockOverlay.dragPointerLocalY - height * 0.5)
        implicitWidth: dockGhostRow.implicitWidth + Math.round(16 * dockOverlay.uiCompensation)
        implicitHeight: Math.round(32 * dockOverlay.uiCompensation)
        width: implicitWidth
        height: implicitHeight
        radius: Math.round(height / 2)
        color: dockOverlay.pendingUnpin ? Colors.cfg.error : Colors.cfg.primary
        opacity: 0.96
        z: 40

        Behavior on color { ColorAnimation { duration: 120 } }

        Row {
            id: dockGhostRow
            anchors.centerIn: parent
            spacing: Math.round(6 * dockOverlay.uiCompensation)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: dockOverlay.pendingUnpin ? "keep_off" : "apps"
                font.family: "Material Symbols Rounded"
                font.pixelSize: Math.max(14, Math.round(16 * dockOverlay.uiCompensation))
                color: dockOverlay.pendingUnpin ? "#ffffff" : Colors.cfg.on_primary
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: dockOverlay.pendingUnpin
                    ? qsTr("Drop to unpin")
                    : (dockOverlay.pressedApp ? dockOverlay.pressedApp.name : "")
                font.family: "Google Sans"
                font.pixelSize: Math.max(10, Math.round(12 * dockOverlay.uiCompensation))
                font.bold: true
                color: dockOverlay.pendingUnpin ? "#ffffff" : Colors.cfg.on_primary
            }
        }
    }

    MouseArea {
        id: dockDiyMa
        anchors.fill: parent
        enabled: dockOverlay.isEditingHere
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: dockOverlay.dragMode !== "none" ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        property real pressLocalX: 0
        property real pressLocalY: 0
        property real pressScreenX: 0
        property real pressScreenY: 0

        onPressed: (mouse) => {
            mouse.accepted = true;
            pressLocalX = mouse.x;
            pressLocalY = mouse.y;
            var scr = dockOverlay.screenRef ? dockDiyMa.mapToItem(dockOverlay.screenRef, mouse.x, mouse.y) : Qt.point(mouse.x, mouse.y);
            pressScreenX = scr.x;
            pressScreenY = scr.y;
            dockOverlay.dragPointerLocalX = mouse.x;
            dockOverlay.dragPointerLocalY = mouse.y;
            dockOverlay.pressedApp = dockOverlay._hitTestSlot(mouse.x, mouse.y);
            dockOverlay.dragMode = "none";
            dockOverlay.dropTargetIndex = -1;
            dockOverlay.insertLinePos = -1;
            dockOverlay.pendingUnpin = false;
            dockOverlay._dragBeforeSnap = null;
            dockOverlay._dragMutated = false;
            dockOverlay._lastLiveMovePos = -9999;
        }

        onPositionChanged: (mouse) => {
            if (!pressed)
                return;
            dockOverlay.dragPointerLocalX = mouse.x;
            dockOverlay.dragPointerLocalY = mouse.y;
            var dx = mouse.x - pressLocalX;
            var dy = mouse.y - pressLocalY;
            var scr = dockOverlay.screenRef ? dockDiyMa.mapToItem(dockOverlay.screenRef, mouse.x, mouse.y) : Qt.point(mouse.x, mouse.y);
            var sdx = scr.x - pressScreenX;
            var sdy = scr.y - pressScreenY;

            if (dockOverlay.dragMode === "none") {
                if (dockOverlay.pressedApp && dockOverlay.pressedApp.pinned) {
                    // Clean gesture separation (A4): dragging a pinned app ALWAYS drags that app
                    if (Math.sqrt(dx * dx + dy * dy) > 6) {
                        dockOverlay.dragMode = "app";
                        dockOverlay._dragBeforeSnap = DesktopWidgetService.snapshotState();
                        dockOverlay._dragMutated = false;
                        DesktopWidgetService.selectDockApp(dockOverlay.pressedApp.appId, true);
                    }
                } else {
                    // Dragging empty Dock space moves the Dock to another edge
                    if (Math.sqrt(sdx * sdx + sdy * sdy) > 8) {
                        dockOverlay.dragMode = "edge";
                    }
                }
            }

            if (dockOverlay.dragMode === "edge") {
                if (DesktopWidgetService.diyFocusTarget !== "dock")
                    DesktopWidgetService.focusDock();
                DesktopWidgetService.edgeDragTarget = "dock";
                DesktopWidgetService.hoveredDropEdge = EditMath.nearestEdge(dockOverlay.editCardGeom, scr.x, scr.y);
            } else if (dockOverlay.dragMode === "app" && dockOverlay.pressedApp && dockOverlay.pressedApp.pinned) {
                var perpDist = dockOverlay._perpendicularDistance(mouse.x, mouse.y);
                if (!dockOverlay.pendingUnpin && perpDist > 52) {
                    dockOverlay.pendingUnpin = true;
                    dockOverlay.insertLinePos = -1;
                } else if (dockOverlay.pendingUnpin && perpDist < 40) {
                    dockOverlay.pendingUnpin = false;
                }

                if (!dockOverlay.pendingUnpin) {
                    var curIdx = dockOverlay._findPinnedIndex(dockOverlay.pressedApp.appId);
                    var target = dockOverlay._computeReorderTarget(mouse.x, mouse.y, curIdx >= 0 ? curIdx : dockOverlay.pressedApp.index);
                    dockOverlay.dropTargetIndex = target.index;
                    dockOverlay.insertLinePos = target.indicator;

                    var axisPos = dockOverlay.isVertical ? mouse.y : mouse.x;
                    if (curIdx >= 0 && target.index >= 0 && target.index !== curIdx && Math.abs(axisPos - dockOverlay._lastLiveMovePos) >= 6) {
                        DockService.movePinnedApp(curIdx, target.index);
                        dockOverlay.pressedApp.index = target.index;
                        dockOverlay._dragMutated = true;
                        dockOverlay._lastLiveMovePos = axisPos;
                    }
                }
            }
        }

        onReleased: (mouse) => {
            if (dockOverlay.dragMode === "edge") {
                var targetEdge = DesktopWidgetService.hoveredDropEdge || dockOverlay.dockPosition;
                DesktopWidgetService.commitEdgeMove("dock", targetEdge);
            } else if (dockOverlay.dragMode === "app" && dockOverlay.pressedApp && dockOverlay.pressedApp.pinned) {
                if (dockOverlay.pendingUnpin) {
                    if (dockOverlay._dragBeforeSnap)
                        DesktopWidgetService.pushUndoSnapshot(dockOverlay._dragBeforeSnap);
                    DockService.unpinApp(dockOverlay.pressedApp.appId);
                    var nextInfo = DesktopWidgetService.getSelectedDockItem();
                    if (nextInfo) {
                        DesktopWidgetService.selectedDockAppPinned = nextInfo.pinned;
                    } else {
                        DesktopWidgetService.selectedDockAppId = "";
                        DesktopWidgetService.selectedDockAppPinned = false;
                    }
                } else if (dockOverlay._dragMutated && dockOverlay._dragBeforeSnap) {
                    DesktopWidgetService.pushUndoSnapshot(dockOverlay._dragBeforeSnap);
                }
            } else {
                if (dockOverlay.pressedApp) {
                    var isSame = DesktopWidgetService.selectedDockAppId !== ""
                        && DockService._normId(DesktopWidgetService.selectedDockAppId) === DockService._normId(dockOverlay.pressedApp.appId);
                    if (isSame) {
                        DesktopWidgetService.selectedDockAppId = "";
                        DesktopWidgetService.selectedDockAppPinned = false;
                    } else {
                        DesktopWidgetService.selectDockApp(dockOverlay.pressedApp.appId, dockOverlay.pressedApp.pinned);
                    }
                } else {
                    DesktopWidgetService.focusDock();
                }
            }
            dockOverlay.dragMode = "none";
            dockOverlay.pressedApp = null;
            dockOverlay.dropTargetIndex = -1;
            dockOverlay.insertLinePos = -1;
            dockOverlay.pendingUnpin = false;
            dockOverlay._dragBeforeSnap = null;
            dockOverlay._dragMutated = false;
            dockOverlay._lastLiveMovePos = -9999;
        }

        onCanceled: dockOverlay._cancelGesture()
    }
}
