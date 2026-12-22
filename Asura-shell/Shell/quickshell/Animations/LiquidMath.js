.pragma library

// Pure math engine for Asura's liquid popout geometry and velocity-driven spring deformation.
// Designed for zero-allocation-heavy QML usage and direct Node.js unit testing.

function clamp(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v));
}

function createSpringState() {
    return {
        dm00: 1.0,
        dm01: 0.0,
        dm11: 1.0,
        vel00: 0.0,
        vel01: 0.0,
        vel11: 0.0,
        active: false
    };
}

function resetSpringState(state) {
    state.dm00 = 1.0;
    state.dm01 = 0.0;
    state.dm11 = 1.0;
    state.vel00 = 0.0;
    state.vel01 = 0.0;
    state.vel11 = 0.0;
    state.active = false;
    return state;
}

// Area-preserving underdamped spring integrator (adapted from Ryoku BlobRect::updatePhysics).
// Substeps dt into <= 8ms increments with implicit damping so hitches never diverge.
function stepLiquidSpring(state, velX, velY, dt, opts) {
    opts = opts || {};
    var deformAmount = (opts.deformAmount !== undefined) ? opts.deformAmount : 0.06;
    var maxStretch = (opts.maxStretch !== undefined) ? opts.maxStretch : Math.max(0.02, Math.min(0.22, deformAmount * 1.8));
    var stretchScale = (opts.stretchScale !== undefined) ? opts.stretchScale : (deformAmount * 0.00075);
    var stiffness = (opts.stiffness !== undefined) ? opts.stiffness : 340.0;
    var damping = (opts.damping !== undefined) ? opts.damping : 22.0;
    var speedThreshold = (opts.speedThreshold !== undefined) ? opts.speedThreshold : 12.0;
    var jumpSpeedCap = (opts.jumpSpeedCap !== undefined) ? opts.jumpSpeedCap : 9000.0;

    if (deformAmount <= 0.0005 || !isFinite(dt) || dt <= 0.0001) {
        return state;
    }

    // Clamp extreme pause dt so a stalled frame cannot blow up the spring
    var clampedDt = Math.min(dt, 0.1);
    var vx = isFinite(velX) ? velX : 0.0;
    var vy = isFinite(velY) ? velY : 0.0;
    var speed = Math.sqrt(vx * vx + vy * vy);

    // Coordinate teleports (e.g. snapping anchor when opening from closed) are not motion
    if (speed > jumpSpeedCap) {
        vx = 0.0;
        vy = 0.0;
        speed = 0.0;
    }

    if (!state.active) {
        if (speed < speedThreshold)
            return state;
        state.active = true;
    }

    var target00 = 1.0;
    var target01 = 0.0;
    var target11 = 1.0;

    if (speed >= speedThreshold) {
        var targetStretch = 1.0 + Math.min(speed * stretchScale, maxStretch);
        var targetCompress = 1.0 / targetStretch;
        var cosA = vx / speed;
        var sinA = vy / speed;
        var cos2 = cosA * cosA;
        var sin2 = sinA * sinA;
        var cs = cosA * sinA;

        target00 = targetStretch * cos2 + targetCompress * sin2;
        target01 = (targetStretch - targetCompress) * cs;
        target11 = targetStretch * sin2 + targetCompress * cos2;
    }

    var steps = Math.max(1, Math.ceil(clampedDt / 0.008));
    var h = clampedDt / steps;
    var invDamp = 1.0 / (1.0 + damping * h);

    for (var i = 0; i < steps; i++) {
        state.vel00 = (state.vel00 - stiffness * (state.dm00 - target00) * h) * invDamp;
        state.dm00 += state.vel00 * h;

        state.vel01 = (state.vel01 - stiffness * (state.dm01 - target01) * h) * invDamp;
        state.dm01 += state.vel01 * h;

        state.vel11 = (state.vel11 - stiffness * (state.dm11 - target11) * h) * invDamp;
        state.dm11 += state.vel11 * h;
    }

    // Divergence guard: snap to identity if integration ever leaves physical bounds
    if (!isFinite(state.dm00) || !isFinite(state.dm01) || !isFinite(state.dm11) ||
        Math.abs(state.dm00 - 1.0) > 1.0 || Math.abs(state.dm01) > 1.0 || Math.abs(state.dm11 - 1.0) > 1.0) {
        return resetSpringState(state);
    }

    // Rest detection: stop FrameAnimation once deformation is visually imperceptible
    var eps = 0.0015;
    var velEps = 0.015;
    if (speed < speedThreshold &&
        Math.abs(state.dm00 - 1.0) < eps &&
        Math.abs(state.dm01) < eps &&
        Math.abs(state.dm11 - 1.0) < eps &&
        Math.abs(state.vel00) < velEps &&
        Math.abs(state.vel01) < velEps &&
        Math.abs(state.vel11) < velEps) {
        return resetSpringState(state);
    }

    return state;
}

// Returns row-major 4x4 elements for T(pivot) * M * T(-pivot)
function buildAnchoredMatrix(dm00, dm01, dm11, pivotX, pivotY) {
    var px = isFinite(pivotX) ? pivotX : 0.0;
    var py = isFinite(pivotY) ? pivotY : 0.0;
    var tx = px - (dm00 * px + dm01 * py);
    var ty = py - (dm01 * px + dm11 * py);
    return [
        dm00, dm01, 0.0, tx,
        dm01, dm11, 0.0, ty,
        0.0,  0.0,  1.0, 0.0,
        0.0,  0.0,  0.0, 1.0
    ];
}

// Computes resting clip rect, animated clip rect, SDF blob rect (with neck & burial),
// wall-hug flags, per-corner radii (TR, BR, BL, TL), and static Wayland input mask rect.
function computePopoutGeometry(params) {
    var edge = params.edge || "top";
    var vertical = (edge === "left" || edge === "right");
    var span = Math.max(1, params.span || 1920);
    var depth = Math.max(1, params.depth || 1080);
    var barThickness = Math.max(0, params.barThickness || 36);
    var openW = Math.max(0, params.openW || 0);
    var openH = Math.max(0, params.openH || 0);
    var alongCenter = (params.alongCenter !== undefined) ? params.alongCenter : -1;
    var prog = (params.prog !== undefined) ? params.prog : 0;
    var p01 = clamp(prog, 0.0, 1.0);
    var pGrowth = Math.max(0.0, prog);
    var weldToBar = (params.weldToBar !== undefined) ? !!params.weldToBar : true;
    var smoothK = weldToBar ? Math.max(0, params.smoothK || 0) : 0;
    var cardRadius = Math.max(0, params.cardRadius || 20);
    var edgeGap = weldToBar ? Math.max(0, params.edgeGap || 0) : Math.max(6, params.edgeGap || 8);
    var edgeInset = (params.edgeInset !== undefined) ? Math.max(0, params.edgeInset) : 12;
    var minBound = (params.minBound !== undefined) ? params.minBound : 0;
    var maxBound = (params.maxBound !== undefined) ? params.maxBound : span;
    var availSpan = Math.max(0, maxBound - minBound);
    var allowWallHug = (params.allowWallHug !== undefined) ? (!!params.allowWallHug && weldToBar) : weldToBar;

    var alongSize = vertical ? openH : openW;
    var rawAlong = (alongCenter >= 0)
        ? (alongCenter - alongSize / 2.0)
        : (minBound + (availSpan - alongSize) / 2.0);

    var clampedAlong;
    if (alongSize >= availSpan - edgeInset * 2.0) {
        clampedAlong = minBound + Math.max(0, (availSpan - alongSize) / 2.0);
    } else {
        clampedAlong = clamp(rawAlong, minBound + edgeInset, maxBound - alongSize - edgeInset);
    }

    var edgeSnap = allowWallHug ? Math.max(edgeInset + 2.0, smoothK * 1.5) : 0.0;
    var hugStart = allowWallHug && alongSize > 0 && (clampedAlong - minBound <= edgeSnap);
    var hugEnd = allowWallHug && alongSize > 0 && !hugStart && (maxBound - (clampedAlong + alongSize) <= edgeSnap);

    var restAlong = hugStart
        ? minBound
        : (hugEnd ? Math.max(minBound, maxBound - alongSize) : clampedAlong);

    // Bud from the exact icon footprint (never a 0px needle, never shifted away from the icon)
    var defaultTrigger = Math.min(alongSize, Math.max(44, alongSize * 0.22));
    var triggerSpan = (params.triggerSpan !== undefined && params.triggerSpan > 0)
        ? Math.min(alongSize, Math.max(36, params.triggerSpan))
        : defaultTrigger;

    var iconCenter = (alongCenter >= 0)
        ? alongCenter
        : (restAlong + alongSize * 0.5);
    var startAlong = clamp(iconCenter - triggerSpan * 0.5, minBound, Math.max(minBound, maxBound - triggerSpan));
    var endAlong = restAlong;

    var curW, curH, clipX, clipY;
    var maskX, maskY, maskW, maskH;
    var blobX, blobY, blobW, blobH;

    var neck = weldToBar ? (barThickness + smoothK) : 0.0;
    var burial = weldToBar ? ((1.0 - p01) * smoothK) : 0.0;
    // Ramp wall-hug neck only as the blooming card actually reaches the screen wall
    var hugRamp = clamp((p01 - 0.65) / 0.35, 0.0, 1.0);
    var hugNeckStart = (weldToBar && hugStart) ? ((smoothK + 24.0) * hugRamp) : 0.0;
    var hugNeckEnd = (weldToBar && hugEnd) ? ((smoothK + 24.0) * hugRamp) : 0.0;

    if (!vertical) {
        curW = (openW > 0 && pGrowth > 0.001) ? (triggerSpan + (openW - triggerSpan) * p01) : 0.0;
        curH = (openH > 0 && pGrowth > 0.001) ? (openH * pGrowth) : 0.0;

        clipX = startAlong + (endAlong - startAlong) * p01;
        clipY = (edge === "top")
            ? (barThickness + edgeGap * p01)
            : (depth - barThickness - curH - edgeGap * p01);

        maskX = restAlong;
        maskY = (edge === "top") ? (barThickness + edgeGap) : (depth - barThickness - openH - edgeGap);
        maskW = openW;
        maskH = openH;

        blobX = clipX - hugNeckStart;
        blobW = Math.max(0.0, curW + hugNeckStart + hugNeckEnd);
        if (edge === "top") {
            blobY = clipY - neck;
            blobH = (curH > 0 || pGrowth > 0.004) ? Math.max(0.0, curH + neck - burial) : 0.0;
        } else {
            blobY = clipY + burial;
            blobH = (curH > 0 || pGrowth > 0.004) ? Math.max(0.0, curH + neck - burial) : 0.0;
        }
    } else {
        curW = (openW > 0 && pGrowth > 0.001) ? (openW * pGrowth) : 0.0;
        curH = (openH > 0 && pGrowth > 0.001) ? (triggerSpan + (openH - triggerSpan) * p01) : 0.0;

        clipX = (edge === "left")
            ? (barThickness + edgeGap * p01)
            : (depth - barThickness - curW - edgeGap * p01);
        clipY = startAlong + (endAlong - startAlong) * p01;

        maskX = (edge === "left") ? (barThickness + edgeGap) : (depth - barThickness - openW - edgeGap);
        maskY = restAlong;
        maskW = openW;
        maskH = openH;

        blobY = clipY - hugNeckStart;
        blobH = Math.max(0.0, curH + hugNeckStart + hugNeckEnd);
        if (edge === "left") {
            blobX = clipX - neck;
            blobW = (curW > 0 || pGrowth > 0.004) ? Math.max(0.0, curW + neck - burial) : 0.0;
        } else {
            blobX = clipX + burial;
            blobW = (curW > 0 || pGrowth > 0.004) ? Math.max(0.0, curW + neck - burial) : 0.0;
        }
    }

    // Per-corner radii: (topRight, bottomRight, bottomLeft, topLeft) matching sdRoundedBox4.
    // Wall-hugged corners stay rounded while blooming out of an icon and smoothly square off as they meet the wall.
    var hugStartFactor = (weldToBar && hugStart) ? (1.0 - hugRamp) : 1.0;
    var hugEndFactor = (weldToBar && hugEnd) ? (1.0 - hugRamp) : 1.0;

    var tl = (weldToBar && (edge === "top" || edge === "left")) ? 0.0 : (cardRadius * hugStartFactor);
    var tr = (weldToBar && (edge === "top" || edge === "right")) ? 0.0 : (cardRadius * (vertical ? hugStartFactor : hugEndFactor));
    var bl = (weldToBar && (edge === "bottom" || edge === "left")) ? 0.0 : (cardRadius * (vertical ? hugEndFactor : hugStartFactor));
    var br = (weldToBar && (edge === "bottom" || edge === "right")) ? 0.0 : (cardRadius * hugEndFactor);

    return {
        visible: pGrowth > 0.004 && openW > 0 && openH > 0,
        restAlong: restAlong,
        hugStart: hugStart,
        hugEnd: hugEnd,
        clipX: clipX,
        clipY: clipY,
        clipW: curW,
        clipH: curH,
        blobX: blobX,
        blobY: blobY,
        blobW: blobW,
        blobH: blobH,
        neck: neck,
        burial: burial,
        maskX: maskX,
        maskY: maskY,
        maskW: maskW,
        maskH: maskH,
        radii: { tr: tr, br: br, bl: bl, tl: tl }
    };
}
