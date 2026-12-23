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
    z: (isDragging || isRotating || isScaling || isDistorting) ? 45 : (selected ? 25 : 10)

    // Universal 3D Perspective / 4-Corner Free Distort (Projective 2D Homography on GPU)
    readonly property bool isDistortMode: editable && selected && !isEdgeDocked && DesktopWidgetService.distortModeActive
    property bool isDistorting: false

    function _optCorner(key, axis) {
        if (isEdgeDocked || !widgetOptions || !widgetOptions[key]) return 0;
        var v = Number(widgetOptions[key][axis]);
        return isNaN(v) ? 0 : Math.max(-0.65, Math.min(0.65, v));
    }

    property real liveTLx: _optCorner("cornerTL", "x")
    property real liveTLy: _optCorner("cornerTL", "y")
    property real liveTRx: _optCorner("cornerTR", "x")
    property real liveTRy: _optCorner("cornerTR", "y")
    property real liveBRx: _optCorner("cornerBR", "x")
    property real liveBRy: _optCorner("cornerBR", "y")
    property real liveBLx: _optCorner("cornerBL", "x")
    property real liveBLy: _optCorner("cornerBL", "y")

    onWidgetOptionsChanged: {
        if (!isDistorting) {
            liveTLx = _optCorner("cornerTL", "x");
            liveTLy = _optCorner("cornerTL", "y");
            liveTRx = _optCorner("cornerTR", "x");
            liveTRy = _optCorner("cornerTR", "y");
            liveBRx = _optCorner("cornerBR", "x");
            liveBRy = _optCorner("cornerBR", "y");
            liveBLx = _optCorner("cornerBL", "x");
            liveBLy = _optCorner("cornerBL", "y");
        }
    }

    // Actual distorted corner coordinates in itemRoot's local pixel space
    readonly property real c0x: liveTLx * width
    readonly property real c0y: liveTLy * height
    readonly property real c1x: width + liveTRx * width
    readonly property real c1y: liveTRy * height
    readonly property real c2x: width + liveBRx * width
    readonly property real c2y: height + liveBRy * height
    readonly property real c3x: liveBLx * width
    readonly property real c3y: height + liveBLy * height

    readonly property bool hasCornerDistortion: !isEdgeDocked && (
        Math.abs(liveTLx) > 0.001 || Math.abs(liveTLy) > 0.001
        || Math.abs(liveTRx) > 0.001 || Math.abs(liveTRy) > 0.001
        || Math.abs(liveBRx) > 0.001 || Math.abs(liveBRy) > 0.001
        || Math.abs(liveBLx) > 0.001 || Math.abs(liveBLy) > 0.001
    )

    // Exact axis-aligned bounding box of the distorted quad in itemRoot local coordinates
    readonly property real distortMinX: hasCornerDistortion ? Math.min(c0x, c1x, c2x, c3x) : 0
    readonly property real distortMinY: hasCornerDistortion ? Math.min(c0y, c1y, c2y, c3y) : 0
    readonly property real distortMaxX: hasCornerDistortion ? Math.max(c0x, c1x, c2x, c3x) : width
    readonly property real distortMaxY: hasCornerDistortion ? Math.max(c0y, c1y, c2y, c3y) : height
    readonly property real distortCenterX: (c0x + c1x + c2x + c3x) * 0.25
    readonly property real distortCenterY: (c0y + c1y + c2y + c3y) * 0.25
    readonly property real distortTopMidX: (c0x + c1x) * 0.5
    readonly property real distortTopMidY: (c0y + c1y) * 0.5

    // Exact point-in-quad test (with small edge tolerance) in itemRoot local space
    function pointInDistortedQuad(px, py) {
        if (!hasCornerDistortion)
            return px >= -8 && px <= width + 8 && py >= -8 && py <= height + 8;
        var poly = [
            [c0x, c0y], [c1x, c1y], [c2x, c2y], [c3x, c3y]
        ];
        var inside = false;
        for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
            var xi = poly[i][0], yi = poly[i][1];
            var xj = poly[j][0], yj = poly[j][1];
            var intersect = ((yi > py) !== (yj > py))
                && (px < (xj - xi) * (py - yi) / ((yj - yi) || 1e-6) + xi);
            if (intersect) inside = !inside;
        }
        if (inside) return true;
        // Small padding tolerance around edges so grabs feel forgiving
        var pad = 8;
        for (var e = 0; e < 4; e++) {
            var ax = poly[e][0], ay = poly[e][1];
            var bx = poly[(e + 1) % 4][0], by = poly[(e + 1) % 4][1];
            var dx = bx - ax, dy = by - ay;
            var len2 = dx * dx + dy * dy;
            var t = len2 > 1e-4 ? Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / len2)) : 0;
            var ex = px - (ax + t * dx), ey = py - (ay + t * dy);
            if (ex * ex + ey * ey <= pad * pad) return true;
        }
        return false;
    }

    function isQuadConvex(x0, y0, x1, y1, x2, y2, x3, y3) {
        var pts = [[x0, y0], [x1, y1], [x2, y2], [x3, y3]];
        for (var i = 0; i < 4; i++) {
            var p0 = pts[i], p1 = pts[(i + 1) % 4], p2 = pts[(i + 2) % 4];
            var cross = (p1[0] - p0[0]) * (p2[1] - p1[1]) - (p1[1] - p0[1]) * (p2[0] - p1[0]);
            if (cross <= 200) return false;
        }
        return true;
    }

    // Closed-form projective homography mapping (0,0),(w,0),(w,h),(0,h) -> (x0,y0)..(x3,y3)
    function computeHomographyMatrix(w, h, x0, y0, x1, y1, x2, y2, x3, y3) {
        if (w <= 4 || h <= 4 || !hasCornerDistortion)
            return Qt.matrix4x4();
        var dx1 = x1 - x2, dx2 = x3 - x2, sx = x0 - x1 + x2 - x3;
        var dy1 = y1 - y2, dy2 = y3 - y2, sy = y0 - y1 + y2 - y3;
        var det = dx1 * dy2 - dx2 * dy1;
        if (Math.abs(det) < 1e-3)
            return Qt.matrix4x4();
        var g = (sx * dy2 - dx2 * sy) / det;
        var h2 = (dx1 * sy - sx * dy1) / det;
        var a = x1 - x0 + g * x1;
        var b = x3 - x0 + h2 * x3;
        var c = x0;
        var d = y1 - y0 + g * y1;
        var e = y3 - y0 + h2 * y3;
        var f = y0;
        return Qt.matrix4x4(
            a / w,  b / h,  0, c,
            d / w,  e / h,  0, f,
            0,      0,      1, 0,
            g / w,  h2 / h, 0, 1
        );
    }

    // Visual body container receiving GPU projective homography (selection handles stay crisp)
    Item {
        id: widgetVisualBody
        anchors.fill: parent
        antialiasing: true
        transform: [
            Matrix4x4 {
                matrix: itemRoot.computeHomographyMatrix(
                    widgetVisualBody.width, widgetVisualBody.height,
                    itemRoot.c0x, itemRoot.c0y,
                    itemRoot.c1x, itemRoot.c1y,
                    itemRoot.c2x, itemRoot.c2y,
                    itemRoot.c3x, itemRoot.c3y
                )
            }
        ]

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
    }

    // DIY Selection Box & Interactive Drag Surface (follows exact distorted quad bounds)
    Item {
        id: selectionFrame
        visible: itemRoot.editable
        readonly property real framePad: Math.round(8 * itemRoot.uiCompensation)
        x: itemRoot.distortMinX - framePad
        y: itemRoot.distortMinY - framePad
        width: Math.max(16, (itemRoot.distortMaxX - itemRoot.distortMinX) + framePad * 2)
        height: Math.max(16, (itemRoot.distortMaxY - itemRoot.distortMinY) + framePad * 2)

        // Crisp rectangular frame when flat (0° distortion)
        Rectangle {
            visible: !itemRoot.hasCornerDistortion
            anchors.fill: parent
            radius: Math.min(Math.round(Math.min(width, height) / 2), Math.max(12, Math.round(Config.m3CardRadius * itemRoot.uiCompensation)))
            color: (itemRoot.selected && !itemRoot.isDistortMode)
                ? Qt.alpha(Colors.cfg.primary, 0.08)
                : (!itemRoot.isDistortMode && bodyDragMa.containsMouse ? Qt.alpha(Colors.m3SurfaceContainerHigh, 0.22) : "transparent")
            border.width: (itemRoot.selected && !itemRoot.isDistortMode)
                ? Math.max(2, Math.round(2 * itemRoot.uiCompensation))
                : (!itemRoot.isDistortMode && bodyDragMa.containsMouse ? Math.max(1, Math.round(1.5 * itemRoot.uiCompensation)) : 0)
            border.color: itemRoot.selected
                ? Qt.alpha(Colors.cfg.primary, 0.88)
                : Qt.alpha(Colors.cfg.textBright, 0.36)
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        // Exact distorted quad selection outline when 3D corners are active
        Canvas {
            id: distortedSelectionCanvas
            visible: itemRoot.hasCornerDistortion && !itemRoot.isDistortMode
            anchors.fill: parent
            antialiasing: true
            renderTarget: Canvas.Image

            property real p0x: itemRoot.c0x - selectionFrame.x
            property real p0y: itemRoot.c0y - selectionFrame.y
            property real p1x: itemRoot.c1x - selectionFrame.x
            property real p1y: itemRoot.c1y - selectionFrame.y
            property real p2x: itemRoot.c2x - selectionFrame.x
            property real p2y: itemRoot.c2y - selectionFrame.y
            property real p3x: itemRoot.c3x - selectionFrame.x
            property real p3y: itemRoot.c3y - selectionFrame.y
            property bool isSel: itemRoot.selected
            property bool isHov: bodyDragMa.containsMouse
            property color priCol: Colors.cfg.primary
            property color hovFill: Colors.m3SurfaceContainerHigh
            property color hovStroke: Colors.cfg.textBright

            onP0xChanged: requestPaint()
            onP0yChanged: requestPaint()
            onP1xChanged: requestPaint()
            onP1yChanged: requestPaint()
            onP2xChanged: requestPaint()
            onP2yChanged: requestPaint()
            onP3xChanged: requestPaint()
            onP3yChanged: requestPaint()
            onIsSelChanged: requestPaint()
            onIsHovChanged: requestPaint()
            onPriColChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                if (!ctx || width <= 4 || height <= 4) return;
                ctx.reset();
                ctx.clearRect(0, 0, width, height);
                if (!isSel && !isHov) return;

                ctx.beginPath();
                ctx.moveTo(p0x, p0y);
                ctx.lineTo(p1x, p1y);
                ctx.lineTo(p2x, p2y);
                ctx.lineTo(p3x, p3y);
                ctx.closePath();

                ctx.fillStyle = isSel
                    ? Qt.alpha(priCol, 0.08).toString()
                    : Qt.alpha(hovFill, 0.22).toString();
                ctx.fill();

                ctx.strokeStyle = isSel
                    ? Qt.alpha(priCol, 0.88).toString()
                    : Qt.alpha(hovStroke, 0.42).toString();
                ctx.lineWidth = isSel
                    ? Math.max(2, 2 * itemRoot.uiCompensation)
                    : Math.max(1.2, 1.5 * itemRoot.uiCompensation);
                ctx.stroke();
            }
        }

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
                var localPt = bodyDragMa.mapToItem(itemRoot, mouse.x, mouse.y);
                if (itemRoot.hasCornerDistortion && !itemRoot.pointInDistortedQuad(localPt.x, localPt.y)) {
                    mouse.accepted = false;
                    return;
                }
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
                var boxW = itemRoot.hasCornerDistortion ? (itemRoot.distortMaxX - itemRoot.distortMinX) : itemRoot.widgetW;
                var boxH = itemRoot.hasCornerDistortion ? (itemRoot.distortMaxY - itemRoot.distortMinY) : itemRoot.widgetH;
                var ext = SnapMath.rotatedHalfExtents(boxW, boxH, itemRoot.liveRotation);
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

        // Top Rotation Lollipop Stem + Handle (anchored to midpoint of distorted top edge)
        Rectangle {
            visible: itemRoot.editable && itemRoot.selected && !itemRoot.isDistortMode
            x: Math.round((itemRoot.distortTopMidX - selectionFrame.x) - width * 0.5)
            y: Math.round((itemRoot.distortTopMidY - selectionFrame.y) - height - Math.round(6 * itemRoot.uiCompensation))
            width: Math.max(2, Math.round(2 * itemRoot.uiCompensation))
            height: Math.round(24 * itemRoot.uiCompensation)
            color: Qt.alpha(Colors.cfg.primary, 0.80)
        }

        Rectangle {
            id: rotateHandle
            visible: itemRoot.editable && itemRoot.selected && !itemRoot.isDistortMode
            x: Math.round((itemRoot.distortTopMidX - selectionFrame.x) - width * 0.5)
            y: Math.round((itemRoot.distortTopMidY - selectionFrame.y) - height - Math.round(28 * itemRoot.uiCompensation))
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

        // Top-Right Remove Button (anchored to distorted top-right corner; hidden during 3D pin drag)
        Rectangle {
            id: removeBtn
            visible: itemRoot.editable && itemRoot.selected && !itemRoot.isDistortMode
            x: Math.round((itemRoot.c1x - selectionFrame.x) - width * 0.5 + Math.round(14 * itemRoot.uiCompensation))
            y: Math.round((itemRoot.c1y - selectionFrame.y) - height * 0.5 - Math.round(14 * itemRoot.uiCompensation))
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

        // Bottom-Right Scale Handle (anchored to distorted bottom-right corner)
        Rectangle {
            id: scaleHandle
            visible: itemRoot.editable && itemRoot.selected && !itemRoot.isDistortMode
            x: Math.round((itemRoot.c2x - selectionFrame.x) - width * 0.5 + Math.round(14 * itemRoot.uiCompensation))
            y: Math.round((itemRoot.c2y - selectionFrame.y) - height * 0.5 + Math.round(14 * itemRoot.uiCompensation))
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

    // =========================================================================
    // 3D FREE DISTORT OVERLAY — Wireframe Quad + 4 Draggable Corner Pin Handles
    // =========================================================================
    Item {
        id: distortPinsLayer
        visible: itemRoot.isDistortMode
        anchors.fill: parent
        z: 50

        readonly property real wirePad: Math.max(120, Math.round(Math.max(itemRoot.width, itemRoot.height) * 0.72))

        // Live distorted wireframe quad connecting the 4 dragged corners
        Canvas {
            id: distortWireCanvas
            x: -distortPinsLayer.wirePad
            y: -distortPinsLayer.wirePad
            width: itemRoot.width + distortPinsLayer.wirePad * 2
            height: itemRoot.height + distortPinsLayer.wirePad * 2
            antialiasing: true
            renderTarget: Canvas.Image

            property real p0x: itemRoot.c0x
            property real p0y: itemRoot.c0y
            property real p1x: itemRoot.c1x
            property real p1y: itemRoot.c1y
            property real p2x: itemRoot.c2x
            property real p2y: itemRoot.c2y
            property real p3x: itemRoot.c3x
            property real p3y: itemRoot.c3y
            property color accCol: Colors.cfg.primary

            onP0xChanged: requestPaint()
            onP0yChanged: requestPaint()
            onP1xChanged: requestPaint()
            onP1yChanged: requestPaint()
            onP2xChanged: requestPaint()
            onP2yChanged: requestPaint()
            onP3xChanged: requestPaint()
            onP3yChanged: requestPaint()
            onAccColChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                if (!ctx || width <= 4 || height <= 4) return;
                ctx.reset();
                ctx.clearRect(0, 0, width, height);
                var ox = distortPinsLayer.wirePad;
                var oy = distortPinsLayer.wirePad;

                ctx.beginPath();
                ctx.moveTo(ox + p0x, oy + p0y);
                ctx.lineTo(ox + p1x, oy + p1y);
                ctx.lineTo(ox + p2x, oy + p2y);
                ctx.lineTo(ox + p3x, oy + p3y);
                ctx.closePath();
                ctx.fillStyle = Qt.alpha(accCol, 0.08).toString();
                ctx.fill();
                ctx.strokeStyle = Qt.alpha(accCol, 0.92).toString();
                ctx.lineWidth = Math.max(2, 2.2 * itemRoot.uiCompensation);
                ctx.stroke();

                // Subtle diagonal perspective guides
                ctx.beginPath();
                ctx.moveTo(ox + p0x, oy + p0y);
                ctx.lineTo(ox + p2x, oy + p2y);
                ctx.moveTo(ox + p1x, oy + p1y);
                ctx.lineTo(ox + p3x, oy + p3y);
                ctx.strokeStyle = Qt.alpha(accCol, 0.28).toString();
                ctx.lineWidth = Math.max(1, 1.2 * itemRoot.uiCompensation);
                ctx.stroke();
            }
        }

        // 4 Independent Draggable Corner Pin Handles (TL, TR, BR, BL)
        Repeater {
            model: [
                { "key": "cornerTL", "idx": 0 },
                { "key": "cornerTR", "idx": 1 },
                { "key": "cornerBR", "idx": 2 },
                { "key": "cornerBL", "idx": 3 }
            ]
            delegate: Item {
                id: pinHost
                required property var modelData
                readonly property int idx: modelData.idx
                readonly property real pinX: idx === 0 ? itemRoot.c0x : (idx === 1 ? itemRoot.c1x : (idx === 2 ? itemRoot.c2x : itemRoot.c3x))
                readonly property real pinY: idx === 0 ? itemRoot.c0y : (idx === 1 ? itemRoot.c1y : (idx === 2 ? itemRoot.c2y : itemRoot.c3y))
                readonly property real pinSize: Math.round(24 * itemRoot.uiCompensation)

                x: Math.round(pinX - pinSize * 0.5)
                y: Math.round(pinY - pinSize * 0.5)
                width: pinSize
                height: pinSize

                // Rotated diamond perspective pin visual
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.round(18 * itemRoot.uiCompensation)
                    height: width
                    radius: Math.round(4 * itemRoot.uiCompensation)
                    rotation: 45
                    color: (pinMa.pressed || pinMa.containsMouse)
                        ? Colors.cfg.primary
                        : Colors.m3SurfaceContainerHigh
                    border.width: Math.max(2, Math.round(2 * itemRoot.uiCompensation))
                    border.color: Colors.cfg.primary
                    scale: pinMa.pressed ? 1.18 : (pinMa.containsMouse ? 1.10 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(5 * itemRoot.uiCompensation)
                        height: width
                        radius: width * 0.5
                        color: (pinMa.pressed || pinMa.containsMouse) ? Colors.cfg.on_primary : Colors.cfg.primary
                    }
                }

                MouseArea {
                    id: pinMa
                    anchors.fill: parent
                    anchors.margins: -8
                    hoverEnabled: true
                    cursorShape: Qt.CrossCursor

                    property var beforeSnap: null
                    property bool moved: false

                    function _setCorner(nx, ny) {
                        if (pinHost.idx === 0) { itemRoot.liveTLx = nx; itemRoot.liveTLy = ny; }
                        else if (pinHost.idx === 1) { itemRoot.liveTRx = nx; itemRoot.liveTRy = ny; }
                        else if (pinHost.idx === 2) { itemRoot.liveBRx = nx; itemRoot.liveBRy = ny; }
                        else { itemRoot.liveBLx = nx; itemRoot.liveBLy = ny; }
                    }

                    function _commitCorner(pushUndo) {
                        var nx = pinHost.idx === 0 ? itemRoot.liveTLx : (pinHost.idx === 1 ? itemRoot.liveTRx : (pinHost.idx === 2 ? itemRoot.liveBRx : itemRoot.liveBLx));
                        var ny = pinHost.idx === 0 ? itemRoot.liveTLy : (pinHost.idx === 1 ? itemRoot.liveTRy : (pinHost.idx === 2 ? itemRoot.liveBRy : itemRoot.liveBLy));
                        var optPatch = {};
                        optPatch[pinHost.modelData.key] = { "x": Number(nx.toFixed(4)), "y": Number(ny.toFixed(4)) };
                        if (pushUndo && moved && beforeSnap)
                            DesktopWidgetService.pushUndoSnapshot(beforeSnap);
                        DesktopWidgetService.updateWidget(itemRoot.widgetId, { "options": optPatch }, pushUndo, false);
                    }

                    onPressed: (mouse) => {
                        mouse.accepted = true;
                        DesktopWidgetService.closeWidgetMenu();
                        beforeSnap = DesktopWidgetService.snapshotState();
                        moved = false;
                        itemRoot.isDistorting = true;
                        DesktopWidgetService.isManipulatingWidget = true;
                    }

                    onPositionChanged: (mouse) => {
                        if (!pressed || !itemRoot.isDistorting) return;
                        var pt = pinMa.mapToItem(itemRoot, mouse.x, mouse.y);
                        var w = Math.max(16, itemRoot.width);
                        var h = Math.max(16, itemRoot.height);
                        var baseX = (pinHost.idx === 1 || pinHost.idx === 2) ? w : 0;
                        var baseY = (pinHost.idx === 2 || pinHost.idx === 3) ? h : 0;
                        var dx = pt.x - baseX;
                        var dy = pt.y - baseY;

                        // Gentle magnetic snap to neutral corner (0, 0) unless holding Ctrl
                        var snapOn = DesktopWidgetService.snapEnabled && !(mouse.modifiers & Qt.ControlModifier);
                        if (snapOn && Math.abs(dx) < 8) dx = 0;
                        if (snapOn && Math.abs(dy) < 8) dy = 0;

                        var nx = Math.max(-0.65, Math.min(0.65, dx / w));
                        var ny = Math.max(-0.65, Math.min(0.65, dy / h));

                        var candX = baseX + nx * w;
                        var candY = baseY + ny * h;
                        var q0x = pinHost.idx === 0 ? candX : itemRoot.c0x;
                        var q0y = pinHost.idx === 0 ? candY : itemRoot.c0y;
                        var q1x = pinHost.idx === 1 ? candX : itemRoot.c1x;
                        var q1y = pinHost.idx === 1 ? candY : itemRoot.c1y;
                        var q2x = pinHost.idx === 2 ? candX : itemRoot.c2x;
                        var q2y = pinHost.idx === 2 ? candY : itemRoot.c2y;
                        var q3x = pinHost.idx === 3 ? candX : itemRoot.c3x;
                        var q3y = pinHost.idx === 3 ? candY : itemRoot.c3y;

                        if (!itemRoot.isQuadConvex(q0x, q0y, q1x, q1y, q2x, q2y, q3x, q3y))
                            return;

                        moved = true;
                        _setCorner(nx, ny);
                    }

                    function _finishPin() {
                        if (!itemRoot.isDistorting) return;
                        itemRoot.isDistorting = false;
                        DesktopWidgetService.isManipulatingWidget = false;
                        _commitCorner(true);
                        beforeSnap = null;
                        moved = false;
                    }

                    onReleased: _finishPin()
                    onCanceled: _finishPin()

                    onDoubleClicked: {
                        beforeSnap = DesktopWidgetService.snapshotState();
                        moved = true;
                        _setCorner(0, 0);
                        _commitCorner(true);
                        beforeSnap = null;
                        moved = false;
                    }
                }
            }
        }
    }
}
