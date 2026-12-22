.pragma library

// Pure math & per-monitor integration resolver for the liquid adaptive Launcher.
// Tested directly via gjs in tests/test_launcher_integration.py.

function _clamp(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v));
}

function _lerp(a, b, t) {
    return a + (b - a) * t;
}

// Normalize legacy and current launcherPosition values into 5 pure position keys:
// "bottom" | "top" | "left" | "right" | "center"
function normalizeLauncherPosition(raw) {
    if (raw === undefined || raw === null)
        return "bottom";
    var s = String(raw).trim().toLowerCase();
    if (s === "" || s === "default" || s === "bar" || s === "bottom")
        return "bottom";
    if (s === "top")
        return "top";
    if (s === "left")
        return "left";
    if (s === "right")
        return "right";
    if (s === "center" || s === "centralizado" || s === "zen" || s === "zen mode")
        return "center";
    return "bottom";
}

function isEdgePosition(pos) {
    var p = normalizeLauncherPosition(pos);
    return p === "bottom" || p === "top" || p === "left" || p === "right";
}

// Resolve which host should own the Launcher on ONE specific monitor.
// Inputs:
//   launcherPosition: raw config string ("bottom" | "top" | "left" | "right" | "center")
//   barPosition: "top" | "bottom" | "left" | "right"
//   dockPosition: "bottom" | "top" | "left" | "right"
//   dockVisibleOnScreen: bool (DockService.shouldShowOnScreen(screenName))
// Returns:
//   {
//     host: "dock" | "bar" | "standalone" | "center",
//     edge: "bottom" | "top" | "left" | "right" | "center",
//     searchAtBottom: bool,
//     weldedToBar: bool
//   }
function resolveLauncherTarget(params) {
    var pos = normalizeLauncherPosition(params && params.launcherPosition);
    if (pos === "center") {
        return {
            host: "center",
            edge: "center",
            searchAtBottom: false,
            weldedToBar: false
        };
    }

    var barPos = String((params && params.barPosition) || "top").trim().toLowerCase();
    var dockPos = String((params && params.dockPosition) || "bottom").trim().toLowerCase();
    var dockVisible = Boolean(params && params.dockVisibleOnScreen);
    var barVisible = (params && params.barVisibleOnScreen !== undefined) ? Boolean(params.barVisibleOnScreen) : true;
    var searchAtBottom = (pos === "bottom");

    // Priority 1: Dock on this edge on THIS monitor (including when Dock is welded to Bar on same edge)
    if (dockVisible && dockPos === pos) {
        return {
            host: "dock",
            edge: pos,
            searchAtBottom: searchAtBottom,
            weldedToBar: (barVisible && barPos === pos)
        };
    }

    // Priority 2: Bar on this edge (when Bar is currently visible and no Dock occupies this edge on THIS monitor)
    if (barVisible && barPos === pos) {
        return {
            host: "bar",
            edge: pos,
            searchAtBottom: false, // Horizontal Bar embeds search inside the bar itself; Vertical Bar keeps search at top
            weldedToBar: true
        };
    }

    // Priority 3: Bare screen edge (neither Dock nor Bar on this edge on THIS monitor)
    return {
        host: "standalone",
        edge: pos,
        searchAtBottom: searchAtBottom,
        weldedToBar: false
    };
}

// Compute the interpolated morph rectangle for transforming AppDock -> Launcher
// while staying strictly flush against the screen edge (or welded to Bar at `barOffset`).
// Supports slight spring overshoot (progress > 1.0) safely without detaching from the anchor edge.
function computeDockMorphRect(params) {
    var edge = String((params && params.edge) || "bottom");
    var monW = Math.max(1, Number((params && params.monW) || 1920));
    var monH = Math.max(1, Number((params && params.monH) || 1080));
    var barOffset = Math.max(0, Number((params && params.barOffset) || 0));

    var dockX = Number((params && params.dockX) || 0);
    var dockY = Number((params && params.dockY) || 0);
    var dockW = Math.max(1, Number((params && params.dockW) || 240));
    var dockH = Math.max(1, Number((params && params.dockH) || 64));

    var targetW = Math.min(monW - 32, Math.max(280, Number((params && params.launcherW) || 517)));
    var targetH = Math.min(monH - barOffset - 32, Math.max(110, Number((params && params.launcherH) || 520)));

    var prog = Number((params && params.progress) || 0);
    if (!isFinite(prog))
        prog = 0;
    var tClamped = _clamp(prog, 0.0, 1.0);
    // Allow subtle damped spring overshoot on the growth axis only (never crossing below 0)
    var tGrow = Math.max(0.0, prog);

    var endX = 0;
    var endY = 0;
    if (edge === "bottom") {
        endX = (monW - targetW) * 0.5;
        endY = monH - barOffset - targetH;
    } else if (edge === "top") {
        endX = (monW - targetW) * 0.5;
        endY = barOffset;
    } else if (edge === "left") {
        endX = barOffset;
        endY = (monH - targetH) * 0.5;
    } else {
        // right
        endX = monW - barOffset - targetW;
        endY = (monH - targetH) * 0.5;
    }

    var w = Math.max(1, _lerp(dockW, targetW, (edge === "left" || edge === "right") ? tGrow : tClamped));
    var h = Math.max(1, _lerp(dockH, targetH, (edge === "bottom" || edge === "top") ? tGrow : tClamped));

    var x = 0;
    var y = 0;
    if (edge === "bottom") {
        x = _lerp(dockX + dockW * 0.5, endX + targetW * 0.5, tClamped) - w * 0.5;
        // Stay anchored flush to dock's bottom anchor edge (screen bottom or Bar inner edge)
        var anchorBottom = _lerp(dockY + dockH, monH - barOffset, tClamped);
        y = anchorBottom - h;
    } else if (edge === "top") {
        x = _lerp(dockX + dockW * 0.5, endX + targetW * 0.5, tClamped) - w * 0.5;
        y = _lerp(dockY, barOffset, tClamped);
    } else if (edge === "left") {
        x = _lerp(dockX, barOffset, tClamped);
        y = _lerp(dockY + dockH * 0.5, endY + targetH * 0.5, tClamped) - h * 0.5;
    } else {
        var anchorRight = _lerp(dockX + dockW, monW - barOffset, tClamped);
        x = anchorRight - w;
        y = _lerp(dockY + dockH * 0.5, endY + targetH * 0.5, tClamped) - h * 0.5;
    }

    // Clamp cross-axis strictly inside monitor bounds
    if (edge === "bottom" || edge === "top") {
        x = _clamp(x, 8, Math.max(8, monW - w - 8));
    } else {
        y = _clamp(y, 8, Math.max(8, monH - h - 8));
    }

    return {
        x: x,
        y: y,
        width: w,
        height: h,
        targetX: endX,
        targetY: endY,
        targetW: targetW,
        targetH: targetH
    };
}
