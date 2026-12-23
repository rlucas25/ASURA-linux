.pragma library

var STYLES = [
    { "id": "checklist", "label": "Checklist", "icon": "checklist" },
    { "id": "material",  "label": "Expressive", "icon": "palette" },
    { "id": "paper",     "label": "Paper",     "icon": "style" },
    { "id": "focus",     "label": "Focus",     "icon": "center_focus_strong" },
    { "id": "terminal",  "label": "ASCII",     "icon": "terminal" }
];

var DEFAULT_OPTIONS = {
    "style": "checklist",
    "maxItems": 5,
    "showCompleted": false,
    "showHeader": true,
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

function normalizeTasksOptions(rawOptions) {
    var src = (rawOptions && typeof rawOptions === "object") ? rawOptions : {};
    var style = isValidStyle(src.style) ? String(src.style) : DEFAULT_OPTIONS.style;
    var rawMax = Number(src.maxItems);
    var maxItems = (rawMax === 3 || rawMax === 5 || rawMax === 8) ? rawMax : DEFAULT_OPTIONS.maxItems;
    var showCompleted = (src.showCompleted !== undefined) ? Boolean(src.showCompleted) : DEFAULT_OPTIONS.showCompleted;
    var showHeader = (src.showHeader !== undefined) ? Boolean(src.showHeader) : DEFAULT_OPTIONS.showHeader;
    var showBackground = (src.showBackground === true);

    return {
        "style": style,
        "maxItems": maxItems,
        "showCompleted": showCompleted,
        "showHeader": showHeader,
        "showBackground": showBackground
    };
}

function computeTasksBaseSize(options) {
    var norm = normalizeTasksOptions(options);
    var style = norm.style;
    var rows = norm.maxItems;
    var hdr = norm.showHeader;

    if (style === "material") {
        return { "baseW": 298, "baseH": (hdr ? 44 : 10) + rows * 40 + 8 };
    }

    if (style === "focus") {
        return { "baseW": 308, "baseH": hdr ? 116 : 92 };
    }

    if (style === "paper") {
        return { "baseW": 292, "baseH": (hdr ? 44 : 16) + rows * 34 + 14 };
    }

    if (style === "terminal") {
        return { "baseW": 312, "baseH": (hdr ? 36 : 16) + rows * 26 + 24 };
    }

    // checklist
    return { "baseW": 286, "baseH": (hdr ? 38 : 10) + rows * 34 + 8 };
}
