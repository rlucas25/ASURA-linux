.pragma library

var MIN_SCALE = 0.25;
var MAX_SCALE = 0.80;
var UNDO_LIMIT = 50;

function usableArea(input) {
    var sw = (input && input.screenWidth) || 0;
    var sh = (input && input.screenHeight) || 0;
    var top = (input && input.insetTop) || 0;
    var bottom = (input && input.insetBottom) || 0;
    var left = (input && input.insetLeft) || 0;
    var right = (input && input.insetRight) || 0;
    return {
        x: left,
        y: top,
        width: Math.max(0, sw - left - right),
        height: Math.max(0, sh - top - bottom)
    };
}

function viewportGeometry(input) {
    var sw = (input && input.screenWidth) || 0;
    var sh = (input && input.screenHeight) || 0;
    var margin = (input && input.margin !== undefined) ? input.margin : 22;
    var edgeMargin = (input && input.edgeMargin !== undefined) ? input.edgeMargin : 10;
    var bandGap = (input && input.bandGap !== undefined) ? input.bandGap : 10;
    var toolbarHeight = (input && input.toolbarHeight !== undefined) ? input.toolbarHeight : 46;
    var inspectorHeight = (input && input.inspectorHeight !== undefined) ? input.inspectorHeight : 48;
    var inspectorGap = (input && input.inspectorGap !== undefined) ? input.inspectorGap : 8;
    var trayHeight = (input && input.trayHeight !== undefined) ? input.trayHeight : 106;

    if (sw <= 0 || sh <= 0) {
        return {
            scale: 1,
            x: 0,
            y: 0,
            width: sw,
            height: sh,
            area: { x: 0, y: 0, width: sw, height: sh },
            toolbarHeight: toolbarHeight,
            inspectorHeight: inspectorHeight,
            inspectorGap: inspectorGap,
            trayHeight: trayHeight,
            margin: margin,
            edgeMargin: edgeMargin,
            bandGap: bandGap
        };
    }

    var area = usableArea(input);
    var bandTop = edgeMargin + toolbarHeight + bandGap;
    var bandBottom = bandGap + inspectorHeight + inspectorGap + trayHeight + edgeMargin;

    var roomX = Math.max(120, area.width - margin * 2);
    var roomY = Math.max(120, area.height - bandTop - bandBottom);
    var scale = Math.max(MIN_SCALE, Math.min(MAX_SCALE, roomX / sw, roomY / sh));
    var width = sw * scale;
    var height = sh * scale;

    var cardX = area.x + (area.width - width) * 0.5;
    var cardY = area.y + bandTop + (roomY - height) * 0.5;

    return {
        scale: scale,
        x: cardX,
        y: cardY,
        width: width,
        height: height,
        area: area,
        toolbarHeight: toolbarHeight,
        inspectorHeight: inspectorHeight,
        inspectorGap: inspectorGap,
        trayHeight: trayHeight,
        margin: margin,
        edgeMargin: edgeMargin,
        bandGap: bandGap
    };
}

function atProgress(geometry, progress) {
    var t = Math.max(0, Math.min(1, progress || 0));
    var g = geometry || { scale: 1, x: 0, y: 0 };
    return {
        scale: 1.0 + (g.scale - 1.0) * t,
        x: (g.x || 0) * t,
        y: (g.y || 0) * t
    };
}

function cardRect(geometry, progress, screenWidth, screenHeight) {
    var applied = atProgress(geometry, progress);
    return {
        x: applied.x,
        y: applied.y,
        width: screenWidth * applied.scale,
        height: screenHeight * applied.scale
    };
}

function areaRect(geometry, progress, screenWidth, screenHeight) {
    var t = Math.max(0, Math.min(1, progress || 0));
    var area = (geometry && geometry.area)
        ? geometry.area
        : { x: 0, y: 0, width: screenWidth, height: screenHeight };
    return {
        x: area.x * t,
        y: area.y * t,
        width: screenWidth + (area.width - screenWidth) * t,
        height: screenHeight + (area.height - screenHeight) * t
    };
}

function canvasPointFromScreen(geometry, progress, screenX, screenY) {
    var applied = atProgress(geometry, progress);
    var sc = applied.scale > 0.001 ? applied.scale : 1.0;
    return {
        x: (screenX - applied.x) / sc,
        y: (screenY - applied.y) / sc
    };
}

function screenPointFromCanvas(geometry, progress, canvasX, canvasY) {
    var applied = atProgress(geometry, progress);
    return {
        x: canvasX * applied.scale + applied.x,
        y: canvasY * applied.scale + applied.y
    };
}

function transformRect(geometry, progress, rect) {
    var r = rect || { x: 0, y: 0, width: 0, height: 0 };
    var applied = atProgress(geometry, progress);
    return {
        x: (r.x || 0) * applied.scale + applied.x,
        y: (r.y || 0) * applied.scale + applied.y,
        width: Math.max(0, (r.width || 0) * applied.scale),
        height: Math.max(0, (r.height || 0) * applied.scale)
    };
}

function nearestEdge(cardRect, px, py) {
    if (!cardRect || !(cardRect.width > 0) || !(cardRect.height > 0))
        return "top";
    var nx = (px - cardRect.x) / cardRect.width;
    var ny = (py - cardRect.y) / cardRect.height;
    var dTop = ny;
    var dBottom = 1.0 - ny;
    var dLeft = nx;
    var dRight = 1.0 - nx;
    var best = "top";
    var bestDist = dTop;
    if (dBottom < bestDist) {
        best = "bottom";
        bestDist = dBottom;
    }
    if (dLeft < bestDist) {
        best = "left";
        bestDist = dLeft;
    }
    if (dRight < bestDist) {
        best = "right";
    }
    return best;
}

function pointInRect(r, px, py) {
    if (!r || !(r.width > 0) || !(r.height > 0))
        return false;
    return px >= r.x && px <= (r.x + r.width) && py >= r.y && py <= (r.y + r.height);
}

// Escape precedence ladder:
// widget/desktop menu or popover -> active gesture -> clear item selection
// -> return Bar/Dock focus to Desktop -> exit Edit Mode
function resolveEscape(state) {
    var s = state || {};
    if (s.menuOpen || s.desktopMenuOpen || s.popoverOpen)
        return "closeMenu";
    if (s.gestureInFlight)
        return "cancelGesture";
    if ((s.selectionCount || 0) > 0 || s.hasItemSelection)
        return "clearSelection";
    if (s.focusTarget && s.focusTarget !== "desktop")
        return "clearFocusTarget";
    return "exit";
}

function listCopy(list) {
    var out = [];
    var len = (list && typeof list.length === "number") ? list.length : 0;
    for (var i = 0; i < len; i++)
        out.push(list[i]);
    return out;
}

function undoPush(stack, entry) {
    var next = listCopy(stack);
    next.push(entry);
    if (next.length > UNDO_LIMIT)
        next.shift();
    return next;
}

function undoPop(stack) {
    var next = listCopy(stack);
    if (next.length === 0)
        return { stack: next, entry: null };
    var entry = next.pop();
    return { stack: next, entry: entry };
}

function resolveBarZoneAndIndex(zonesGeom, pointerPos, barSpan) {
    var span = Math.max(1, barSpan || 1);
    var zones = ["left", "center", "right"];
    var bestZone = "center";
    var bestDist = Infinity;

    for (var z = 0; z < zones.length; z++) {
        var name = zones[z];
        var g = (zonesGeom && zonesGeom[name]) ? zonesGeom[name] : null;
        var items = (g && g.items) ? g.items : [];
        var dist = Infinity;
        if (items.length > 0) {
            var s = g.start;
            var e = g.end;
            if (pointerPos >= s && pointerPos <= e)
                dist = 0;
            else if (pointerPos < s)
                dist = s - pointerPos;
            else
                dist = pointerPos - e;
        } else {
            var anchor = (name === "left") ? 0 : (name === "right" ? span : span * 0.5);
            // Small bias (+8px) so populated zones slightly win ties, while empty zones remain easy to drop into
            dist = Math.max(0, Math.abs(pointerPos - anchor) - 40) + 8;
        }
        if (dist < bestDist) {
            bestDist = dist;
            bestZone = name;
        }
    }

    var target = (zonesGeom && zonesGeom[bestZone]) ? zonesGeom[bestZone] : null;
    var tItems = (target && target.items) ? target.items : [];
    var listLen = (target && typeof target.listLen === "number") ? target.listLen : tItems.length;

    if (tItems.length === 0) {
        var emptyInd = (bestZone === "left") ? 14 : (bestZone === "right" ? Math.max(14, span - 14) : span * 0.5);
        return { zone: bestZone, index: listLen, indicator: emptyInd };
    }

    for (var i = 0; i < tItems.length; i++) {
        var it = tItems[i];
        var mid = (it.start + it.end) * 0.5;
        if (pointerPos < mid) {
            var idx = (typeof it.zoneIndex === "number" && it.zoneIndex >= 0) ? it.zoneIndex : i;
            return {
                zone: bestZone,
                index: idx,
                indicator: Math.max(4, it.start - 4)
            };
        }
    }

    var last = tItems[tItems.length - 1];
    return {
        zone: bestZone,
        index: listLen,
        indicator: Math.min(Math.max(4, span - 4), last.end + 4)
    };
}

function resolveDockInsertIndex(pinnedCount, pinnedStartOffset, tileSize, iconSpacing, pointerPos) {
    var count = Math.max(0, pinnedCount || 0);
    var startOff = pinnedStartOffset || 0;
    var tile = Math.max(1, tileSize || 48);
    var gap = Math.max(0, iconSpacing || 0);
    var halfGap = Math.min(4, gap * 0.5);
    if (count === 0) {
        return { index: 0, indicator: startOff };
    }
    var step = tile + gap;
    for (var i = 0; i < count; i++) {
        var s0 = startOff + i * step;
        var mid = s0 + tile * 0.5;
        if (pointerPos < mid) {
            return { index: i, indicator: s0 - halfGap };
        }
    }
    var lastEnd = startOff + (count - 1) * step + tile;
    return { index: count, indicator: lastEnd + halfGap };
}

