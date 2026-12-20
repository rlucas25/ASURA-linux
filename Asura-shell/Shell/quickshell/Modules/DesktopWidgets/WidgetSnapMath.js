.pragma library

function rotatedHalfExtents(width, height, angleDeg) {
    var rad = (angleDeg || 0) * Math.PI / 180.0;
    var c = Math.abs(Math.cos(rad));
    var s = Math.abs(Math.sin(rad));
    return {
        halfW: (width * c + height * s) * 0.5,
        halfH: (width * s + height * c) * 0.5
    };
}

function normalizeAngle(deg) {
    var a = deg % 360;
    if (a > 180)
        a -= 360;
    if (a <= -180)
        a += 360;
    return a;
}

function snapAngle(rawDeg, threshold, snapEnabled) {
    var norm = normalizeAngle(rawDeg);
    if (snapEnabled === false) {
        return {
            angle: Math.round(norm),
            snapped: false
        };
    }
    var thresh = (threshold !== undefined) ? threshold : 4.5;
    var targets = [0, 15, -15, 45, -45, 90, -90, 180, -180];
    for (var i = 0; i < targets.length; i++) {
        var t = targets[i];
        var diff = Math.abs(norm - t);
        if (diff <= thresh) {
            return {
                angle: (t === -180 ? 180 : t),
                snapped: true
            };
        }
    }
    return {
        angle: Math.round(norm),
        snapped: false
    };
}

function computeSnapPosition(rawCx, rawCy, halfW, halfH, monitorW, monitorH, metrics, otherWidgets, threshold, snapEnabled, prevLock) {
    var minX = Math.min(monitorW * 0.5, Math.max(16, halfW * 0.35));
    var maxX = Math.max(monitorW * 0.5, monitorW - Math.max(16, halfW * 0.35));
    var minY = Math.min(monitorH * 0.5, Math.max(16, halfH * 0.35));
    var maxY = Math.max(monitorH * 0.5, monitorH - Math.max(16, halfH * 0.35));

    if (snapEnabled === false) {
        return {
            cx: Math.max(minX, Math.min(maxX, rawCx)),
            cy: Math.max(minY, Math.min(maxY, rawCy)),
            vGuides: [],
            hGuides: [],
            lock: null
        };
    }

    var enterThresh = (threshold !== undefined) ? threshold : 12;
    var exitThresh = enterThresh + 7;
    var safeMargin = (metrics && metrics.safeMargin !== undefined) ? metrics.safeMargin : 24;
    var gap = (metrics && metrics.elementGap !== undefined) ? metrics.elementGap : 14;

    var barPos = metrics ? (metrics.barPosition || "top") : "top";
    var barExt = metrics ? (metrics.barExtent || 0) : 0;
    var dockOn = Boolean(metrics && metrics.dockEnabled);
    var dockPos = metrics ? (metrics.dockPosition || "bottom") : "bottom";
    var dockExt = metrics ? (metrics.dockExtent || 0) : 0;

    var xTargets = [
        { pos: monitorW * 0.5, anchor: "center", kind: "center" },
        { pos: safeMargin, anchor: "left", kind: "margin" },
        { pos: monitorW - safeMargin, anchor: "right", kind: "margin" }
    ];

    if (barExt > 0 && barPos === "left") {
        xTargets.push({ pos: barExt + gap, anchor: "left", kind: "bar" });
        xTargets.push({ pos: barExt, anchor: "left", kind: "bar" });
    } else if (barExt > 0 && barPos === "right") {
        xTargets.push({ pos: monitorW - barExt - gap, anchor: "right", kind: "bar" });
        xTargets.push({ pos: monitorW - barExt, anchor: "right", kind: "bar" });
    }

    if (dockOn && dockExt > 0 && dockPos === "left") {
        xTargets.push({ pos: dockExt + gap, anchor: "left", kind: "dock" });
        xTargets.push({ pos: dockExt, anchor: "left", kind: "dock" });
    } else if (dockOn && dockExt > 0 && dockPos === "right") {
        xTargets.push({ pos: monitorW - dockExt - gap, anchor: "right", kind: "dock" });
        xTargets.push({ pos: monitorW - dockExt, anchor: "right", kind: "dock" });
    }

    var yTargets = [
        { pos: monitorH * 0.5, anchor: "center", kind: "center" },
        { pos: safeMargin, anchor: "top", kind: "margin" },
        { pos: monitorH - safeMargin, anchor: "bottom", kind: "margin" }
    ];

    if (barExt > 0 && barPos === "top") {
        yTargets.push({ pos: barExt + gap, anchor: "top", kind: "bar" });
        yTargets.push({ pos: barExt, anchor: "top", kind: "bar" });
    } else if (barExt > 0 && barPos === "bottom") {
        yTargets.push({ pos: monitorH - barExt - gap, anchor: "bottom", kind: "bar" });
        yTargets.push({ pos: monitorH - barExt, anchor: "bottom", kind: "bar" });
    }

    if (dockOn && dockExt > 0 && dockPos === "bottom") {
        yTargets.push({ pos: monitorH - dockExt - gap, anchor: "bottom", kind: "dock" });
        yTargets.push({ pos: monitorH - dockExt, anchor: "bottom", kind: "dock" });
    } else if (dockOn && dockExt > 0 && dockPos === "top") {
        yTargets.push({ pos: dockExt + gap, anchor: "top", kind: "dock" });
        yTargets.push({ pos: dockExt, anchor: "top", kind: "dock" });
    }

    if (otherWidgets && otherWidgets.length > 0) {
        for (var i = 0; i < otherWidgets.length; i++) {
            var ow = otherWidgets[i];
            if (!ow) continue;
            xTargets.push({ pos: ow.cx, anchor: "center", kind: "widget" });
            yTargets.push({ pos: ow.cy, anchor: "center", kind: "widget" });
        }
    }

    var snappedCx = rawCx;
    var bestXDist = exitThresh + 1;
    var bestXGuide = null;
    for (var xi = 0; xi < xTargets.length; xi++) {
        var xt = xTargets[xi];
        var candidateCx = xt.pos;
        if (xt.anchor === "left")
            candidateCx = xt.pos + halfW;
        else if (xt.anchor === "right")
            candidateCx = xt.pos - halfW;
        var dx = Math.abs(rawCx - candidateCx);
        var isPrevX = Boolean(prevLock && prevLock.xKind === xt.kind && Math.abs(prevLock.xPos - xt.pos) < 0.5);
        var limitX = isPrevX ? exitThresh : enterThresh;
        if (dx <= limitX && dx < bestXDist) {
            bestXDist = dx;
            snappedCx = candidateCx;
            bestXGuide = { pos: xt.pos, kind: xt.kind };
        }
    }

    var snappedCy = rawCy;
    var bestYDist = exitThresh + 1;
    var bestYGuide = null;
    for (var yi = 0; yi < yTargets.length; yi++) {
        var yt = yTargets[yi];
        var candidateCy = yt.pos;
        if (yt.anchor === "top")
            candidateCy = yt.pos + halfH;
        else if (yt.anchor === "bottom")
            candidateCy = yt.pos - halfH;
        var dy = Math.abs(rawCy - candidateCy);
        var isPrevY = Boolean(prevLock && prevLock.yKind === yt.kind && Math.abs(prevLock.yPos - yt.pos) < 0.5);
        var limitY = isPrevY ? exitThresh : enterThresh;
        if (dy <= limitY && dy < bestYDist) {
            bestYDist = dy;
            snappedCy = candidateCy;
            bestYGuide = { pos: yt.pos, kind: yt.kind };
        }
    }

    snappedCx = Math.max(minX, Math.min(maxX, snappedCx));
    snappedCy = Math.max(minY, Math.min(maxY, snappedCy));

    return {
        cx: snappedCx,
        cy: snappedCy,
        vGuides: bestXGuide ? [bestXGuide] : [],
        hGuides: bestYGuide ? [bestYGuide] : [],
        lock: {
            xPos: bestXGuide ? bestXGuide.pos : -1,
            xKind: bestXGuide ? bestXGuide.kind : "",
            yPos: bestYGuide ? bestYGuide.pos : -1,
            yKind: bestYGuide ? bestYGuide.kind : ""
        }
    };
}
