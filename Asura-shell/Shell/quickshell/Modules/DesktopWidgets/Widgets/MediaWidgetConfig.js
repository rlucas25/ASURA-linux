.pragma library

var STYLES = [
    { "id": "minimal",  "label": "Minimal",   "icon": "music_note" },
    { "id": "vinyl",    "label": "Vinyl",     "icon": "album" },
    { "id": "material", "label": "Expressive", "icon": "palette" },
    { "id": "paper",    "label": "Paper",     "icon": "style" },
    { "id": "pixelart", "label": "Pixel",      "icon": "grid_on" },
    { "id": "ascii",    "label": "ASCII",     "icon": "terminal" },
    { "id": "cyber",    "label": "Cyber",     "icon": "bolt" }
];

var ORIENTATIONS = [
    { "id": "horizontal", "label": "Horizontal", "icon": "crop_landscape" },
    { "id": "vertical",   "label": "Vertical",   "icon": "crop_portrait" }
];

var DEFAULT_OPTIONS = {
    "style": "material",
    "orientation": "horizontal",
    "showControls": true,
    "showProgress": true,
    "hideWhenIdle": false,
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

function normalizeMediaOptions(rawOptions) {
    var src = (rawOptions && typeof rawOptions === "object") ? rawOptions : {};
    var style = isValidStyle(src.style) ? String(src.style) : DEFAULT_OPTIONS.style;
    var orientation = (src.orientation === "vertical" || src.orientation === "horizontal")
        ? String(src.orientation)
        : DEFAULT_OPTIONS.orientation;
    var showControls = (src.showControls !== undefined) ? Boolean(src.showControls) : DEFAULT_OPTIONS.showControls;
    var showProgress = (src.showProgress !== undefined) ? Boolean(src.showProgress) : DEFAULT_OPTIONS.showProgress;
    var hideWhenIdle = (src.hideWhenIdle !== undefined) ? Boolean(src.hideWhenIdle) : DEFAULT_OPTIONS.hideWhenIdle;
    var showBackground = (src.showBackground === true);

    return {
        "style": style,
        "orientation": orientation,
        "showControls": showControls,
        "showProgress": showProgress,
        "hideWhenIdle": hideWhenIdle,
        "showBackground": showBackground
    };
}

function computeMediaBaseSize(options) {
    var norm = normalizeMediaOptions(options);
    var style = norm.style;
    var vertical = (norm.orientation === "vertical");
    var ctrls = norm.showControls;
    var prog = norm.showProgress;

    if (style === "vinyl") {
        if (vertical) {
            var vh = 214 + (ctrls ? 44 : 0);
            return { "baseW": 216, "baseH": vh };
        }
        return { "baseW": 348, "baseH": 146 };
    }

    if (style === "material") {
        if (vertical) {
            var mvh = 196 + (prog ? 38 : 0) + (ctrls ? 50 : 0);
            return { "baseW": 244, "baseH": mvh };
        }
        var mhh = 96 + (prog ? 36 : 0) + (ctrls ? 48 : 0);
        return { "baseW": 344, "baseH": mhh };
    }

    if (style === "paper") {
        if (vertical) {
            var pvh = 228 + (prog ? 24 : 0) + (ctrls ? 50 : 0);
            return { "baseW": 230, "baseH": pvh };
        }
        var phh = 138 + (prog ? 18 : 0);
        return { "baseW": 374, "baseH": phh };
    }

    if (style === "pixelart") {
        if (vertical) {
            var pxvh = 212 + (prog ? 24 : 0) + (ctrls ? 46 : 0);
            return { "baseW": 228, "baseH": pxvh };
        }
        var pxhh = 128 + (prog ? 18 : 0);
        return { "baseW": 368, "baseH": pxhh };
    }

    if (style === "ascii") {
        if (vertical) {
            var avh = 186 + (prog ? 28 : 0) + (ctrls ? 34 : 0);
            return { "baseW": 252, "baseH": avh };
        }
        var ahh = 96 + (prog ? 22 : 0) + (ctrls ? 28 : 0);
        return { "baseW": 384, "baseH": ahh };
    }

    if (style === "cyber") {
        if (vertical) {
            var cvh = 222 + (prog ? 26 : 0) + (ctrls ? 48 : 0);
            return { "baseW": 236, "baseH": cvh };
        }
        var chh = 136 + (prog ? 20 : 0);
        return { "baseW": 384, "baseH": chh };
    }

    // minimal
    if (vertical) {
        var svh = 124 + (prog ? 18 : 0) + (ctrls ? 42 : 0);
        return { "baseW": 244, "baseH": svh };
    }
    var shh = 74 + (prog ? 16 : 0) + (ctrls ? 34 : 0);
    return { "baseW": 332, "baseH": shh };
}
