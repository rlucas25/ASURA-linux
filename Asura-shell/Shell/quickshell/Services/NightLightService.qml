pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Asura

Item {
    id: root

    property bool active: false
    property int temperature: (Config.cfg && Config.cfg.nightLightTemp) ? Config.cfg.nightLightTemp : 3500
    readonly property bool scheduleEnabled: (Config.cfg && Config.cfg.nightLightScheduleEnabled !== undefined) ? Config.cfg.nightLightScheduleEnabled : false
    readonly property int startHour: (Config.cfg && Config.cfg.nightLightStartHour !== undefined) ? Config.cfg.nightLightStartHour : 19
    readonly property int startMinute: (Config.cfg && Config.cfg.nightLightStartMinute !== undefined) ? Config.cfg.nightLightStartMinute : 0
    readonly property int endHour: (Config.cfg && Config.cfg.nightLightEndHour !== undefined) ? Config.cfg.nightLightEndHour : 6
    readonly property int endMinute: (Config.cfg && Config.cfg.nightLightEndMinute !== undefined) ? Config.cfg.nightLightEndMinute : 0
    readonly property bool use24h: (Config.cfg && Config.cfg.clock24h !== undefined) ? Config.cfg.clock24h : false

    property int _lastScheduleWindowState: -1 // -1 = unknown, 0 = outside, 1 = inside

    function pad2(n) {
        return n < 10 ? ("0" + n) : String(n);
    }

    function formatTime(hour, minute) {
        var h = ((Math.round(hour) % 24) + 24) % 24;
        var m = ((Math.round(minute) % 60) + 60) % 60;
        if (root.use24h) {
            return pad2(h) + ":" + pad2(m);
        }
        var period = h >= 12 ? "PM" : "AM";
        var h12 = h % 12;
        if (h12 === 0)
            h12 = 12;
        return h12 + ":" + pad2(m) + " " + period;
    }

    function isWithinSchedule(nowDate) {
        var now = nowDate || new Date();
        var nowMins = now.getHours() * 60 + now.getMinutes();
        var startMins = root.startHour * 60 + root.startMinute;
        var endMins = root.endHour * 60 + root.endMinute;
        if (startMins === endMins)
            return false;
        if (startMins < endMins)
            return nowMins >= startMins && nowMins < endMins;
        return nowMins >= startMins || nowMins < endMins;
    }

    function evaluateSchedule(forceApply) {
        if (!root.scheduleEnabled)
            return;
        var inside = root.isWithinSchedule(new Date());
        var stateInt = inside ? 1 : 0;
        if (forceApply || root._lastScheduleWindowState === -1 || stateInt !== root._lastScheduleWindowState) {
            root._lastScheduleWindowState = stateInt;
            if (root.active !== inside) {
                root.setEnabled(inside);
            }
        }
    }

    function setEnabled(enabled) {
        var next = !!enabled;
        root.active = next;
        if (Config.cfg && Config.cfg.nightLightEnabled !== next) {
            Config.cfg.nightLightEnabled = next;
            Config.save();
        }
        if (next) {
            var lowTemp = Math.max(2000, Math.min(5500, root.temperature));
            var highTemp = Math.max(lowTemp + 500, 4500);
            runProc.command = ["bash", "-c", "pkill -x wlsunset 2>/dev/null || true; nohup wlsunset -T " + highTemp + " -t " + lowTemp + " >/dev/null 2>&1 &"];
        } else {
            runProc.command = ["pkill", "-x", "wlsunset"];
        }
        runProc.running = false;
        runProc.running = true;
    }

    function toggle() {
        setEnabled(!root.active);
    }

    function setTemperature(tempK) {
        var clamped = Math.max(2000, Math.min(5500, Math.round(tempK)));
        root.temperature = clamped;
        if (Config.cfg) {
            Config.cfg.nightLightTemp = clamped;
            Config.save();
        }
        if (root.active) {
            setEnabled(true);
        }
    }

    function setScheduleEnabled(enabled) {
        var next = !!enabled;
        if (Config.cfg) {
            Config.cfg.nightLightScheduleEnabled = next;
            Config.save();
        }
        root._lastScheduleWindowState = -1;
        if (next) {
            root.evaluateSchedule(true);
        }
    }

    function stepStartMinutes(deltaMinutes) {
        var total = ((root.startHour * 60 + root.startMinute + deltaMinutes) % 1440 + 1440) % 1440;
        if (Config.cfg) {
            Config.cfg.nightLightStartHour = Math.floor(total / 60);
            Config.cfg.nightLightStartMinute = total % 60;
            Config.save();
        }
        root.evaluateSchedule(true);
    }

    function stepEndMinutes(deltaMinutes) {
        var total = ((root.endHour * 60 + root.endMinute + deltaMinutes) % 1440 + 1440) % 1440;
        if (Config.cfg) {
            Config.cfg.nightLightEndHour = Math.floor(total / 60);
            Config.cfg.nightLightEndMinute = total % 60;
            Config.save();
        }
        root.evaluateSchedule(true);
    }

    function resetScheduleDefaults() {
        if (Config.cfg) {
            Config.cfg.nightLightStartHour = 19;
            Config.cfg.nightLightStartMinute = 0;
            Config.cfg.nightLightEndHour = 6;
            Config.cfg.nightLightEndMinute = 0;
            Config.save();
        }
        root.evaluateSchedule(true);
    }

    Timer {
        id: scheduleTimer
        interval: 30000
        running: root.scheduleEnabled
        repeat: true
        onTriggered: root.evaluateSchedule(false)
    }

    Process {
        id: probeProc
        command: ["pgrep", "-x", "wlsunset"]
        running: true
        onExited: (exitCode) => {
            var isRunning = (exitCode === 0);
            root.active = isRunning;
            if (root.scheduleEnabled) {
                root.evaluateSchedule(true);
            } else if (!isRunning && Config.cfg && Config.cfg.nightLightEnabled) {
                root.setEnabled(true);
            }
        }
    }

    Process {
        id: runProc
        command: []
        running: false
    }
}
