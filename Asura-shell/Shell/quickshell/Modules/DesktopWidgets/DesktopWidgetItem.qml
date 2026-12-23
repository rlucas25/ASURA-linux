import QtQuick
import qs.Asura
import qs.Services
import "WidgetSnapMath.js" as SnapMath

Item {
    id: itemRoot

    required property var widgetData
    required property real canvasWidth
    required property real canvasHeight
    property var canvasContainer: parent
    property bool editable: false
    property bool selected: false
    property real uiCompensation: 1.0
    property var layoutMetrics: ({})
    property var otherWidgets: []

    signal snapGuidesChanged(var vGuides, var hGuides)
    signal widgetMenuRequested(string widgetId, real canvasX, real canvasY)

    readonly property string widgetId: widgetData ? String(widgetData.id || "") : ""
    readonly property string widgetType: widgetData ? String(widgetData.type || "clock") : "clock"
    readonly property string widgetMode: widgetData ? String(widgetData.mode || "minimal") : "minimal"
    readonly property var widgetOptions: (widgetData && widgetData.options) ? widgetData.options : ({})
    readonly property var widgetMeta: DesktopWidgetService.getWidgetMeta(widgetType)
    readonly property var modeMeta: DesktopWidgetService.getModeMeta(widgetType, widgetMode)

    property bool isDragging: false
    property bool isRotating: false
    property bool isScaling: false
    property bool angleSnapped: false
    property var _snapLock: null
    property var _gestureBeforeSnap: null
    property real _gestureOrigCx: 0
    property real _gestureOrigCy: 0
    property real _gestureOrigRot: 0
    property real _gestureOrigScale: 1.0
    property bool _gestureChanged: false

    // Live interactive transform state (synced with widgetData when idle)
    property real liveCx: (widgetData ? widgetData.x : 0.5) * canvasWidth
    property real liveCy: (widgetData ? widgetData.y : 0.35) * canvasHeight
    property real liveScale: widgetData ? Number(widgetData.scale || 1.0) : 1.0
    property real liveRotation: widgetData ? Number(widgetData.rotation || 0) : 0

    onWidgetDataChanged: _syncFromData()
    onCanvasWidthChanged: _syncFromData()
    onCanvasHeightChanged: _syncFromData()

    function _syncFromData() {
        if (!widgetData)
            return;
        if (!isDragging) {
            liveCx = Number(widgetData.x !== undefined ? widgetData.x : 0.5) * canvasWidth;
            liveCy = Number(widgetData.y !== undefined ? widgetData.y : 0.35) * canvasHeight;
        }
        if (!isScaling) {
            liveScale = Number(widgetData.scale || 1.0);
        }
        if (!isRotating) {
            liveRotation = Number(widgetData.rotation || 0);
        }
    }

    function _cancelInFlightGesture() {
        if (!isDragging && !isRotating && !isScaling)
            return;
        isDragging = false;
        isRotating = false;
        isScaling = false;
        angleSnapped = false;
        _snapLock = null;
        _gestureBeforeSnap = null;
        _gestureChanged = false;
        liveCx = _gestureOrigCx;
        liveCy = _gestureOrigCy;
        liveRotation = _gestureOrigRot;
        liveScale = _gestureOrigScale;
        snapGuidesChanged([], []);
        DesktopWidgetService.isManipulatingWidget = false;
        DesktopWidgetService.updateWidget(widgetId, {
            "x": liveCx / Math.max(1, canvasWidth),
            "y": liveCy / Math.max(1, canvasHeight),
            "rotation": liveRotation,
            "scale": liveScale
        }, true, false);
    }

    Connections {
        target: DesktopWidgetService
        function onCancelActiveGestureRequested() {
            itemRoot._cancelInFlightGesture();
        }
    }

    readonly property var baseSize: DesktopWidgetService.getWidgetBaseSize(widgetType, widgetMode, widgetOptions)
    readonly property bool showBackground: Boolean(widgetOptions && widgetOptions.showBackground === true)
    readonly property color toneAccent: DesktopWidgetService.resolveWidgetAccent(widgetOptions ? widgetOptions.colorTone : "primary")
    readonly property string dockedEdge: (widgetType === "spectrum" && widgetOptions && widgetOptions.style !== "radial"
        && (widgetOptions.edge === "bottom" || widgetOptions.edge === "top" || widgetOptions.edge === "left" || widgetOptions.edge === "right"))
        ? String(widgetOptions.edge) : "none"
    readonly property bool isEdgeDocked: dockedEdge !== "none"
    readonly property bool isEdgeHorizontal: dockedEdge === "bottom" || dockedEdge === "top"
    readonly property bool isEdgeVertical: dockedEdge === "left" || dockedEdge === "right"
    readonly property real baseW: baseSize ? Number(baseSize.baseW || 260) : 260
    readonly property real baseH: baseSize ? Number(baseSize.baseH || 110) : 110
    readonly property real widgetW: isEdgeHorizontal
        ? Math.max(120, canvasWidth)
        : Math.max(24, baseW * liveScale)
    readonly property real widgetH: isEdgeVertical
        ? Math.max(120, canvasHeight)
        : Math.max(20, baseH * liveScale)

    x: isEdgeHorizontal ? 0 : (dockedEdge === "left" ? 0 : (dockedEdge === "right" ? (canvasWidth - width) : (liveCx - (width * 0.5))))
    y: isEdgeVertical ? 0 : (dockedEdge === "top" ? 0 : (dockedEdge === "bottom" ? (canvasHeight - height) : (liveCy - (height * 0.5))))
    width: widgetW
    height: widgetH
    Behavior on width {
        enabled: !itemRoot.isDragging && !itemRoot.isScaling && !itemRoot.isRotating
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on height {
        enabled: !itemRoot.isDragging && !itemRoot.isScaling && !itemRoot.isRotating
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    rotation: isEdgeDocked ? 0 : liveRotation
    transformOrigin: Item.Center
    z: (isDragging || isRotating || isScaling) ? 40 : (selected ? 25 : 10)

    // Universal per-widget optional translucent M3 glass backdrop (off by default)
    Rectangle {
        id: widgetBackdropShadow
        visible: itemRoot.showBackground
        anchors.fill: widgetBackdrop
        anchors.margins: Math.round(-2 * itemRoot.liveScale)
        anchors.topMargin: Math.round(2 * itemRoot.liveScale)
        anchors.bottomMargin: Math.round(-5 * itemRoot.liveScale)
        radius: widgetBackdrop.radius + Math.round(3 * itemRoot.liveScale)
        color: Qt.rgba(0, 0, 0, 0.24)
    }

    Rectangle {
        id: widgetBackdrop
        visible: itemRoot.showBackground
        anchors.fill: parent
        radius: Math.min(Math.round(Math.min(width, height) * 0.5), Math.max(12, Math.round(Math.max(24, Config.m3ContainerRadius * 1.2) * itemRoot.liveScale)))
        color: Qt.alpha(Colors.m3SurfaceContainerHigh, Math.max(0.62, Config.effectiveGeneralOpacity * 0.88))
        border.width: Math.max(1, Math.round(1 * itemRoot.liveScale))
        border.color: Qt.alpha(Colors.cfg.outlineVariant, 0.10)

        // Subtle M3 surface tint derived from this widget's chosen colorTone
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Qt.alpha(itemRoot.toneAccent, 0.04)
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: parent.radius * 0.65
            anchors.rightMargin: parent.radius * 0.65
            anchors.topMargin: Math.max(1, Math.round(1 * itemRoot.liveScale))
            height: Math.max(1, Math.round(1 * itemRoot.liveScale))
            color: Qt.alpha("#ffffff", 0.10)
        }
    }

    // Widget body loaded dynamically from WidgetRegistry.
    // Virtual reference layout floor (>= 0.75) + centered GPU downscale prevents
    // internal Math.max() floors from colliding/clipping when shrunk down to 0.25x-0.65x.
    Loader {
        id: widgetLoader
        readonly property real innerBaseW: Math.max(24, itemRoot.baseW - (itemRoot.showBackground ? 32 : 0))
        readonly property real innerBaseH: Math.max(20, itemRoot.baseH - (itemRoot.showBackground ? 32 : 0))
        readonly property bool useVirtualDownscale: !itemRoot.isEdgeDocked && itemRoot.liveScale < 0.75
        readonly property real layoutScale: useVirtualDownscale ? 0.75 : itemRoot.liveScale
        readonly property real outerPad: itemRoot.showBackground ? Math.round(16 * itemRoot.liveScale) : 0

        anchors.centerIn: parent
        width: useVirtualDownscale
            ? Math.round(innerBaseW * layoutScale)
            : Math.max(16, itemRoot.width - outerPad * 2)
        height: useVirtualDownscale
            ? Math.round(innerBaseH * layoutScale)
            : Math.max(16, itemRoot.height - outerPad * 2)
        scale: useVirtualDownscale ? (itemRoot.liveScale / layoutScale) : 1.0
        transformOrigin: Item.Center
        source: (itemRoot.widgetMeta && itemRoot.widgetMeta.component)
            ? Qt.resolvedUrl(itemRoot.widgetMeta.component)
            : ""

        onLoaded: _pushProps()
        function _pushProps() {
            if (!item)
                return;
            item.widgetMode = Qt.binding(function() { return itemRoot.widgetMode; });
            item.widgetOptions = Qt.binding(function() { return itemRoot.widgetOptions; });
            item.widgetScale = Qt.binding(function() { return widgetLoader.layoutScale; });
        }
    }

    // DIY Selection Box & Interactive Drag Surface
    Rectangle {
        id: selectionFrame
        visible: itemRoot.editable
        anchors.fill: parent
        anchors.margins: Math.round(-8 * itemRoot.uiCompensation)
        radius: Math.min(Math.round(Math.min(width, height) / 2), Math.max(12, Math.round(Config.m3CardRadius * itemRoot.uiCompensation)))
        color: itemRoot.selected
            ? Qt.alpha(Colors.cfg.primary, 0.08)
            : (bodyDragMa.containsMouse ? Qt.alpha(Colors.m3SurfaceContainerHigh, 0.22) : "transparent")
        border.width: itemRoot.selected
            ? Math.max(2, Math.round(2 * itemRoot.uiCompensation))
            : (bodyDragMa.containsMouse ? Math.max(1, Math.round(1.5 * itemRoot.uiCompensation)) : 0)
        border.color: itemRoot.selected
            ? Qt.alpha(Colors.cfg.primary, 0.88)
            : Qt.alpha(Colors.cfg.textBright, 0.36)

        Behavior on color { ColorAnimation { duration: 120 } }

        MouseArea {
            id: bodyDragMa
            anchors.fill: parent
            enabled: itemRoot.editable
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: itemRoot.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            property real pressStartX: 0
            property real pressStartY: 0

            onPressed: (mouse) => {
                mouse.accepted = true;
                var pt = bodyDragMa.mapToItem(itemRoot.canvasContainer, mouse.x, mouse.y);
                if (mouse.button === Qt.RightButton) {
                    DesktopWidgetService.selectWidget(itemRoot.widgetId);
                    itemRoot.widgetMenuRequested(itemRoot.widgetId, pt.x, pt.y);
                    return;
                }
                DesktopWidgetService.closeWidgetMenu();
                DesktopWidgetService.selectWidget(itemRoot.widgetId);
                pressStartX = pt.x;
                pressStartY = pt.y;
                itemRoot._gestureOrigCx = itemRoot.liveCx;
                itemRoot._gestureOrigCy = itemRoot.liveCy;
                itemRoot._gestureOrigRot = itemRoot.liveRotation;
                itemRoot._gestureOrigScale = itemRoot.liveScale;
                itemRoot._gestureBeforeSnap = DesktopWidgetService.snapshotState();
                itemRoot._gestureChanged = false;
                itemRoot._snapLock = null;
                itemRoot.isDragging = true;
                DesktopWidgetService.isManipulatingWidget = true;
            }

            onPositionChanged: (mouse) => {
                if (!pressed || !itemRoot.isDragging)
                    return;
                var pt = bodyDragMa.mapToItem(itemRoot.canvasContainer, mouse.x, mouse.y);
                var rawCx = itemRoot._gestureOrigCx + (pt.x - pressStartX);
                var rawCy = itemRoot._gestureOrigCy + (pt.y - pressStartY);
                if (Math.abs(pt.x - pressStartX) > 1.5 || Math.abs(pt.y - pressStartY) > 1.5)
                    itemRoot._gestureChanged = true;

                // Holding Ctrl bypasses magnetic snap for pixel-free placement
                var snapActive = DesktopWidgetService.snapEnabled && !(mouse.modifiers & Qt.ControlModifier);
                var ext = SnapMath.rotatedHalfExtents(itemRoot.widgetW, itemRoot.widgetH, itemRoot.liveRotation);
                var snapped = SnapMath.computeSnapPosition(
                    rawCx, rawCy,
                    ext.halfW, ext.halfH,
                    itemRoot.canvasWidth, itemRoot.canvasHeight,
                    itemRoot.layoutMetrics,
                    itemRoot.otherWidgets,
                    12,
                    snapActive,
                    itemRoot._snapLock
                );
                itemRoot._snapLock = snapped.lock;
                itemRoot.liveCx = snapped.cx;
                itemRoot.liveCy = snapped.cy;
                itemRoot.snapGuidesChanged(snapped.vGuides, snapped.hGuides);
                DesktopWidgetService.updateWidget(itemRoot.widgetId, {
                    "x": snapped.cx / Math.max(1, itemRoot.canvasWidth),
                    "y": snapped.cy / Math.max(1, itemRoot.canvasHeight)
                }, false, false);
            }

            function _finishDrag() {
                if (!itemRoot.isDragging)
                    return;
                var changed = itemRoot._gestureChanged;
                var before = itemRoot._gestureBeforeSnap;
                itemRoot.isDragging = false;
                itemRoot._snapLock = null;
                itemRoot._gestureBeforeSnap = null;
                itemRoot._gestureChanged = false;
                DesktopWidgetService.isManipulatingWidget = false;
                itemRoot.snapGuidesChanged([], []);
                if (changed && before)
                    DesktopWidgetService.pushUndoSnapshot(before);
                DesktopWidgetService.updateWidget(itemRoot.widgetId, {
                    "x": itemRoot.liveCx / Math.max(1, itemRoot.canvasWidth),
                    "y": itemRoot.liveCy / Math.max(1, itemRoot.canvasHeight)
                }, true, false);
            }

            onReleased: _finishDrag()
            onCanceled: _finishDrag()
        }

        // Top Rotation Lollipop Stem + Handle
        Rectangle {
            visible: itemRoot.editable && itemRoot.selected
            anchors.bottom: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(2, Math.round(2 * itemRoot.uiCompensation))
            height: Math.round(24 * itemRoot.uiCompensation)
            color: Qt.alpha(Colors.cfg.primary, 0.80)
        }

        Rectangle {
            id: rotateHandle
            visible: itemRoot.editable && itemRoot.selected
            anchors.bottom: parent.top
            anchors.bottomMargin: Math.round(22 * itemRoot.uiCompensation)
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(32 * itemRoot.uiCompensation)
            height: width
            radius: Math.round(width / 2)
            color: (itemRoot.isRotating || rotMa.containsMouse)
                ? Colors.cfg.primary
                : Colors.m3SecondaryContainer

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "rotate_right"
                font.family: "Material Symbols Rounded"
                font.pixelSize: Math.max(14, Math.round(18 * itemRoot.uiCompensation))
                color: (itemRoot.isRotating || rotMa.containsMouse)
                    ? Colors.cfg.on_primary
                    : Colors.m3OnSecondaryContainer
            }

            MouseArea {
                id: rotMa
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                property real startPointerDeg: 0

                onPressed: (mouse) => {
                    mouse.accepted = true;
                    DesktopWidgetService.closeWidgetMenu();
                    var pt = rotMa.mapToItem(itemRoot.canvasContainer, mouse.x, mouse.y);
                    startPointerDeg = Math.atan2(pt.y - itemRoot.liveCy, pt.x - itemRoot.liveCx) * 180.0 / Math.PI;
                    itemRoot._gestureOrigCx = itemRoot.liveCx;
                    itemRoot._gestureOrigCy = itemRoot.liveCy;
                    itemRoot._gestureOrigRot = itemRoot.liveRotation;
                    itemRoot._gestureOrigScale = itemRoot.liveScale;
                    itemRoot._gestureBeforeSnap = DesktopWidgetService.snapshotState();
                    itemRoot._gestureChanged = false;
                    itemRoot.isRotating = true;
                    itemRoot.angleSnapped = false;
                    DesktopWidgetService.isManipulatingWidget = true;
                }

                onPositionChanged: (mouse) => {
                    if (!pressed || !itemRoot.isRotating)
                        return;
                    var pt = rotMa.mapToItem(itemRoot.canvasContainer, mouse.x, mouse.y);
                    var curDeg = Math.atan2(pt.y - itemRoot.liveCy, pt.x - itemRoot.liveCx) * 180.0 / Math.PI;
                    var rawRot = itemRoot._gestureOrigRot + (curDeg - startPointerDeg);
                    var snapActive = DesktopWidgetService.snapEnabled && !(mouse.modifiers & Qt.ControlModifier);
                    var res = SnapMath.snapAngle(rawRot, 4.5, snapActive);
                    if (Math.abs(res.angle - itemRoot._gestureOrigRot) >= 1)
                        itemRoot._gestureChanged = true;
                    itemRoot.liveRotation = res.angle;
                    itemRoot.angleSnapped = res.snapped;
                    DesktopWidgetService.updateWidget(itemRoot.widgetId, {
                        "rotation": res.angle
                    }, false, false);
                }

                function _finishRotate() {
                    if (!itemRoot.isRotating)
                        return;
                    var changed = itemRoot._gestureChanged;
                    var before = itemRoot._gestureBeforeSnap;
                    itemRoot.isRotating = false;
                    itemRoot.angleSnapped = false;
                    itemRoot._gestureBeforeSnap = null;
                    itemRoot._gestureChanged = false;
                    DesktopWidgetService.isManipulatingWidget = false;
                    if (changed && before)
                        DesktopWidgetService.pushUndoSnapshot(before);
                    DesktopWidgetService.updateWidget(itemRoot.widgetId, {
                        "rotation": itemRoot.liveRotation
                    }, true, false);
                }

                onReleased: _finishRotate()
                onCanceled: _finishRotate()
            }

            // Live angle readout pill while rotating
            Rectangle {
                visible: itemRoot.isRotating
                anchors.left: parent.right
                anchors.leftMargin: Math.round(8 * itemRoot.uiCompensation)
                anchors.verticalCenter: parent.verticalCenter
                rotation: -itemRoot.liveRotation
                implicitWidth: angleReadout.implicitWidth + Math.round(16 * itemRoot.uiCompensation)
                implicitHeight: Math.round(26 * itemRoot.uiCompensation)
                width: implicitWidth
                height: implicitHeight
                radius: Math.round(height / 2)
                color: itemRoot.angleSnapped ? Colors.cfg.primary : Colors.m3SurfaceContainerHigh

                Text {
                    id: angleReadout
                    anchors.centerIn: parent
                    text: Math.round(itemRoot.liveRotation) + "°"
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(11, Math.round(12 * itemRoot.uiCompensation))
                    font.bold: true
                    color: itemRoot.angleSnapped ? Colors.cfg.on_primary : Colors.cfg.textBright
                }
            }
        }

        // Top-Right Remove Button
        Rectangle {
            id: removeBtn
            visible: itemRoot.editable && itemRoot.selected
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Math.round(-14 * itemRoot.uiCompensation)
            anchors.rightMargin: Math.round(-14 * itemRoot.uiCompensation)
            width: Math.round(30 * itemRoot.uiCompensation)
            height: width
            radius: Math.round(width / 2)
            color: rmMa.containsMouse
                ? Colors.cfg.error
                : Colors.m3SurfaceContainerHigh

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "close"
                font.family: "Material Symbols Rounded"
                font.pixelSize: Math.max(14, Math.round(17 * itemRoot.uiCompensation))
                color: rmMa.containsMouse ? "#ffffff" : Colors.cfg.textBright
            }

            MouseArea {
                id: rmMa
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    mouse.accepted = true;
                    DesktopWidgetService.removeWidget(itemRoot.widgetId);
                }
            }
        }

        // Bottom-Right Scale Handle
        Rectangle {
            id: scaleHandle
            visible: itemRoot.editable && itemRoot.selected
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.bottomMargin: Math.round(-14 * itemRoot.uiCompensation)
            anchors.rightMargin: Math.round(-14 * itemRoot.uiCompensation)
            width: Math.round(30 * itemRoot.uiCompensation)
            height: width
            radius: Math.round(width / 2)
            color: (itemRoot.isScaling || scaleMa.containsMouse)
                ? Colors.cfg.primary
                : Colors.m3SecondaryContainer

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "open_in_full"
                font.family: "Material Symbols Rounded"
                font.pixelSize: Math.max(13, Math.round(16 * itemRoot.uiCompensation))
                color: (itemRoot.isScaling || scaleMa.containsMouse)
                    ? Colors.cfg.on_primary
                    : Colors.m3OnSecondaryContainer
            }

            MouseArea {
                id: scaleMa
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.SizeFDiagCursor

                property real startDist: 100

                onPressed: (mouse) => {
                    mouse.accepted = true;
                    DesktopWidgetService.closeWidgetMenu();
                    var pt = scaleMa.mapToItem(itemRoot.canvasContainer, mouse.x, mouse.y);
                    var dx = pt.x - itemRoot.liveCx;
                    var dy = pt.y - itemRoot.liveCy;
                    startDist = Math.max(24, Math.sqrt(dx * dx + dy * dy));
                    itemRoot._gestureOrigCx = itemRoot.liveCx;
                    itemRoot._gestureOrigCy = itemRoot.liveCy;
                    itemRoot._gestureOrigRot = itemRoot.liveRotation;
                    itemRoot._gestureOrigScale = itemRoot.liveScale;
                    itemRoot._gestureBeforeSnap = DesktopWidgetService.snapshotState();
                    itemRoot._gestureChanged = false;
                    itemRoot.isScaling = true;
                    DesktopWidgetService.isManipulatingWidget = true;
                }

                onPositionChanged: (mouse) => {
                    if (!pressed || !itemRoot.isScaling)
                        return;
                    var pt = scaleMa.mapToItem(itemRoot.canvasContainer, mouse.x, mouse.y);
                    var dx = pt.x - itemRoot.liveCx;
                    var dy = pt.y - itemRoot.liveCy;
                    var curDist = Math.max(24, Math.sqrt(dx * dx + dy * dy));
                    var minS = itemRoot.widgetMeta ? itemRoot.widgetMeta.minScale : 0.2;
                    var maxS = itemRoot.widgetMeta ? itemRoot.widgetMeta.maxScale : 5.0;
                    var nextScale = itemRoot._gestureOrigScale * (curDist / startDist);
                    var snapActive = DesktopWidgetService.snapEnabled && !(mouse.modifiers & Qt.ControlModifier);
                    if (snapActive && Math.abs(nextScale - 1.0) <= 0.035)
                        nextScale = 1.0;
                    nextScale = Math.max(minS, Math.min(maxS, nextScale));
                    if (Math.abs(nextScale - itemRoot._gestureOrigScale) >= 0.01)
                        itemRoot._gestureChanged = true;
                    itemRoot.liveScale = nextScale;
                    DesktopWidgetService.updateWidget(itemRoot.widgetId, {
                        "scale": nextScale
                    }, false, false);
                }

                function _finishScale() {
                    if (!itemRoot.isScaling)
                        return;
                    var changed = itemRoot._gestureChanged;
                    var before = itemRoot._gestureBeforeSnap;
                    itemRoot.isScaling = false;
                    itemRoot._gestureBeforeSnap = null;
                    itemRoot._gestureChanged = false;
                    DesktopWidgetService.isManipulatingWidget = false;
                    if (changed && before)
                        DesktopWidgetService.pushUndoSnapshot(before);
                    DesktopWidgetService.updateWidget(itemRoot.widgetId, {
                        "scale": itemRoot.liveScale
                    }, true, false);
                }

                onReleased: _finishScale()
                onCanceled: _finishScale()
            }

            // Live scale readout pill while resizing
            Rectangle {
                visible: itemRoot.isScaling
                anchors.left: parent.right
                anchors.leftMargin: Math.round(8 * itemRoot.uiCompensation)
                anchors.verticalCenter: parent.verticalCenter
                rotation: -itemRoot.liveRotation
                implicitWidth: scaleReadout.implicitWidth + Math.round(16 * itemRoot.uiCompensation)
                implicitHeight: Math.round(26 * itemRoot.uiCompensation)
                width: implicitWidth
                height: implicitHeight
                radius: Math.round(height / 2)
                color: Math.abs(itemRoot.liveScale - 1.0) < 0.005 ? Colors.cfg.primary : Colors.m3SurfaceContainerHigh

                Text {
                    id: scaleReadout
                    anchors.centerIn: parent
                    text: Math.round(itemRoot.liveScale * 100) + "%"
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(11, Math.round(12 * itemRoot.uiCompensation))
                    font.bold: true
                    color: Math.abs(itemRoot.liveScale - 1.0) < 0.005 ? Colors.cfg.on_primary : Colors.cfg.textBright
                }
            }
        }
    }
}
