pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property int brightness: 100
    property int maxBrightness: 100
    property real brightnessPercent: brightness / 100.0
    property bool initialized: false
    property bool available: false

    signal brightnessUpdated(int percent)

    readonly property string watcherScriptPath: {
        var p = (typeof Quickshell.shellPath === "function")
            ? Quickshell.shellPath("Services/brightness_watcher.py").toString()
            : (Quickshell.env("HOME") + "/.local/share/asura/Shell/quickshell/Services/brightness_watcher.py");
        return p.replace(/^file:\/\//, "").replace(/^file:/, "");
    }

    function setBrightness(percent) {
        var p = Math.max(1, Math.min(100, percent));
        setProc.command = ["brightnessctl", "set", p + "%"];
        setProc.running = false;
        setProc.running = true;
        root.brightness = p;
        root.initialized = true;
        root.brightnessUpdated(p);
    }

    function refresh() {
        if (!watcherProc.running && !getProc.running && root.maxBrightness > 1) {
            getProc.running = true;
        }
    }

    Process {
        id: watcherProc
        command: ["python3", "-u", root.watcherScriptPath]
        running: true

        stdout: SplitParser {
            onRead: data => {
                var line = data ? data.trim() : "";
                if (!line)
                    return;
                try {
                    var msg = JSON.parse(line);
                    if (msg.available === false) {
                        root.available = false;
                        root.initialized = true;
                        return;
                    }
                    root.available = true;
                    if (msg.max !== undefined && msg.max > 0)
                        root.maxBrightness = msg.max;

                    var pct = parseInt(msg.brightness);
                    if (isNaN(pct))
                        return;

                    if (msg.initial === true) {
                        root.brightness = pct;
                        root.initialized = true;
                    } else if (pct !== root.brightness) {
                        root.brightness = pct;
                        root.initialized = true;
                        root.brightnessUpdated(pct);
                    }
                } catch (e) {}
            }
        }

        onExited: (exitCode) => {
            if (exitCode !== 0 && root.available)
                restartTimer.start();
        }
    }

    Timer {
        id: restartTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (!watcherProc.running)
                watcherProc.running = true;
        }
    }

    Process {
        id: getProc
        command: ["brightnessctl", "g"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                var v = parseInt(data.trim());
                if (!isNaN(v) && root.maxBrightness > 1) {
                    var percent = Math.round((v / root.maxBrightness) * 100);
                    if (percent !== root.brightness) {
                        root.brightness = percent;
                        root.initialized = true;
                        root.brightnessUpdated(percent);
                    }
                }
            }
        }
    }

    Process {
        id: setProc
        command: []
        running: false
    }
}
