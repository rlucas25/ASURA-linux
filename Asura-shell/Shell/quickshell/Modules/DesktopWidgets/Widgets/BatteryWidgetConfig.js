.pragma library

var STYLES = [
    { "id": "liquid",   "label": "Liquid",   "icon": "water_drop" },
    { "id": "material", "label": "Expressive", "icon": "palette" },
    { "id": "orbital",  "label": "Orbital",  "icon": "donut_large" },
    { "id": "minimal",  "label": "Minimal",  "icon": "battery_5_bar" },
    { "id": "devices",  "label": "Pills",    "icon": "view_agenda" },
    { "id": "ascii",    "label": "ASCII",    "icon": "terminal" }
];

var ORIENTATIONS = [
    { "id": "horizontal", "label": "Horizontal", "icon": "crop_landscape" },
    { "id": "vertical",   "label": "Vertical",   "icon": "crop_portrait" }
];

var DEFAULT_OPTIONS = {
    "style": "liquid",
    "orientation": "horizontal",
    "showBluetooth": true,
    "showDetails": true,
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

function normalizeBatteryOptions(rawOptions) {
    var src = (rawOptions && typeof rawOptions === "object") ? rawOptions : {};
    var style = isValidStyle(src.style) ? String(src.style) : DEFAULT_OPTIONS.style;
    var orientation = (src.orientation === "vertical" || src.orientation === "horizontal")
        ? String(src.orientation)
        : DEFAULT_OPTIONS.orientation;
    var showBluetooth = (src.showBluetooth !== undefined) ? Boolean(src.showBluetooth) : DEFAULT_OPTIONS.showBluetooth;
    var showDetails = (src.showDetails !== undefined) ? Boolean(src.showDetails) : DEFAULT_OPTIONS.showDetails;
    var showBackground = (src.showBackground === true);

    return {
        "style": style,
        "orientation": orientation,
        "showBluetooth": showBluetooth,
        "showDetails": showDetails,
        "showBackground": showBackground
    };
}

function normalizeBatteryPct(rawVal) {
    var n = Number(rawVal);
    if (!isFinite(n) || n < 0)
        return -1;
    var pct = n <= 1.0 ? Math.round(n * 100) : Math.round(n);
    return Math.max(0, Math.min(100, pct));
}

function computeBatteryBaseSize(options) {
    var norm = normalizeBatteryOptions(options);
    var style = norm.style;
    var vertical = (norm.orientation === "vertical");
    var bt = norm.showBluetooth;
    var det = norm.showDetails;

    if (style === "orbital") {
        if (vertical)
            return { "baseW": 182, "baseH": 168 + (det ? 28 : 0) + (bt ? 38 : 0) };
        return { "baseW": 270 + (bt ? 52 : 0), "baseH": 144 };
    }

    if (style === "devices") {
        if (vertical)
            return { "baseW": 256, "baseH": 196 + (det ? 28 : 0) };
        return { "baseW": 356, "baseH": 116 + (det ? 28 : 0) };
    }

    if (style === "minimal") {
        if (vertical)
            return { "baseW": 196, "baseH": 112 + (det ? 24 : 0) + (bt ? 34 : 0) };
        return { "baseW": 272 + (bt ? 46 : 0), "baseH": 88 + (det ? 18 : 0) };
    }

    if (style === "material") {
        if (vertical)
            return { "baseW": 196, "baseH": 156 + (det ? 36 : 0) + (bt ? 52 : 0) };
        return { "baseW": 336, "baseH": 124 + (bt ? 24 : 0) };
    }

    if (style === "ascii") {
        if (vertical)
            return { "baseW": 236, "baseH": 124 + (det ? 22 : 0) + (bt ? 44 : 0) };
        return { "baseW": 324, "baseH": 94 + (det ? 20 : 0) + (bt ? 38 : 0) };
    }

    // liquid
    if (vertical)
        return { "baseW": 168, "baseH": 188 + (det ? 26 : 0) + (bt ? 36 : 0) };
    return { "baseW": 308, "baseH": 116 + (det ? 22 : 0) + (bt ? 28 : 0) };
}
