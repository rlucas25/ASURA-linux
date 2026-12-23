pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Asura

Item {
    id: root

    property string currentVersion: "v0.1.6"
    property string latestVersion: "v0.1.6"
    property string updateBranch: "main"
    property bool updateAvailable: false
    property bool checking: false
    property bool updating: false
    property bool rollingBack: false
    property bool hasBackup: false
    property string backupVersion: ""
    property string releaseNotes: ""
    property string statusMessage: qsTr("System is up to date")
    property double lastCheckTimestamp: 0
    property string lastCheckStr: ""
    property bool lastCheckWasAuto: false

    // Fullscreen Liquid Update Overlay state (NEVER triggered by silent auto-updates)
    property bool overlayVisible: false
    // "idle" | "entering" | "running" | "completing" | "exiting" | "error"
    property string overlayPhase: "idle"
    // "update" | "rollback" | "preview"
    property string operationKind: "update"
    property real progress: 0.0
    property string stageId: "preparing"
    property string stageMessage: ""
    property string errorMessage: ""
    property string targetMonitor: ""
    property bool interactiveUpdateActive: false

    readonly property string revealMarkerPath: (Quickshell.env("HOME") || "") + "/.cache/asura/update_reveal.json"

    Process {
        id: readVersionProc
        command: ["cat", Quickshell.env("HOME") + "/.local/share/asura/VERSION"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                var v = data.trim();
                if (v.length > 0) {
                    root.currentVersion = "v" + v.replace(/^v/, "");
                    if (!root.updateAvailable) {
                        root.latestVersion = root.currentVersion;
                    }
                }
            }
        }
    }

    Process {
        id: readBranchProc
        command: ["cat", Quickshell.env("HOME") + "/.local/share/asura/.asura_branch"]
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                var b = data.trim().split(/\r?\n/)[0].trim();
                root.updateBranch = b.length > 0 ? b : "main";
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                root.updateBranch = "main";
            }
        }
    }

    // Post-reload bridge handshake: if a fresh UpdateBridge state file (< 15s) exists,
    // wait briefly for the new shell's bar/dock/widgets to settle, then signal `phase: "drain"`.
    Timer {
        id: drainBridgeDelayTimer
        interval: 280
        repeat: false
        onTriggered: {
            signalBridgeDrainProc.running = true;
        }
    }

    Process {
        id: checkBridgeMarkerProc
        command: [
            "python3", "-c",
            "import json, os, time; p = os.path.expanduser('~/.cache/asura/update_bridge_state.json')\n"
            + "if os.path.isfile(p):\n"
            + "  try:\n"
            + "    d = json.loads(open(p).read())\n"
            + "    if d.get('phase') == 'hold' and (time.time() - float(d.get('ts', 0))) < 15.0:\n"
            + "      print('BRIDGE_ACTIVE')\n"
            + "    elif (time.time() - float(d.get('ts', 0))) >= 15.0:\n"
            + "      os.remove(p)\n"
            + "  except Exception:\n"
            + "    pass\n"
        ]
        running: false
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                if (String(line || "").trim() === "BRIDGE_ACTIVE") {
                    drainBridgeDelayTimer.restart();
                }
            }
        }
    }

    Process {
        id: signalBridgeDrainProc
        command: [
            "python3", "-c",
            "import json, os\n"
            + "p = os.path.expanduser('~/.cache/asura/update_bridge_state.json')\n"
            + "if os.path.isfile(p):\n"
            + "  try:\n"
            + "    d = json.loads(open(p).read())\n"
            + "    d['phase'] = 'drain'\n"
            + "    tmp = p + '.tmp'\n"
            + "    open(tmp, 'w').write(json.dumps(d))\n"
            + "    os.replace(tmp, p)\n"
            + "  except Exception:\n"
            + "    pass\n"
        ]
        running: false
    }

    Process {
        id: spawnBridgeProc
        running: false
    }

    Component.onCompleted: {
        readVersionProc.running = true;
        readBranchProc.running = true;
        checkBridgeMarkerProc.running = true;
    }

    signal checkFinished(bool success, bool available)
    signal updateFinished(bool success, string message)

    readonly property string asuraBin: {
        var home = Quickshell.env("HOME") || "";
        return home + "/.local/bin/asura";
    }

    // Delayed initial check on shell startup (8s after launch to avoid startup lag)
    Timer {
        id: startupTimer
        interval: 8000
        repeat: false
        running: true
        onTriggered: {
            root.checkForUpdates(false, true);
        }
    }

    // Periodic check every 12 hours (lightweight; hits 24h cache or queries tiny raw version)
    Timer {
        id: periodicTimer
        interval: 12 * 60 * 60 * 1000
        repeat: true
        running: true
        onTriggered: {
            root.checkForUpdates(false, true);
        }
    }

    // Short delay so the liquid curtain starts flooding before spawning the update process
    Timer {
        id: launchProcDelayTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (root.operationKind === "rollback") {
                rollbackProc.command = [root.asuraBin, "rollback", "--no-reload", "--progress-json"];
                rollbackProc.running = true;
            } else if (root.operationKind === "update") {
                updateProc.command = [root.asuraBin, "update", "--no-reload", "--progress-json"];
                updateProc.running = true;
            }
            if (root.overlayPhase === "entering") {
                root.overlayPhase = "running";
            }
        }
    }

    // Smooth shell reload after successful update
    Timer {
        id: reloadShellTimer
        interval: 850
        repeat: false
        onTriggered: {
            Quickshell.reload(true);
        }
    }

    // Interactive preview sequence timer (for live testing without modifying files)
    property int _previewStep: 0
    readonly property var _previewSteps: [
        { "stage": "preparing",   "prog": 0.06, "msg": qsTr("Preparing update (dev)...") },
        { "stage": "downloading", "prog": 0.22, "msg": qsTr("Downloading Asura Shell package (35%)...") },
        { "stage": "downloading", "prog": 0.44, "msg": qsTr("Downloading Asura Shell package (96%)...") },
        { "stage": "extracting",  "prog": 0.58, "msg": qsTr("Extracting update archive...") },
        { "stage": "backup",      "prog": 0.68, "msg": qsTr("Creating rollback snapshot...") },
        { "stage": "syncing",     "prog": 0.80, "msg": qsTr("Syncing Asura Shell files...") },
        { "stage": "migrating",   "prog": 0.94, "msg": qsTr("Running migrations & building liquid engine...") },
        { "stage": "complete",    "prog": 1.00, "msg": qsTr("Update installed successfully!") }
    ]

    Timer {
        id: previewStepTimer
        interval: 620
        repeat: true
        onTriggered: {
            if (root._previewStep < root._previewSteps.length) {
                var st = root._previewSteps[root._previewStep];
                root.overlayPhase = (st.stage === "complete") ? "completing" : "running";
                root.stageId = st.stage;
                root.progress = st.prog;
                root.stageMessage = st.msg;
                root._previewStep++;
            } else {
                previewStepTimer.stop();
                root.overlayPhase = "exiting";
            }
        }
    }

    function _writeRevealMarker(versionLabel) {
        var ver = String(versionLabel || root.latestVersion || root.currentVersion);
        var bridgePath = "";
        try {
            if (typeof Quickshell.shellPath === "function") {
                bridgePath = Quickshell.shellPath("UpdateBridge/shell.qml").toString();
            }
        } catch (e) {}
        if (!bridgePath) {
            bridgePath = (Quickshell.env("HOME") || "") + "/.config/quickshell/UpdateBridge/shell.qml";
        }
        bridgePath = bridgePath.replace(/^file:\/\//, "").replace(/^file:/, "");

        var payload = JSON.stringify({
            "phase": "hold",
            "ts": Date.now() / 1000.0,
            "version": ver,
            "kind": root.operationKind === "rollback" ? "rollback" : "update",
            "targetMonitor": root.targetMonitor || "",
            "bgColor": String(Colors.m3SurfaceContainerLowest),
            "primary": String(Colors.cfg ? Colors.cfg.primary : "#89b4fa"),
            "secondary": String(Colors.cfg ? Colors.cfg.secondary : "#cba6f7"),
            "tertiary": String(Colors.cfg ? Colors.cfg.tertiary : "#94e2d5"),
            "success": String(Colors.cfg ? Colors.cfg.success : "#a6e3a1"),
            "textBright": String(Colors.cfg ? Colors.cfg.textBright : "#eef2ff"),
            "textSecondary": String(Colors.cfg ? Colors.cfg.textSecondary : "#a6adc8"),
            "reduceMotion": Boolean(Config.cfg && Config.cfg.reduceMotion)
        });

        var pyLaunch = [
            "import json, os, shutil, subprocess, sys",
            "p = os.path.expanduser('~/.cache/asura/update_bridge_state.json')",
            "os.makedirs(os.path.dirname(p), exist_ok=True)",
            "data = json.loads(sys.argv[1])",
            "tmp = p + '.tmp'",
            "open(tmp, 'w').write(json.dumps(data))",
            "os.replace(tmp, p)",
            "qs_bin = shutil.which('qs') or shutil.which('quickshell')",
            "bridge = sys.argv[2]",
            "if qs_bin and os.path.isfile(bridge):",
            "    subprocess.Popen([qs_bin, '-p', bridge], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)"
        ].join("\n");

        spawnBridgeProc.command = ["python3", "-c", pyLaunch, payload, bridgePath];
        spawnBridgeProc.running = false;
        spawnBridgeProc.running = true;
    }

    function _parseProgressLine(line) {
        var s = String(line || "").trim();
        if (!s || s.charAt(0) !== "{") return;
        try {
            var obj = JSON.parse(s);
            if (!obj || obj.event !== "progress") return;
            if (obj.stage) root.stageId = String(obj.stage);
            if (obj.progress !== undefined && !isNaN(Number(obj.progress))) {
                var p = Math.max(0.0, Math.min(1.0, Number(obj.progress)));
                if (p >= root.progress || obj.stage === "error")
                    root.progress = p;
            }
            if (obj.message) {
                root.stageMessage = String(obj.message);
                root.statusMessage = root.stageMessage;
                if (obj.stage === "error")
                    root.errorMessage = root.stageMessage;
            }
        } catch (e) {
            // Non-JSON stdout lines are safely ignored
        }
    }

    function _beginInteractiveOverlay(kind, initialMessage) {
        try {
            root.targetMonitor = MenuService.getFocusedMonitorName();
        } catch (e) {
            root.targetMonitor = "";
        }
        try {
            if (SettingsService && SettingsService.settingsOpen)
                SettingsService.closeSettings();
        } catch (e) {}

        root.interactiveUpdateActive = true;
        root.operationKind = kind;
        root.progress = 0.03;
        root.stageId = "preparing";
        root.stageMessage = initialMessage;
        root.errorMessage = "";
        root.overlayVisible = true;
        root.overlayPhase = "entering";
    }

    function notifyCurtainExited() {
        if (root.overlayPhase === "exiting") {
            root.overlayVisible = false;
            root.overlayPhase = "idle";
            root.interactiveUpdateActive = false;
            root.errorMessage = "";
        }
    }

    function dismissOverlay() {
        if (root.updating || root.rollingBack) return;
        previewStepTimer.stop();
        if (root.overlayVisible && root.overlayPhase !== "exiting") {
            root.overlayPhase = "exiting";
        }
    }

    function retryFromOverlay() {
        if (root.updating || root.rollingBack) return;
        if (root.operationKind === "rollback") {
            root.rollbackUpdate();
        } else {
            root.applyUpdate(false);
        }
    }

    function previewUpdateScreen() {
        if (root.updating || root.rollingBack) return;
        previewStepTimer.stop();
        root._previewStep = 0;
        root._beginInteractiveOverlay("preview", qsTr("Preparing update preview..."));
        previewStepTimer.restart();
    }

    Process {
        id: checkProc
        command: [root.asuraBin, "update", "--check", "--json"]
        running: false

        stdout: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                root.parseCheckOutput(data);
            }
        }

        stderr: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                if (data && data.trim().length > 0) {
                    console.log("[UpdateService] check warning/stderr:", data.trim());
                }
            }
        }

        onExited: (exitCode) => {
            root.checking = false;
        }
    }

    Process {
        id: updateProc
        command: [root.asuraBin, "update", "--no-reload"]
        running: false

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                if (root.interactiveUpdateActive) {
                    root._parseProgressLine(line);
                }
            }
        }

        stderr: SplitParser {
            splitMarker: "\n"
            onRead: (data) => {
                if (data && data.trim().length > 0) {
                    console.log("[UpdateService] update stderr:", data.trim());
                    if (root.interactiveUpdateActive && root.errorMessage === "") {
                        root.errorMessage = data.trim();
                    }
                }
            }
        }

        onExited: (exitCode) => {
            root.updating = false;
            if (exitCode === 0) {
                readVersionProc.running = true;
                readBranchProc.running = true;
                root.updateAvailable = false;
                root.currentVersion = root.latestVersion;
                root.statusMessage = qsTr("Updated successfully! Reloading shell...");

                try {
                    NotificationService.addNotification(
                        qsTr("Asura Shell"),
                        qsTr("Update Completed"),
                        qsTr("Successfully updated to %1. Reloading interface...").arg(root.latestVersion),
                        "system-software-update"
                    );
                } catch (e) {
                    console.log("[UpdateService] Could not send notification:", e);
                }

                if (root.interactiveUpdateActive) {
                    root.progress = 1.0;
                    root.stageId = "complete";
                    root.stageMessage = qsTr("Updated to %1! Reloading shell...").arg(root.latestVersion);
                    root.overlayPhase = "completing";
                    root._writeRevealMarker(root.latestVersion);
                }

                root.updateFinished(true, root.statusMessage);
                reloadShellTimer.interval = root.interactiveUpdateActive ? 850 : 1400;
                reloadShellTimer.restart();
            } else {
                root.statusMessage = qsTr("Update failed. Check terminal with 'asura update'.");
                try {
                    NotificationService.addNotification(
                        qsTr("Asura Shell"),
                        qsTr("Update Failed"),
                        qsTr("Could not complete update. Check terminal logs."),
                        "dialog-error"
                    );
                } catch (e) {
                    console.log("[UpdateService] Could not send notification:", e);
                }

                if (root.interactiveUpdateActive) {
                    root.stageId = "error";
                    root.stageMessage = root.errorMessage !== "" ? root.errorMessage : root.statusMessage;
                    root.overlayPhase = "error";
                }
                root.updateFinished(false, root.statusMessage);
            }
        }
    }

    Process {
        id: rollbackProc
        command: [root.asuraBin, "rollback", "--no-reload"]
        running: false

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                if (root.interactiveUpdateActive) {
                    root._parseProgressLine(line);
                }
            }
        }

        stderr: SplitParser {
            splitMarker: "\n"
            onRead: (data) => {
                if (data && data.trim().length > 0) {
                    console.log("[UpdateService] rollback stderr:", data.trim());
                    if (root.interactiveUpdateActive && root.errorMessage === "") {
                        root.errorMessage = data.trim();
                    }
                }
            }
        }

        onExited: (exitCode) => {
            root.rollingBack = false;
            if (exitCode === 0) {
                readVersionProc.running = true;
                readBranchProc.running = true;
                root.statusMessage = qsTr("Restored previous version. Reloading shell...");
                try {
                    NotificationService.addNotification(
                        qsTr("Asura Shell"),
                        qsTr("Rollback Completed"),
                        qsTr("Restored previous version (%1). Reloading interface...").arg(root.backupVersion || root.currentVersion),
                        "history"
                    );
                } catch (e) {}

                if (root.interactiveUpdateActive) {
                    root.progress = 1.0;
                    root.stageId = "complete";
                    root.stageMessage = qsTr("Restored %1! Reloading shell...").arg(root.backupVersion || root.currentVersion);
                    root.overlayPhase = "completing";
                    root._writeRevealMarker(root.backupVersion || root.currentVersion);
                }

                root.updateFinished(true, root.statusMessage);
                reloadShellTimer.interval = root.interactiveUpdateActive ? 850 : 1400;
                reloadShellTimer.restart();
            } else {
                root.statusMessage = qsTr("Rollback failed. Check terminal with 'asura rollback'.");
                try {
                    NotificationService.addNotification(
                        qsTr("Asura Shell"),
                        qsTr("Rollback Failed"),
                        qsTr("Could not restore backup. Check terminal logs."),
                        "dialog-error"
                    );
                } catch (e) {}

                if (root.interactiveUpdateActive) {
                    root.stageId = "error";
                    root.stageMessage = root.errorMessage !== "" ? root.errorMessage : root.statusMessage;
                    root.overlayPhase = "error";
                }
                root.updateFinished(false, root.statusMessage);
            }
        }
    }

    function checkForUpdates(force = false, isAuto = false) {
        if (root.checking || root.updating || root.rollingBack) return;

        root.checking = true;
        root.lastCheckWasAuto = isAuto;
        root.statusMessage = qsTr("Checking for updates...");

        var cmd = [root.asuraBin, "update", "--check", "--json"];
        if (force) {
            cmd.push("--force");
        }
        checkProc.command = cmd;
        checkProc.running = true;
    }

    function applyUpdate(isAuto = false) {
        if (root.updating || root.rollingBack) return;

        previewStepTimer.stop();
        root.updating = true;
        root.statusMessage = qsTr("Applying update...");

        if (isAuto) {
            // Silent background auto-update: NEVER interrupt the user with the fullscreen overlay
            root.interactiveUpdateActive = false;
            updateProc.command = [root.asuraBin, "update", "--no-reload"];
            updateProc.running = true;
            return;
        }

        root._beginInteractiveOverlay("update", qsTr("Preparing update..."));
        launchProcDelayTimer.restart();
    }

    function rollbackUpdate() {
        if (root.updating || root.rollingBack || !root.hasBackup) return;

        previewStepTimer.stop();
        root.rollingBack = true;
        root.statusMessage = qsTr("Restoring previous version...");
        root._beginInteractiveOverlay("rollback", qsTr("Preparing rollback..."));
        launchProcDelayTimer.restart();
    }

    function parseCheckOutput(raw) {
        try {
            var trimmed = raw.trim();
            if (!trimmed) return;
            var obj = JSON.parse(trimmed);
            if (obj && typeof obj === "object") {
                if (obj.branch) {
                    root.updateBranch = String(obj.branch).trim() || "main";
                } else {
                    root.updateBranch = "main";
                }
                if (obj.current_version) {
                    root.currentVersion = "v" + String(obj.current_version).replace(/^v/, "");
                }
                if (obj.latest_version) {
                    root.latestVersion = "v" + String(obj.latest_version).replace(/^v/, "");
                }
                root.updateAvailable = !!obj.update_available;
                root.hasBackup = !!obj.has_backup;
                root.backupVersion = obj.backup_version ? ("v" + String(obj.backup_version).replace(/^v/, "")) : "";
                root.releaseNotes = obj.release_notes ? String(obj.release_notes) : "";
                root.lastCheckTimestamp = obj.timestamp || (Date.now() / 1000);

                var d = new Date(root.lastCheckTimestamp * 1000);
                var is24 = (Config.cfg && Config.cfg.clock24h !== undefined) ? Config.cfg.clock24h : false;
                root.lastCheckStr = Qt.formatTime(d, is24 ? "HH:mm" : "hh:mm AP");

                if (root.updateAvailable) {
                    root.statusMessage = qsTr("Update available (%1)").arg(root.latestVersion);
                    if (Config.cfg && Config.cfg.autoUpdate && !root.updating) {
                        console.log("[UpdateService] Auto-update active, applying update silently in background...");
                        root.applyUpdate(true);
                    }
                } else {
                    root.statusMessage = qsTr("Asura Shell is up to date");
                }

                root.checkFinished(true, root.updateAvailable);
            }
        } catch (e) {
            console.log("[UpdateService] Parse error:", e, "output was:", raw);
            root.statusMessage = qsTr("Update check completed");
            root.checkFinished(false, false);
        }
    }
}
