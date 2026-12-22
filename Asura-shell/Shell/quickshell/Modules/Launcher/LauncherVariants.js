.pragma library

// Pluggable registry of Launcher visual modes / variants ("capa" & layout distribution).
// Adding a new variant only requires:
//   1. Creating Modules/Launcher/Variants/<Name>Cover.qml (exposing implicitHeight)
//   2. Appending its descriptor to VARIANTS below.
// All hosts (AppDock, Bar, VerticalBar, EdgeLauncherWindow, CenterLauncher) and Settings (LauncherTab)
// automatically support every registered variant across all 5 positions.

var STANDARD_WIDTH = 470;

var VARIANTS = [
    {
        id: "default",
        label: "Default",
        icon: "view_list",
        hint: "Immediate compact app list and quick search",
        coverComponent: "",
        preferredWidth: STANDARD_WIDTH,
        hideDefaultListWhenIdle: false
    },
    {
        id: "zen",
        label: "Zen",
        icon: "spa",
        hint: "Living clock & wave cover, quick action chips, and recent apps before searching",
        coverComponent: "Variants/ZenCover.qml",
        preferredWidth: STANDARD_WIDTH,
        hideDefaultListWhenIdle: true
    }
];

function normalizeLauncherMode(raw) {
    if (raw === undefined || raw === null)
        return "default";
    var s = String(raw).trim().toLowerCase();
    if (s === "zen" || s === "zen mode")
        return "zen";
    for (var i = 0; i < VARIANTS.length; i++) {
        if (VARIANTS[i].id === s)
            return s;
    }
    return "default";
}

function getVariant(modeId) {
    var norm = normalizeLauncherMode(modeId);
    for (var i = 0; i < VARIANTS.length; i++) {
        if (VARIANTS[i].id === norm)
            return VARIANTS[i];
    }
    return VARIANTS[0];
}
