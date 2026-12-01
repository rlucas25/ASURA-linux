pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

Item {
    id: root

    readonly property string currentProfile: {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver:
            return "power-saver";
        case PowerProfile.Performance:
            return "performance";
        case PowerProfile.Balanced:
        default:
            return "balanced";
        }
    }
    readonly property bool hasPerformanceProfile: PowerProfiles.hasPerformanceProfile
    readonly property int degradationReason: PowerProfiles.degradationReason

    function setProfile(modeName) {
        switch (modeName) {
        case "power-saver":
            PowerProfiles.profile = PowerProfile.PowerSaver;
            break;
        case "performance":
            if (PowerProfiles.hasPerformanceProfile)
                PowerProfiles.profile = PowerProfile.Performance;
            break;
        case "balanced":
        default:
            PowerProfiles.profile = PowerProfile.Balanced;
            break;
        }
    }

    function cycleProfile() {
        var modes = hasPerformanceProfile ? ["performance", "balanced", "power-saver"] : ["balanced", "power-saver"];
        var idx = modes.indexOf(currentProfile);
        setProfile(modes[(idx + 1) % modes.length]);
    }
}
