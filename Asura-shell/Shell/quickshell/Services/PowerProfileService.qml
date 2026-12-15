pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.Asura

Item {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: !!(battery && battery.isPresent)
    readonly property int batteryPercent: hasBattery ? Math.max(0, Math.min(100, Math.round(100 * battery.percentage))) : 100
    readonly property bool isCharging: !!(hasBattery && battery.state === UPowerDeviceState.Charging)
    readonly property bool isFullyCharged: !!(hasBattery && battery.state === UPowerDeviceState.FullyCharged)
    readonly property bool isDischarging: !!(hasBattery && battery.state === UPowerDeviceState.Discharging)
    readonly property bool isPlugged: !hasBattery || isCharging || isFullyCharged || (battery && battery.state === UPowerDeviceState.Unknown)
    readonly property real timeToEmpty: (hasBattery && battery.timeToEmpty > 0) ? battery.timeToEmpty : 0
    readonly property real timeToFull: (hasBattery && battery.timeToFull > 0) ? battery.timeToFull : 0

    readonly property string formattedTimeEstimate: {
        if (!hasBattery)
            return qsTr("Desktop / AC power");
        if (isFullyCharged)
            return qsTr("Fully charged");
        var secs = isCharging ? timeToFull : (isDischarging ? timeToEmpty : 0);
        if (secs <= 0)
            return isCharging ? qsTr("Charging (calculating...)") : (isDischarging ? qsTr("On battery (calculating...)") : qsTr("Plugged in"));
        var totalMins = Math.max(1, Math.round(secs / 60));
        var h = Math.floor(totalMins / 60);
        var m = totalMins % 60;
        var dur = (h > 0) ? (h + "h " + (m > 0 ? (m + "m") : "")).trim() : (m + "m");
        return isCharging ? qsTr("%1 until full").arg(dur) : qsTr("%1 remaining").arg(dur);
    }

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

    readonly property bool autoPowerSaverEnabled: !!(Config.cfg && Config.cfg.autoPowerSaverEnabled)
    readonly property int autoPowerSaverThreshold: (Config.cfg && Config.cfg.autoPowerSaverThreshold !== undefined) ? Config.cfg.autoPowerSaverThreshold : 20

    property bool _autoSaverTriggered: false
    property string _preAutoSaverProfile: ""

    function evaluateAutoPowerSaver() {
        if (!root.hasBattery)
            return;

        if (!root.autoPowerSaverEnabled) {
            root._autoSaverTriggered = false;
            root._preAutoSaverProfile = "";
            return;
        }

        if (root.isDischarging && root.batteryPercent <= root.autoPowerSaverThreshold) {
            if (!root._autoSaverTriggered) {
                root._autoSaverTriggered = true;
                if (root.currentProfile !== "power-saver") {
                    root._preAutoSaverProfile = root.currentProfile;
                    root.setProfile("power-saver");
                }
            }
        } else if (root.isCharging || root.isFullyCharged || root.batteryPercent > root.autoPowerSaverThreshold + 2) {
            if (root._autoSaverTriggered) {
                var restoreTo = root._preAutoSaverProfile;
                root._autoSaverTriggered = false;
                root._preAutoSaverProfile = "";
                if (restoreTo && restoreTo !== "" && root.currentProfile === "power-saver") {
                    root.setProfile(restoreTo);
                }
            }
        }
    }

    onBatteryPercentChanged: evaluateAutoPowerSaver()
    onIsDischargingChanged: evaluateAutoPowerSaver()
    onIsChargingChanged: evaluateAutoPowerSaver()
    onAutoPowerSaverEnabledChanged: evaluateAutoPowerSaver()
    onAutoPowerSaverThresholdChanged: evaluateAutoPowerSaver()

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

    Component.onCompleted: {
        evaluateAutoPowerSaver();
    }
}
