import QtQuick
import qs.Asura
import qs.Services
import "EditModeMath.js" as EditMath

Item {
    id: overlayRoot

    required property bool isVertical
    required property bool isEditingHere
    required property string barPosition
    required property var editViewport
    required property real editProgress
    required property var editCardGeom
    required property real uiCompensation
    required property var screenRef
    required property var leftLayout
    required property var centerLayout
    required property var rightLayout

    visible: isEditingHere
    z: 30

    readonly property bool barFocused: DesktopWidgetService.diyFocusTarget === "bar"
    readonly property bool externalDragging: isEditingHere && DesktopWidgetService.externalBarDragActive
    readonly property string activeDragZone: dragMode === "applet"
        ? dropTargetZone
        : (externalDragging ? DesktopWidgetService.resolvedBarDropZone : DesktopWidgetService.hoveredBarZone)
    readonly property bool showZoneBands: overlayRoot.barFocused || (dragMode === "applet" && !pendingRemove) || externalDragging || (DesktopWidgetService.hoveredBarZone !== "")

    property string dragMode: "none" // "none" | "edge" | "applet"
    property var pressedApplet: null // { zone, id, type, zoneIndex }
    property string dropTargetZone: ""
    property int dropTargetIndex: -1
    property real insertLinePos: -1
    property real externalInsertLinePos: -1
    property real dragPointerLocalX: 0
    property real dragPointerLocalY: 0
    property bool pendingRemove: false
    property var _dragBeforeSnap: null
    property bool _dragMutated: false
    property real _lastLiveMovePos: -9999

    readonly property real activeIndicatorPos: externalDragging
        ? externalInsertLinePos
        : ((dragMode === "applet" && !pendingRemove) ? insertLinePos : -1)

    function _zoneList(zone) {
        if (zone === "left") return BarAppletService.leftApplets || [];
        if (zone === "center") return BarAppletService.centerApplets || [];
        return BarAppletService.rightApplets || [];
    }

    function _findZoneIndex(zone, appletId) {
        var list = _zoneList(zone);
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === appletId)
                return i;
        }
        return -1;
    }

    function _collectZoneApplets(zone, layoutItem) {
        var out = [];
        if (!layoutItem || !layoutItem.children)
            return out;
        var kids = layoutItem.children;
        for (var i = 0; i < kids.length; i++) {
            var child = kids[i];
            if (!child || !child.visible || child.width <= 0 || child.height <= 0)
                continue;
            if (child.isGroup === true && child.groupContainer && child.groupContainer.children) {
                var gKids = child.groupContainer.children;
                for (var g = 0; g < gKids.length; g++) {
                    var loader = gKids[g];
                    if (!loader || !loader.visible || !loader.appletData || !loader.appletData.id)
                        continue;
                    var tl = loader.mapToItem(overlayRoot, 0, 0);
                    out.push({
                        "zone": zone,
                        "id": loader.appletData.id,
                        "type": BarAppletService.normalizeType(loader.appletData.type),
                        "zoneIndex": _findZoneIndex(zone, loader.appletData.id),
                        "x": tl.x,
                        "y": tl.y,
                        "width": Math.max(16, loader.width),
                        "height": Math.max(16, loader.height)
                    });
                }
            } else if (child.singleItem && child.singleItem.visible && child.singleItem.appletData && child.singleItem.appletData.id) {
                var sl = child.singleItem;
                var stl = sl.mapToItem(overlayRoot, 0, 0);
                out.push({
                    "zone": zone,
                    "id": sl.appletData.id,
                    "type": BarAppletService.normalizeType(sl.appletData.type),
                    "zoneIndex": _findZoneIndex(zone, sl.appletData.id),
                    "x": stl.x,
                    "y": stl.y,
                    "width": Math.max(16, sl.width),
                    "height": Math.max(16, sl.height)
                });
            }
        }
        return out;
    }

    function _collectAllApplets() {
        return [].concat(
            _collectZoneApplets("left", leftLayout),
            _collectZoneApplets("center", centerLayout),
            _collectZoneApplets("right", rightLayout)
        );
    }

    function _hitTestApplet(lx, ly) {
        var items = _collectAllApplets();
        var pad = 4;
        for (var i = 0; i < items.length; i++) {
            var it = items[i];
            if (lx >= (it.x - pad) && lx <= (it.x + it.width + pad)
                && ly >= (it.y - pad) && ly <= (it.y + it.height + pad)) {
                return it;
            }
        }
        return null;
    }

    function _buildZoneGeom(zone, layoutItem) {
        var raw = _collectZoneApplets(zone, layoutItem);
        var items = [];
        var minStart = Infinity;
        var maxEnd = -Infinity;
        for (var i = 0; i < raw.length; i++) {
            var r = raw[i];
            var st = isVertical ? r.y : r.x;
            var en = isVertical ? (r.y + r.height) : (r.x + r.width);
            if (st < minStart) minStart = st;
            if (en > maxEnd) maxEnd = en;
            items.push({ "start": st, "end": en, "zoneIndex": r.zoneIndex, "id": r.id });
        }
        items.sort(function(a, b) { return a.start - b.start; });
        return {
            "start": items.length > 0 ? minStart : 0,
            "end": items.length > 0 ? maxEnd : 0,
            "items": items,
            "listLen": _zoneList(zone).length
        };
    }

    function _computeAppletDropTarget(lx, ly) {
        var span = isVertical ? Math.max(1, height) : Math.max(1, width);
        var pos = isVertical ? ly : lx;
        var zonesGeom = {
            "left": _buildZoneGeom("left", leftLayout),
            "center": _buildZoneGeom("center", centerLayout),
            "right": _buildZoneGeom("right", rightLayout)
        };
        return EditMath.resolveBarZoneAndIndex(zonesGeom, pos, span);
    }

    function _updateExternalTrayDrop() {
        if (!externalDragging) {
            externalInsertLinePos = -1;
            return;
        }
        var lx = DesktopWidgetService.externalDragCanvasX - overlayRoot.x;
        var ly = DesktopWidgetService.externalDragCanvasY - overlayRoot.y;
        var drop = _computeAppletDropTarget(lx, ly);
        DesktopWidgetService.resolvedBarDropZone = drop.zone;
        DesktopWidgetService.resolvedBarDropIndex = drop.index;
        DesktopWidgetService.hoveredBarZone = drop.zone;
        externalInsertLinePos = drop.indicator;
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
        pressedApplet = null;
        dropTargetZone = "";
        dropTargetIndex = -1;
        insertLinePos = -1;
        pendingRemove = false;
        _dragBeforeSnap = null;
        _dragMutated = false;
        _lastLiveMovePos = -9999;
        if (DesktopWidgetService.edgeDragTarget === "bar") {
            DesktopWidgetService.edgeDragTarget = "";
            DesktopWidgetService.hoveredDropEdge = "";
        }
        DesktopWidgetService.hoveredBarZone = "";
    }

    Connections {
        target: DesktopWidgetService
        function onCancelActiveGestureRequested() {
            overlayRoot._cancelGesture();
        }
        function onExternalBarDragActiveChanged() {
            overlayRoot._updateExternalTrayDrop();
        }
        function onExternalDragCanvasXChanged() {
            if (overlayRoot.externalDragging)
                overlayRoot._updateExternalTrayDrop();
        }
        function onExternalDragCanvasYChanged() {
            if (overlayRoot.externalDragging)
                overlayRoot._updateExternalTrayDrop();
        }
    }

    // Main Bar Selection & Hover Outline
    Rectangle {
        anchors.fill: parent
        radius: Config.barInnerRadius(Math.min(width, height))
        color: overlayRoot.barFocused
            ? Qt.alpha(Colors.cfg.primary, 0.06)
            : (barDiyMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : "transparent")
        border.width: overlayRoot.barFocused
            ? Math.max(2, Math.round(2 * overlayRoot.uiCompensation))
            : (barDiyMa.containsMouse ? Math.max(1, Math.round(1.5 * overlayRoot.uiCompensation)) : 0)
        border.color: overlayRoot.barFocused
            ? Qt.alpha(Colors.cfg.primary, 0.85)
            : Qt.alpha(Colors.cfg.textBright, 0.42)

        Behavior on color { ColorAnimation { duration: 120 } }
    }

    // Subtle Capsule Region Divisions (Left / Center / Right) in Bar Mode + Hot Target Highlight on Drag
    Item {
        anchors.fill: parent
        visible: overlayRoot.showZoneBands

        Repeater {
            model: ["left", "center", "right"]

            delegate: Rectangle {
                required property string modelData
                required property int index
                readonly property bool isDraggingAny: (overlayRoot.dragMode === "applet" && !overlayRoot.pendingRemove) || overlayRoot.externalDragging || (DesktopWidgetService.hoveredBarZone !== "")
                readonly property bool isHot: isDraggingAny && overlayRoot.activeDragZone === modelData
                x: overlayRoot.isVertical ? 3 : (index * (overlayRoot.width / 3.0) + 3)
                y: overlayRoot.isVertical ? (index * (overlayRoot.height / 3.0) + 3) : 3
                width: overlayRoot.isVertical ? Math.max(4, overlayRoot.width - 6) : Math.max(4, (overlayRoot.width / 3.0) - 6)
                height: overlayRoot.isVertical ? Math.max(4, (overlayRoot.height / 3.0) - 6) : Math.max(4, overlayRoot.height - 6)
                radius: Math.min(Math.round(Math.min(width, height) / 2), Config.barInnerRadius(Math.min(width, height)))
                color: isHot
                    ? Qt.alpha(Colors.cfg.primary, 0.28)
                    : Qt.alpha(Colors.cfg.textBright, isDraggingAny ? 0.06 : 0.04)
                border.width: isHot
                    ? Math.max(2, Math.round(2 * overlayRoot.uiCompensation))
                    : Math.max(1, Math.round(1 * overlayRoot.uiCompensation))
                border.color: isHot
                    ? Colors.cfg.primary
                    : Qt.alpha(Colors.cfg.textBright, 0.16)

                Behavior on color { ColorAnimation { duration: 110 } }
                Behavior on border.color { ColorAnimation { duration: 110 } }
            }
        }
    }

    // Smoothly Animated Insertion Line Indicator (for BOTH internal reorder and bottom-tray drops!)
    Rectangle {
        id: insertIndicator
        visible: overlayRoot.activeIndicatorPos >= 0
        x: overlayRoot.isVertical ? 3 : Math.round(overlayRoot.activeIndicatorPos - width / 2)
        y: overlayRoot.isVertical ? Math.round(overlayRoot.activeIndicatorPos - height / 2) : 3
        width: overlayRoot.isVertical ? Math.max(6, overlayRoot.width - 6) : Math.max(4, Math.round(3.5 * overlayRoot.uiCompensation))
        height: overlayRoot.isVertical ? Math.max(4, Math.round(3.5 * overlayRoot.uiCompensation)) : Math.max(6, overlayRoot.height - 6)
        radius: 3
        color: Colors.cfg.primary

        Behavior on x {
            enabled: !overlayRoot.isVertical && insertIndicator.visible
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }
        Behavior on y {
            enabled: overlayRoot.isVertical && insertIndicator.visible
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }
    }

    // Floating dragged-applet ghost pill (follows pointer freely; turns red "Drop to remove" when pulled off Bar)
    Rectangle {
        visible: overlayRoot.dragMode === "applet" && overlayRoot.pressedApplet !== null
        x: Math.round(overlayRoot.dragPointerLocalX - width * 0.5)
        y: Math.round(overlayRoot.dragPointerLocalY - height * 0.5)
        implicitWidth: dragGhostRow.implicitWidth + Math.round(16 * overlayRoot.uiCompensation)
        implicitHeight: Math.round(28 * overlayRoot.uiCompensation)
        width: implicitWidth
        height: implicitHeight
        radius: Math.round(height / 2)
        color: overlayRoot.pendingRemove ? Colors.cfg.error : Colors.cfg.primary
        opacity: 0.96
        z: 40

        Behavior on color { ColorAnimation { duration: 120 } }

        Row {
            id: dragGhostRow
            anchors.centerIn: parent
            spacing: Math.round(6 * overlayRoot.uiCompensation)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: overlayRoot.pendingRemove
                    ? "delete"
                    : (overlayRoot.pressedApplet ? BarAppletService.getAppletInfo(overlayRoot.pressedApplet.type).icon : "")
                font.family: "Material Symbols Rounded"
                font.pixelSize: Math.max(13, Math.round(15 * overlayRoot.uiCompensation))
                color: overlayRoot.pendingRemove ? "#ffffff" : Colors.cfg.on_primary
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: overlayRoot.pendingRemove
                    ? qsTr("Drop to remove")
                    : (overlayRoot.pressedApplet ? BarAppletService.getAppletInfo(overlayRoot.pressedApplet.type).name : "")
                font.family: "Google Sans"
                font.pixelSize: Math.max(10, Math.round(11 * overlayRoot.uiCompensation))
                font.bold: true
                color: overlayRoot.pendingRemove ? "#ffffff" : Colors.cfg.on_primary
            }
        }
    }

    MouseArea {
        id: barDiyMa
        anchors.fill: parent
        enabled: overlayRoot.isEditingHere
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: overlayRoot.dragMode !== "none" ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        property real pressLocalX: 0
        property real pressLocalY: 0
        property real pressScreenX: 0
        property real pressScreenY: 0

        onPressed: (mouse) => {
            mouse.accepted = true;
            pressLocalX = mouse.x;
            pressLocalY = mouse.y;
            var scr = overlayRoot.screenRef ? barDiyMa.mapToItem(overlayRoot.screenRef, mouse.x, mouse.y) : Qt.point(mouse.x, mouse.y);
            pressScreenX = scr.x;
            pressScreenY = scr.y;
            overlayRoot.dragPointerLocalX = mouse.x;
            overlayRoot.dragPointerLocalY = mouse.y;
            overlayRoot.pressedApplet = overlayRoot._hitTestApplet(mouse.x, mouse.y);
            overlayRoot.dragMode = "none";
            overlayRoot.dropTargetZone = "";
            overlayRoot.dropTargetIndex = -1;
            overlayRoot.insertLinePos = -1;
            overlayRoot.pendingRemove = false;
            overlayRoot._dragBeforeSnap = null;
            overlayRoot._dragMutated = false;
            overlayRoot._lastLiveMovePos = -9999;
        }

        onPositionChanged: (mouse) => {
            if (!pressed)
                return;
            overlayRoot.dragPointerLocalX = mouse.x;
            overlayRoot.dragPointerLocalY = mouse.y;
            var dx = mouse.x - pressLocalX;
            var dy = mouse.y - pressLocalY;
            var scr = overlayRoot.screenRef ? barDiyMa.mapToItem(overlayRoot.screenRef, mouse.x, mouse.y) : Qt.point(mouse.x, mouse.y);
            var sdx = scr.x - pressScreenX;
            var sdy = scr.y - pressScreenY;

            if (overlayRoot.dragMode === "none") {
                if (overlayRoot.pressedApplet !== null) {
                    // Clean gesture separation (A4): dragging over an applet ALWAYS drags that applet
                    if (Math.sqrt(dx * dx + dy * dy) > 6) {
                        overlayRoot.dragMode = "applet";
                        overlayRoot._dragBeforeSnap = DesktopWidgetService.snapshotState();
                        overlayRoot._dragMutated = false;
                        DesktopWidgetService.selectBarApplet(overlayRoot.pressedApplet.zone, overlayRoot.pressedApplet.id);
                    }
                } else {
                    // Dragging empty Bar space moves the Bar to another edge
                    if (Math.sqrt(sdx * sdx + sdy * sdy) > 8) {
                        overlayRoot.dragMode = "edge";
                    }
                }
            }

            if (overlayRoot.dragMode === "edge") {
                if (DesktopWidgetService.diyFocusTarget !== "bar")
                    DesktopWidgetService.focusBar();
                DesktopWidgetService.edgeDragTarget = "bar";
                DesktopWidgetService.hoveredDropEdge = EditMath.nearestEdge(overlayRoot.editCardGeom, scr.x, scr.y);
            } else if (overlayRoot.dragMode === "applet" && overlayRoot.pressedApplet) {
                var perpDist = overlayRoot._perpendicularDistance(mouse.x, mouse.y);
                if (!overlayRoot.pendingRemove && perpDist > 44) {
                    overlayRoot.pendingRemove = true;
                    overlayRoot.insertLinePos = -1;
                    DesktopWidgetService.hoveredBarZone = "";
                } else if (overlayRoot.pendingRemove && perpDist < 34) {
                    overlayRoot.pendingRemove = false;
                }

                if (!overlayRoot.pendingRemove) {
                    var drop = overlayRoot._computeAppletDropTarget(mouse.x, mouse.y);
                    overlayRoot.dropTargetZone = drop.zone;
                    overlayRoot.dropTargetIndex = drop.index;
                    overlayRoot.insertLinePos = drop.indicator;
                    DesktopWidgetService.hoveredBarZone = drop.zone;

                    // Live real-time reordering with ±6px hysteresis so neighbors slide smoothly apart
                    var axisPos = overlayRoot.isVertical ? mouse.y : mouse.x;
                    var curZone = overlayRoot.pressedApplet.zone;
                    var curIdx = overlayRoot._findZoneIndex(curZone, overlayRoot.pressedApplet.id);
                    var wouldMove = (curIdx >= 0) && (drop.zone !== curZone || (drop.index !== curIdx && drop.index !== curIdx + 1));
                    if (wouldMove && Math.abs(axisPos - overlayRoot._lastLiveMovePos) >= 6) {
                        BarAppletService.dropMove(curZone, curIdx, overlayRoot.pressedApplet.id, drop.zone, drop.index);
                        overlayRoot.pressedApplet.zone = drop.zone;
                        overlayRoot.pressedApplet.zoneIndex = overlayRoot._findZoneIndex(drop.zone, overlayRoot.pressedApplet.id);
                        DesktopWidgetService.selectedBarZone = drop.zone;
                        overlayRoot._dragMutated = true;
                        overlayRoot._lastLiveMovePos = axisPos;
                    }
                }
            }
        }

        onReleased: (mouse) => {
            if (overlayRoot.dragMode === "edge") {
                var targetEdge = DesktopWidgetService.hoveredDropEdge || overlayRoot.barPosition;
                DesktopWidgetService.commitEdgeMove("bar", targetEdge);
            } else if (overlayRoot.dragMode === "applet" && overlayRoot.pressedApplet) {
                var ap = overlayRoot.pressedApplet;
                DesktopWidgetService.hoveredBarZone = "";
                if (overlayRoot.pendingRemove) {
                    if (overlayRoot._dragBeforeSnap)
                        DesktopWidgetService.pushUndoSnapshot(overlayRoot._dragBeforeSnap);
                    BarAppletService.removeApplet(ap.zone, ap.id);
                    if (DesktopWidgetService.selectedBarAppletId === ap.id) {
                        DesktopWidgetService.selectedBarAppletId = "";
                        DesktopWidgetService.selectedBarZone = "";
                        DesktopWidgetService.appletConfigPopoverOpen = false;
                    }
                } else if (overlayRoot._dragMutated && overlayRoot._dragBeforeSnap) {
                    DesktopWidgetService.pushUndoSnapshot(overlayRoot._dragBeforeSnap);
                }
            } else {
                if (overlayRoot.pressedApplet) {
                    DesktopWidgetService.selectBarApplet(overlayRoot.pressedApplet.zone, overlayRoot.pressedApplet.id);
                } else {
                    DesktopWidgetService.focusBar();
                }
            }
            overlayRoot.dragMode = "none";
            overlayRoot.pressedApplet = null;
            overlayRoot.dropTargetZone = "";
            overlayRoot.dropTargetIndex = -1;
            overlayRoot.insertLinePos = -1;
            overlayRoot.pendingRemove = false;
            overlayRoot._dragBeforeSnap = null;
            overlayRoot._dragMutated = false;
            overlayRoot._lastLiveMovePos = -9999;
        }

        onCanceled: overlayRoot._cancelGesture()
    }
}
