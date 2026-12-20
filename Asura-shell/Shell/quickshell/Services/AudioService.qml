pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int masterVolume: 70
    property bool masterMuted: false
    property int micVolume: 80
    property bool micMuted: false
    property var appStreams: []
    property var savedAppVolumes: []
    property var outputDevices: []
    property var inputDevices: []
    property string defaultOutputName: ""
    property string defaultInputName: ""
    property string defaultOutputLabel: qsTr("Output")
    property string defaultInputLabel: qsTr("Input")
    property int menuPreferredHeight: 280

    property int pendingSyncAppId: -1
    property int pendingSyncVol: 100
    property string pendingSyncAppName: ""
    property string _pendingSyncAppKey: ""
    property double _lastAppEditMs: 0
    property double _audioGetStartedMs: 0
    property var _localVolOverrides: ({})

    function _appListsEqual(a, b) {
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length)
            return false;
        for (var i = 0; i < a.length; i++) {
            var x = a[i], y = b[i];
            if (!x || !y)
                return false;
            if (x.id !== y.id || x.key !== y.key || x.volume !== y.volume || x.muted !== y.muted || x.active !== y.active || x.name !== y.name)
                return false;
        }
        return true;
    }

    readonly property string scriptPath: (typeof Quickshell.shellPath === "function") 
        ? Quickshell.shellPath("Services/audio_manager.py") 
        : Quickshell.configPath("Services/audio_manager.py")

    Process {
        id: audioGetProc
        command: ["python3", root.scriptPath, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "") return;
                try {
                    var data = JSON.parse(text.trim());
                    if (data.master) {
                        root.masterVolume = data.master.volume;
                        root.masterMuted = data.master.muted;
                    }
                    if (data.mic) {
                        root.micVolume = data.mic.volume;
                        root.micMuted = data.mic.muted;
                    }
                    var nowMs = Date.now();
                    var isStaleAppSnapshot = (root._audioGetStartedMs > 0 && root._audioGetStartedMs < root._lastAppEditMs);

                    if (Array.isArray(data.apps)) {
                        for (var i = 0; i < data.apps.length; i++) {
                            if (!data.apps[i].icon || data.apps[i].icon === "") {
                                data.apps[i].icon = IconService.getAppIcon(data.apps[i].name);
                            }
                            var appK = String(data.apps[i].name || "").toLowerCase().trim();
                            var ov = root._localVolOverrides[appK];
                            if (ov && (nowMs - ov.ts) < 1500) {
                                data.apps[i].volume = ov.vol;
                            }
                        }
                        if (!isStaleAppSnapshot && !root._appListsEqual(root.appStreams, data.apps))
                            root.appStreams = data.apps;
                    }
                    if (Array.isArray(data.savedApps)) {
                        for (var sa = 0; sa < data.savedApps.length; sa++) {
                            if (!data.savedApps[sa].icon || data.savedApps[sa].icon === "") {
                                data.savedApps[sa].icon = IconService.getAppIcon(data.savedApps[sa].name);
                            }
                            var sK = String(data.savedApps[sa].key || "").toLowerCase().trim();
                            var sov = root._localVolOverrides[sK];
                            if (sov && (nowMs - sov.ts) < 1500) {
                                data.savedApps[sa].volume = sov.vol;
                            }
                        }
                        if (!isStaleAppSnapshot && !root._appListsEqual(root.savedAppVolumes, data.savedApps))
                            root.savedAppVolumes = data.savedApps;
                    }
                    if (Array.isArray(data.sinks)) {
                        root.outputDevices = data.sinks;
                        root.defaultOutputName = data.defaultSink || "";
                        var outLbl = qsTr("Output");
                        for (var si = 0; si < data.sinks.length; si++) {
                            if (data.sinks[si].isDefault) {
                                outLbl = data.sinks[si].shortName || data.sinks[si].description || outLbl;
                                break;
                            }
                        }
                        root.defaultOutputLabel = outLbl;
                    }
                    if (Array.isArray(data.sources)) {
                        root.inputDevices = data.sources;
                        root.defaultInputName = data.defaultSource || "";
                        var inLbl = qsTr("Input");
                        for (var mi = 0; mi < data.sources.length; mi++) {
                            if (data.sources[mi].isDefault) {
                                inLbl = data.sources[mi].shortName || data.sources[mi].description || inLbl;
                                break;
                            }
                        }
                        root.defaultInputLabel = inLbl;
                    }
                } catch (e) {
                    console.warn("AudioService parse error:", e);
                }
            }
        }
    }

    Process { id: directActionProc; command: [] }
    Process { id: spotifyVolProc; command: [] }
    Process { id: masterActionProc; command: [] }
    Process { id: micActionProc; command: [] }
    Process { id: audioActionProc; command: [] }

    Timer {
        id: syncTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (root.pendingSyncAppId !== -1) {
                audioActionProc.command = [
                    "python3",
                    root.scriptPath,
                    "set-app",
                    root.pendingSyncAppId.toString(),
                    root.pendingSyncVol.toString(),
                    root.pendingSyncAppName
                ];
                audioActionProc.running = false;
                audioActionProc.running = true;
            }
        }
    }

    function refresh() {
        if (syncTimer.running || directActionProc.running || audioActionProc.running || (Date.now() - root._lastAppEditMs) < 500) {
            debounceTimer.restart();
            return;
        }
        if (!audioGetProc.running) {
            root._audioGetStartedMs = Date.now();
            audioGetProc.running = true;
        }
    }

    function setMasterVolume(val) {
        var clamped = Math.max(0, Math.min(100, val));
        root.masterVolume = clamped;
        masterActionProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (clamped / 100).toFixed(2)];
        masterActionProc.running = false;
        masterActionProc.running = true;
    }

    function toggleMasterMute() {
        root.masterMuted = !root.masterMuted;
        masterActionProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"];
        masterActionProc.running = false;
        masterActionProc.running = true;
    }

    function setMicVolume(val) {
        var clamped = Math.max(0, Math.min(100, val));
        root.micVolume = clamped;
        micActionProc.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", (clamped / 100).toFixed(2)];
        micActionProc.running = false;
        micActionProc.running = true;
    }

    function setDefaultOutput(sinkName) {
        if (!sinkName)
            return;
        root.defaultOutputName = sinkName;
        for (var i = 0; i < root.outputDevices.length; i++) {
            if (root.outputDevices[i].name === sinkName) {
                root.defaultOutputLabel = root.outputDevices[i].shortName || root.outputDevices[i].description || qsTr("Output");
                break;
            }
        }
        masterActionProc.command = ["pactl", "set-default-sink", sinkName];
        masterActionProc.running = false;
        masterActionProc.running = true;
        debounceTimer.restart();
    }

    function setDefaultInput(sourceName) {
        if (!sourceName)
            return;
        root.defaultInputName = sourceName;
        for (var i = 0; i < root.inputDevices.length; i++) {
            if (root.inputDevices[i].name === sourceName) {
                root.defaultInputLabel = root.inputDevices[i].shortName || root.inputDevices[i].description || qsTr("Input");
                break;
            }
        }
        micActionProc.command = ["pactl", "set-default-source", sourceName];
        micActionProc.running = false;
        micActionProc.running = true;
        debounceTimer.restart();
    }

    function toggleMicMute() {
        root.micMuted = !root.micMuted;
        micActionProc.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"];
        micActionProc.running = false;
        micActionProc.running = true;
    }

    function setAppVolume(appId, val, appName) {
        var clamped = Math.max(0, Math.min(100, val));
        root._lastAppEditMs = Date.now();

        var name = appName || "";
        for (var i = 0; i < root.appStreams.length; i++) {
            if (root.appStreams[i].id === appId) {
                root.appStreams[i].volume = clamped;
                if (!name)
                    name = root.appStreams[i].name || "";
                break;
            }
        }

        var key = String(name || "").toLowerCase().trim();
        if (key !== "") {
            var nextOv = Object.assign({}, root._localVolOverrides);
            nextOv[key] = { "vol": clamped, "ts": root._lastAppEditMs };
            root._localVolOverrides = nextOv;

            for (var s = 0; s < root.savedAppVolumes.length; s++) {
                if (root.savedAppVolumes[s].key === key || root.savedAppVolumes[s].id === appId) {
                    root.savedAppVolumes[s].volume = clamped;
                }
            }
        }

        directActionProc.command = ["pactl", "set-sink-input-volume", appId.toString(), clamped.toString() + "%"];
        directActionProc.running = false;
        directActionProc.running = true;

        if (name && name.toLowerCase().indexOf("spotify") !== -1) {
            spotifyVolProc.command = ["playerctl", "-p", "spotify", "volume", (clamped / 100.0).toFixed(2)];
            spotifyVolProc.running = false;
            spotifyVolProc.running = true;
        }

        root.pendingSyncAppId = appId;
        root.pendingSyncVol = clamped;
        root.pendingSyncAppName = name;
        root._pendingSyncAppKey = key;
        syncTimer.restart();
    }

    function setSavedAppVolume(appKey, val, displayName, activeId) {
        var clamped = Math.max(0, Math.min(100, val));
        if (activeId !== undefined && activeId >= 0) {
            setAppVolume(activeId, clamped, displayName || appKey);
            return;
        }
        var updated = [];
        for (var i = 0; i < root.savedAppVolumes.length; i++) {
            var it = Object.assign({}, root.savedAppVolumes[i]);
            if (it.key === appKey)
                it.volume = clamped;
            updated.push(it);
        }
        root.savedAppVolumes = updated;
        audioActionProc.command = ["python3", root.scriptPath, "set-saved-app", String(appKey), String(clamped), String(displayName || "")];
        audioActionProc.running = false;
        audioActionProc.running = true;
    }

    function toggleSavedAppMute(appKey, nextMuted, displayName, activeId) {
        if (activeId !== undefined && activeId >= 0) {
            toggleAppMute(activeId, displayName || appKey);
            return;
        }
        var updated = [];
        for (var i = 0; i < root.savedAppVolumes.length; i++) {
            var it = Object.assign({}, root.savedAppVolumes[i]);
            if (it.key === appKey)
                it.muted = Boolean(nextMuted);
            updated.push(it);
        }
        root.savedAppVolumes = updated;
        audioActionProc.command = ["python3", root.scriptPath, "mute-saved-app", String(appKey), nextMuted ? "1" : "0", String(displayName || "")];
        audioActionProc.running = false;
        audioActionProc.running = true;
    }

    function forgetSavedApp(appKey) {
        if (!appKey)
            return;
        root.savedAppVolumes = (root.savedAppVolumes || []).filter(function(item) {
            return item.key !== appKey;
        });
        audioActionProc.command = ["python3", root.scriptPath, "forget-saved-app", String(appKey)];
        audioActionProc.running = false;
        audioActionProc.running = true;
    }

    function toggleAppMute(appId, appName) {
        for (var i = 0; i < root.appStreams.length; i++) {
            if (root.appStreams[i].id === appId) {
                root.appStreams[i].muted = !root.appStreams[i].muted;
                break;
            }
        }

        directActionProc.command = ["pactl", "set-sink-input-mute", appId.toString(), "toggle"];
        directActionProc.running = false;
        directActionProc.running = true;

        var name = appName || "";
        if (!name) {
            for (var j = 0; j < root.appStreams.length; j++) {
                if (root.appStreams[j].id === appId) {
                    name = root.appStreams[j].name || "";
                    break;
                }
            }
        }

        audioActionProc.command = ["python3", root.scriptPath, "mute-app", appId.toString(), name];
        audioActionProc.running = false;
        audioActionProc.running = true;
    }

    Process {
        id: pactlSubProc
        command: ["pactl", "subscribe"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data && (data.includes("sink") || data.includes("source") || data.includes("server"))) {
                    debounceTimer.restart();
                }
            }
        }
    }

    Timer {
        id: debounceTimer
        interval: 100
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()

    Component.onDestruction: {
        pactlSubProc.running = false;
        pactlSubProc.kill();
    }
}
