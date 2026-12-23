.pragma library

var STYLES = [
    { "id": "rings",     "label": "Rings",      "icon": "donut_large" },
    { "id": "material",  "label": "Expressive", "icon": "palette" },
    { "id": "pills",     "label": "Pills",      "icon": "view_agenda" },
    { "id": "sparkline", "label": "Sparkline",  "icon": "show_chart" },
    { "id": "dotmatrix", "label": "Dot Matrix", "icon": "blur_on" },
    { "id": "minimal",   "label": "Minimal",    "icon": "text_fields" }
];

var ORIENTATIONS = [
    { "id": "horizontal", "label": "Horizontal", "icon": "crop_landscape" },
    { "id": "vertical",   "label": "Vertical",   "icon": "crop_portrait" }
];

var DEFAULT_OPTIONS = {
    "style": "rings",
    "orientation": "horizontal",
    "showCpu": true,
    "showRam": true,
    "showGpu": true,
    "showTemp": true,
    "showLabels": true,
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

function normalizeSysMonOptions(rawOptions) {
    var src = (rawOptions && typeof rawOptions === "object") ? rawOptions : {};
    var style = isValidStyle(src.style) ? String(src.style) : DEFAULT_OPTIONS.style;
    var orientation = (src.orientation === "vertical" || src.orientation === "horizontal")
        ? String(src.orientation)
        : DEFAULT_OPTIONS.orientation;
    var showCpu = (src.showCpu !== undefined) ? Boolean(src.showCpu) : DEFAULT_OPTIONS.showCpu;
    var showRam = (src.showRam !== undefined) ? Boolean(src.showRam) : DEFAULT_OPTIONS.showRam;
    var showGpu = (src.showGpu !== undefined) ? Boolean(src.showGpu) : DEFAULT_OPTIONS.showGpu;
    var showTemp = (src.showTemp !== undefined) ? Boolean(src.showTemp) : DEFAULT_OPTIONS.showTemp;
    if (!showCpu && !showRam && !showGpu && !showTemp)
        showCpu = true;
    var showLabels = (src.showLabels !== undefined) ? Boolean(src.showLabels) : DEFAULT_OPTIONS.showLabels;
    var showBackground = (src.showBackground === true);

    return {
        "style": style,
        "orientation": orientation,
        "showCpu": showCpu,
        "showRam": showRam,
        "showGpu": showGpu,
        "showTemp": showTemp,
        "showLabels": showLabels,
        "showBackground": showBackground
    };
}

function activeMetricCount(norm) {
    var c = 0;
    if (norm.showCpu) c++;
    if (norm.showRam) c++;
    if (norm.showGpu) c++;
    if (norm.showTemp) c++;
    return Math.max(1, c);
}

function computeSysMonBaseSize(options) {
    var norm = normalizeSysMonOptions(options);
    var style = norm.style;
    var vertical = (norm.orientation === "vertical");
    var count = activeMetricCount(norm);

    if (style === "rings") {
        if (vertical)
            return { "baseW": 116, "baseH": Math.max(112, count * 92 + 12) };
        return { "baseW": Math.max(112, count * 96 + 12), "baseH": 114 };
    }

    if (style === "material") {
        if (vertical)
            return { "baseW": 124, "baseH": Math.max(126, count * 118 + 14) };
        return { "baseW": Math.max(126, count * 108 + 18), "baseH": 128 };
    }

    if (style === "pills") {
        if (vertical)
            return { "baseW": 256, "baseH": Math.max(80, count * 52 + 12) };
        return { "baseW": Math.max(164, count * 108 + 16), "baseH": 116 };
    }

    if (style === "sparkline") {
        var graphCount = (norm.showCpu ? 1 : 0) + (norm.showRam ? 1 : 0) + (norm.showGpu ? 1 : 0);
        if (graphCount === 0) graphCount = 1;
        if (vertical)
            return { "baseW": 248, "baseH": Math.max(96, graphCount * 66 + (norm.showTemp ? 30 : 12)) };
        return { "baseW": Math.max(196, graphCount * 124 + 16), "baseH": 118 };
    }

    if (style === "dotmatrix") {
        if (vertical)
            return { "baseW": 236, "baseH": Math.max(76, count * 42 + 14) };
        return { "baseW": Math.max(140, count * 84 + 16), "baseH": 118 };
    }

    // minimal
    if (vertical)
        return { "baseW": 196, "baseH": Math.max(58, count * 42 + 12) };
    return { "baseW": Math.max(140, count * 92 + 16), "baseH": 76 };
}
