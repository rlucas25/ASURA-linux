.pragma library

// 3-Axis Desktop Clock Widget Configuration & Geometry Helper.
// Axes:
//   1. style:       "simple" | "material" | "paper" | "analog" | "blossom" | "dotmatrix" | "outline" | "orbital"
//   2. orientation: "horizontal" | "vertical"
//   3. showDate:    true | false
// Plus:
//   4. use24h:      true | false (for digital styles)
//   5. showBackground: true | false (universal per-widget M3 glass backdrop)

var STYLES = [
    {
        "id": "simple",
        "label": "Simple",
        "icon": "text_fields",
        "analog": false,
        "desc": "Clean floating typography over wallpaper"
    },
    {
        "id": "material",
        "label": "Expressive",
        "icon": "palette",
        "analog": false,
        "desc": "Sculptural Material You interlocking display digits"
    },
    {
        "id": "paper",
        "label": "Paper",
        "icon": "style",
        "analog": false,
        "desc": "Tactile flip-clock and tear-off calendar cards"
    },
    {
        "id": "analog",
        "label": "Analog",
        "icon": "schedule",
        "analog": true,
        "desc": "Borderless classic analog dial with numerals"
    },
    {
        "id": "blossom",
        "label": "Blossom",
        "icon": "local_florist",
        "analog": true,
        "desc": "Organic 12-lobe Material You scalloped analog dial"
    },
    {
        "id": "dotmatrix",
        "label": "Dot Matrix",
        "icon": "blur_on",
        "analog": false,
        "desc": "Retro LED circular dot-matrix numerals"
    },
    {
        "id": "outline",
        "label": "Outline",
        "icon": "format_shapes",
        "analog": false,
        "desc": "Hollow editorial outlined display digits"
    },
    {
        "id": "orbital",
        "label": "Orbital",
        "icon": "donut_large",
        "analog": false,
        "desc": "Circular seconds ring around centered digital time"
    },
    {
        "id": "pixelart",
        "label": "Pixel",
        "icon": "grid_on",
        "analog": false,
        "desc": "8-bit chunky square-pixel arcade numerals"
    },
    {
        "id": "ascii",
        "label": "ASCII",
        "icon": "terminal",
        "analog": false,
        "desc": "Retro terminal block-character ASCII art clock"
    },
    {
        "id": "cyber",
        "label": "Cyber",
        "icon": "bolt",
        "analog": false,
        "desc": "Cyber-brutalist chamfered HUD telemetry clock"
    }
];

var ORIENTATIONS = [
    {
        "id": "horizontal",
        "label": "Horizontal",
        "icon": "crop_landscape"
    },
    {
        "id": "vertical",
        "label": "Vertical",
        "icon": "crop_portrait"
    }
];

var DEFAULT_OPTIONS = {
    "style": "simple",
    "orientation": "horizontal",
    "showDate": false,
    "use24h": false,
    "showBackground": false
};

function getStyleMeta(styleId) {
    var target = String(styleId || "").trim().toLowerCase();
    for (var i = 0; i < STYLES.length; i++) {
        if (STYLES[i].id === target)
            return STYLES[i];
    }
    return STYLES[0];
}

function _isValidStyle(val) {
    for (var i = 0; i < STYLES.length; i++) {
        if (STYLES[i].id === val)
            return true;
    }
    return false;
}

function _isValidOrientation(val) {
    for (var i = 0; i < ORIENTATIONS.length; i++) {
        if (ORIENTATIONS[i].id === val)
            return true;
    }
    return false;
}

// Normalizes modern options and transparently migrates legacy 3-mode clock widgets:
//   - "minimal"    -> simple + horizontal + showDate=false
//   - "stacked"    -> simple + vertical   + showDate=false
//   - "clock_date" -> material + horizontal + showDate=true
function normalizeClockOptions(rawOptions, legacyMode, defaultUse24h) {
    var opts = (rawOptions && typeof rawOptions === "object") ? rawOptions : {};
    var mode = String(legacyMode || "minimal").trim().toLowerCase();

    var fallbackStyle = "simple";
    var fallbackOrientation = "horizontal";
    var fallbackShowDate = false;

    if (mode === "stacked") {
        fallbackStyle = "simple";
        fallbackOrientation = "vertical";
        fallbackShowDate = false;
    } else if (mode === "clock_date") {
        fallbackStyle = "material";
        fallbackOrientation = "horizontal";
        fallbackShowDate = true;
    }

    var styleRaw = (opts.style !== undefined && opts.style !== null)
        ? String(opts.style).trim().toLowerCase()
        : "";
    var orientRaw = (opts.orientation !== undefined && opts.orientation !== null)
        ? String(opts.orientation).trim().toLowerCase()
        : "";

    var style = _isValidStyle(styleRaw) ? styleRaw : fallbackStyle;
    var orientation = _isValidOrientation(orientRaw) ? orientRaw : fallbackOrientation;
    var showDate = (opts.showDate !== undefined && opts.showDate !== null)
        ? Boolean(opts.showDate)
        : fallbackShowDate;
    var use24h = (opts.use24h !== undefined && opts.use24h !== null)
        ? Boolean(opts.use24h)
        : Boolean(defaultUse24h);
    var showBackground = (opts.showBackground !== undefined && opts.showBackground !== null)
        ? Boolean(opts.showBackground)
        : false;

    return {
        "style": style,
        "orientation": orientation,
        "showDate": showDate,
        "use24h": use24h,
        "showBackground": showBackground
    };
}

// Computes exact base bounding box (at scale = 1.0) for any (style, orientation, showDate) tuple.
// Note: universal showBackground padding is added centrally by DesktopWidgetService.getWidgetBaseSize().
function computeClockBaseSize(options) {
    var norm = normalizeClockOptions(options, "minimal", false);
    var style = norm.style;
    var vertical = (norm.orientation === "vertical");
    var withDate = norm.showDate;

    if (style === "material") {
        if (vertical) {
            return withDate
                ? { "baseW": 212, "baseH": 258 }
                : { "baseW": 212, "baseH": 216 };
        }
        return withDate
            ? { "baseW": 356, "baseH": 146 }
            : { "baseW": 356, "baseH": 112 };
    }

    if (style === "paper") {
        if (vertical) {
            return withDate
                ? { "baseW": 158, "baseH": 362 }
                : { "baseW": 158, "baseH": 254 };
        }
        return withDate
            ? { "baseW": 388, "baseH": 148 }
            : { "baseW": 274, "baseH": 148 };
    }

    if (style === "analog") {
        if (vertical) {
            return withDate
                ? { "baseW": 224, "baseH": 264 }
                : { "baseW": 216, "baseH": 216 };
        }
        return withDate
            ? { "baseW": 370, "baseH": 208 }
            : { "baseW": 216, "baseH": 216 };
    }

    if (style === "blossom") {
        if (vertical) {
            return withDate
                ? { "baseW": 226, "baseH": 266 }
                : { "baseW": 222, "baseH": 222 };
        }
        return withDate
            ? { "baseW": 374, "baseH": 214 }
            : { "baseW": 222, "baseH": 222 };
    }

    if (style === "dotmatrix") {
        if (vertical) {
            return withDate
                ? { "baseW": 196, "baseH": 254 }
                : { "baseW": 196, "baseH": 218 };
        }
        return withDate
            ? { "baseW": 356, "baseH": 134 }
            : { "baseW": 356, "baseH": 100 };
    }

    if (style === "outline") {
        if (vertical) {
            return withDate
                ? { "baseW": 202, "baseH": 256 }
                : { "baseW": 202, "baseH": 216 };
        }
        return withDate
            ? { "baseW": 340, "baseH": 144 }
            : { "baseW": 340, "baseH": 108 };
    }

    if (style === "orbital") {
        if (vertical) {
            return withDate
                ? { "baseW": 224, "baseH": 260 }
                : { "baseW": 216, "baseH": 216 };
        }
        return withDate
            ? { "baseW": 366, "baseH": 208 }
            : { "baseW": 216, "baseH": 216 };
    }

    if (style === "pixelart") {
        if (vertical) {
            return withDate
                ? { "baseW": 182, "baseH": 254 }
                : { "baseW": 182, "baseH": 214 };
        }
        return withDate
            ? { "baseW": 360, "baseH": 134 }
            : { "baseW": 360, "baseH": 100 };
    }

    if (style === "ascii") {
        if (vertical) {
            return withDate
                ? { "baseW": 184, "baseH": 240 }
                : { "baseW": 184, "baseH": 212 };
        }
        return withDate
            ? { "baseW": 392, "baseH": 136 }
            : { "baseW": 392, "baseH": 104 };
    }

    if (style === "cyber") {
        if (vertical) {
            return withDate
                ? { "baseW": 212, "baseH": 260 }
                : { "baseW": 212, "baseH": 218 };
        }
        return withDate
            ? { "baseW": 380, "baseH": 152 }
            : { "baseW": 380, "baseH": 118 };
    }

    // "simple"
    if (vertical) {
        return withDate
            ? { "baseW": 196, "baseH": 258 }
            : { "baseW": 182, "baseH": 224 };
    }
    return withDate
        ? { "baseW": 300, "baseH": 138 }
        : { "baseW": 276, "baseH": 108 };
}
