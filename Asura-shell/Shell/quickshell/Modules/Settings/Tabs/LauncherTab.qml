import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services
import "../Components"
import "../../Launcher/LauncherMath.js" as LauncherMath
import "../../Launcher/LauncherVariants.js" as LauncherVariants

ColumnLayout {
    id: tabRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    readonly property string effPos: Config.effectiveLauncherPosition
    readonly property string effMode: Config.effectiveLauncherMode
    readonly property var currentIntegration: LauncherMath.resolveLauncherTarget({
        launcherPosition: effPos,
        barPosition: Config.barPosition,
        dockPosition: Config.dockPosition,
        dockVisibleOnScreen: Config.dockEnabled
    })
    readonly property var currentVariant: LauncherVariants.getVariant(effMode)

    readonly property string integrationDescription: {
        var edgeName = effPos.charAt(0).toUpperCase() + effPos.slice(1);
        if (currentIntegration.host === "dock") {
            return currentIntegration.weldedToBar
                ? qsTr("Transforms the Dock (welded to Bar) on the %1 edge").arg(edgeName)
                : qsTr("Transforms the Dock directly on the %1 edge").arg(edgeName);
        }
        if (currentIntegration.host === "bar")
            return qsTr("Integrates into the Bar center capsule on the %1 edge").arg(edgeName);
        if (currentIntegration.host === "center")
            return qsTr("Opens as a floating centered dialog on the active monitor");
        return qsTr("Emerges directly from the %1 screen edge").arg(edgeName);
    }

    Layout.fillWidth: true
    spacing: 22

    // Section 1: Position & Cover (matches BarTab & DockTab layout)
    SettingSectionHeader {
        id: posSectionHeader
        icon: "rocket_launch"
        title: qsTr("Layout & Positioning")
        description: qsTr("Screen anchor, adaptive Bar/Dock integration, and resting cover view")
        collapsible: true
        hint: qsTr("Position and Cover are independent: the cover works on any screen edge or in the center")
        targetContent: posSectionContent
    }

    ColumnLayout {
        id: posSectionContent
        Layout.fillWidth: true
        spacing: 12

        SettingCard {
            SettingPills {
                icon: "desktop_windows"
                title: qsTr("Launcher Position")
                description: tabRoot.integrationDescription
                hint: qsTr("Choose where the launcher opens. On any screen edge, it automatically integrates with the Dock or Bar present on that monitor.")
                currentValue: tabRoot.effPos
                model: [
                    { "id": "bottom", "label": qsTr("Bottom"), "icon": "arrow_downward" },
                    { "id": "top",    "label": qsTr("Top"),    "icon": "arrow_upward" },
                    { "id": "left",   "label": qsTr("Left"),   "icon": "arrow_back" },
                    { "id": "right",  "label": qsTr("Right"),  "icon": "arrow_forward" },
                    { "id": "center", "label": qsTr("Center"), "icon": "crop_landscape" }
                ]
                onSelected: (val) => {
                    MenuService.closeAll();
                    if (Config.cfg) {
                        Config.cfg.launcherPosition = val;
                        Config.save();
                    }
                }
            }

            SettingDivider {}

            SettingToggle {
                icon: "auto_awesome"
                title: qsTr("Launcher Cover")
                description: qsTr("Show the resting cover with clock, quick actions, and recent apps before searching")
                hint: qsTr("When enabled, opens on the cover view until you start typing. Disable to open directly on the app list.")
                checked: Boolean(tabRoot.currentVariant && tabRoot.currentVariant.coverComponent !== "")
                onToggled: (newState) => {
                    MenuService.closeAll();
                    if (Config.cfg) {
                        Config.cfg.launcherMode = newState ? "zen" : "default";
                        Config.save();
                    }
                }
            }
        }
    }

    // Section 2: Search & Direct Actions
    SettingSectionHeader {
        id: searchSectionHeader
        icon: "tune"
        title: qsTr("Search & Direct Actions")
        description: qsTr("Configure prefix-free commands, inline calculator, and web search fallback")
        collapsible: true
        hint: qsTr("Enable direct matching without typing '>', '=', or '?' prefixes")
        targetContent: searchSectionContent
    }

    ColumnLayout {
        id: searchSectionContent
        Layout.fillWidth: true
        spacing: 12

        SettingCard {
            SettingToggle {
                icon: "terminal"
                title: qsTr("Show Commands Without Prefix")
                hint: qsTr("Matches system commands automatically as you type without requiring the '>' character")
                checked: !!(Config.cfg && Config.cfg.launcherCommandsNoPrefix)
                onToggled: (newState) => {
                    if (Config.cfg) {
                        Config.cfg.launcherCommandsNoPrefix = newState;
                        Config.save();
                    }
                }
            }

            SettingDivider {}

            SettingToggle {
                icon: "calculate"
                title: qsTr("Calculator Without Prefix")
                hint: qsTr("Evaluates mathematical formulas directly as you type without requiring the '=' prefix")
                checked: !!(Config.cfg && Config.cfg.launcherCalculatorNoPrefix)
                onToggled: (newState) => {
                    if (Config.cfg) {
                        Config.cfg.launcherCalculatorNoPrefix = newState;
                        Config.save();
                    }
                }
            }

            SettingDivider {}

            SettingToggle {
                icon: "language"
                title: qsTr("Web Search Without Prefix")
                hint: qsTr("Launches default web browser with query if no applications or commands match, without requiring '?'")
                checked: !!(Config.cfg && Config.cfg.launcherWebSearchNoPrefix)
                onToggled: (newState) => {
                    if (Config.cfg) {
                        Config.cfg.launcherWebSearchNoPrefix = newState;
                        Config.save();
                    }
                }
            }
        }
    }
}
