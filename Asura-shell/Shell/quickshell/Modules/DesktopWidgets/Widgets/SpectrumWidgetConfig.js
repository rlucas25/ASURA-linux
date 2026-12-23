.pragma library

var STYLES = [
    { "id": "bars",     "label": "Bars",      "icon": "equalizer" },
    { "id": "split",    "label": "Split",     "icon": "graphic_eq" },
    { "id": "segments", "label": "Segments",  "icon": "bar_chart" },
    { "id": "wave",     "label": "Wave",      "icon": "waves" },
    { "id": "dots",     "label": "Dots",      "icon": "grain" },
    { "id": "radial",   "label": "Radial",    "icon": "donut_large", "polar": true },
    { "id": "pixelart", "label": "Pixel", "icon": "grid_on" },
    { "id": "ascii",    "label": "ASCII",     "icon": "terminal" },
    { "id": "cyber",    "label": "Cyber",     "icon": "bolt" }
];

var ORIENTATIONS = [
    { "id": "horizontal", "label": "Horizontal", "icon": "crop_landscape" },
    { "id": "vertical",   "label": "Vertical",   "icon": "crop_portrait" }
];

var EDGES = [
    { "id": "none",   "label": "Free",        "icon": "open_with" },
    { "id": "bottom", "label": "Bottom Edge", "icon": "align_vertical_bottom" },
    { "id": "top",    "label": "Top Edge",    "icon": "align_vertical_top" },
    { "id": "left",   "label": "Left Edge",   "icon": "align_horizontal_left" },
    { "id": "right",  "label": "Right Edge",  "icon": "align_horizontal_right" }
];

var DEFAULT_OPTIONS = {
    "style": "bars",
    "orientation": "horizontal",
    "edge": "none",
    "barCount": 0,
    "spectrumOpacity": 1.0,
    "mirror": true,
    "peakCaps": false,
    "hideWhenIdle": true,
    "showBackground": false
};

function isValidStyle(styleId) {
    for (var i = 0; i < STYLES.length; i++) {
        if (STYLES[i].id === styleId)
            return true;
    }
    return false;
}

function getStyleMeta(styleId) {
    for (var i = 0; i < STYLES.length; i++) {
        if (STYLES[i].id === styleId)
            return STYLES[i];
    }
    return STYLES[0];
}

function normalizeSpectrumOptions(rawOptions) {
    var src = (rawOptions && typeof rawOptions === "object") ? rawOptions : {};
    var style = isValidStyle(src.style) ? String(src.style) : DEFAULT_OPTIONS.style;
    var rawEdge = String(src.edge || "none");
    var validEdge = (rawEdge === "bottom" || rawEdge === "top" || rawEdge === "left" || rawEdge === "right")
        ? rawEdge : "none";
    if (style === "radial")
        validEdge = "none";

    var orientation = (src.orientation === "vertical" || src.orientation === "horizontal")
        ? String(src.orientation)
        : DEFAULT_OPTIONS.orientation;
    if (validEdge === "bottom" || validEdge === "top")
        orientation = "horizontal";
    else if (validEdge === "left" || validEdge === "right")
        orientation = "vertical";

    var rawBars = Number(src.barCount);
    var barCount = (isFinite(rawBars) && rawBars > 0)
        ? Math.max(12, Math.min(96, Math.round(rawBars)))
        : 0;
    var rawOp = (src.spectrumOpacity !== undefined) ? Number(src.spectrumOpacity) : DEFAULT_OPTIONS.spectrumOpacity;
    var spectrumOpacity = isFinite(rawOp)
        ? Math.max(0.2, Math.min(1.0, Math.round(rawOp * 100) / 100))
        : 1.0;

    var mirror = (src.mirror !== undefined) ? Boolean(src.mirror) : DEFAULT_OPTIONS.mirror;
    var peakCaps = (src.peakCaps !== undefined) ? Boolean(src.peakCaps) : DEFAULT_OPTIONS.peakCaps;
    var hideWhenIdle = (src.hideWhenIdle !== undefined) ? Boolean(src.hideWhenIdle) : DEFAULT_OPTIONS.hideWhenIdle;
    var showBackground = (src.showBackground === true);

    return {
        "style": style,
        "orientation": orientation,
        "edge": validEdge,
        "barCount": barCount,
        "spectrumOpacity": spectrumOpacity,
        "mirror": mirror,
        "peakCaps": peakCaps,
        "hideWhenIdle": hideWhenIdle,
        "showBackground": showBackground
    };
}

function computeSpectrumBaseSize(options) {
    var norm = normalizeSpectrumOptions(options);
    var style = norm.style;
    var vertical = (norm.orientation === "vertical");

    if (style === "radial") {
        return { "baseW": 212, "baseH": 212 };
    }

    if (vertical) {
        if (style === "split")
            return { "baseW": 116, "baseH": 340 };
        return { "baseW": 98, "baseH": 340 };
    }

    if (style === "split")
        return { "baseW": 380, "baseH": 116 };
    if (style === "wave")
        return { "baseW": 392, "baseH": 106 };
    return { "baseW": 380, "baseH": 102 };
}

// Ryoku-inspired spectrum math helpers:

// Mirror band order around center so bass radiates cleanly outward to both edges.
function srcIndex(i, bands, mirror) {
    if (!mirror)
        return i;
    var c = Math.floor(bands / 2);
    return Math.max(0, Math.min(bands - 1, Math.abs(i - c)));
}

// Asymmetric one-pole attack/decay easing (frame-rate independent).
function easeLevel(cur, target, dt, attackTau, decayTau) {
    var tau = target > cur ? attackTau : decayTau;
    var k = 1.0 - Math.exp(-Math.max(0.001, dt) / Math.max(0.005, tau));
    return cur + (target - cur) * k;
}

// Resample raw Cava bar array (e.g. 20 bars) to target display band count with smooth interpolation.
function resample(src, n) {
    var out = new Array(n);
    var m = src ? src.length : 0;
    if (m === 0) {
        for (var z = 0; z < n; z++) out[z] = 0;
        return out;
    }
    if (m >= n) {
        for (var i = 0; i < n; i++) {
            var a = Math.floor(i * m / n);
            var b = Math.max(a + 1, Math.floor((i + 1) * m / n));
            var sum = 0;
            for (var j = a; j < b; j++) sum += Number(src[j] || 0);
            out[i] = sum / (b - a);
        }
    } else {
        for (var k = 0; k < n; k++) {
            var t = (n === 1) ? 0 : k * (m - 1) / (n - 1);
            var lo = Math.floor(t);
            var hi = Math.min(m - 1, lo + 1);
            var f = t - lo;
            out[k] = Number(src[lo] || 0) * (1 - f) + Number(src[hi] || 0) * f;
        }
    }
    return out;
}

// Synthetic lively preview wave (used in DIY Mode / tray previews when audio is silent).
function syntheticBands(n, phase, mirror) {
    var out = new Array(n);
    for (var i = 0; i < n; i++) {
        var idx = srcIndex(i, n, mirror);
        var u = (n <= 1) ? 0 : idx / (n - 1);
        var env = 0.24 + 0.68 * Math.exp(-Math.pow((u - 0.24) * 2.1, 2))
                + 0.34 * Math.exp(-Math.pow((u - 0.68) * 3.0, 2));
        var w1 = 0.5 + 0.5 * Math.sin(phase * 2.4 + u * 6.2);
        var w2 = 0.5 + 0.5 * Math.cos(phase * 3.7 - u * 10.5);
        out[i] = Math.max(0.08, Math.min(0.96, env * (0.58 + 0.28 * w1 + 0.14 * w2)));
    }
    return out;
}
