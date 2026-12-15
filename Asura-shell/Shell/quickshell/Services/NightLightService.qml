pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Asura

Item {
    id: root

    property bool active: false
    property int temperature: (Config.cfg && Config.cfg.nightLightTemp) ? Config.cfg.nightLightTemp : 3500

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

    Process {
        id: probeProc
        command: ["pgrep", "-x", "wlsunset"]
        running: true
        onExited: (exitCode) => {
            var isRunning = (exitCode === 0);
            root.active = isRunning;
            if (!isRunning && Config.cfg && Config.cfg.nightLightEnabled) {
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

