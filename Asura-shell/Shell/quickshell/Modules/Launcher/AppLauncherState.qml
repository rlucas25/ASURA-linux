pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool launcherVisible: false
    property var recentIds: []

    FileView {
        id: recentsFile
        path: Quickshell.env("HOME") + "/.config/asura/launcher_recents.json"
        watchChanges: false
        onLoaded: {
            try {
                var raw = recentsFile.text();
                if (raw && raw.trim() !== "") {
                    var parsed = JSON.parse(raw);
                    if (Array.isArray(parsed))
                        root.recentIds = parsed;
                }
            } catch (e) {
                root.recentIds = [];
            }
        }
        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound) {
                root.recentIds = [];
                recentsFile.setText("[]");
            }
        }
    }

    function _saveRecents() {
        recentsFile.setText(JSON.stringify(root.recentIds || []));
    }

    function toggle() { launcherVisible = !launcherVisible }
    function show()   { launcherVisible = true }
    function hide()   { launcherVisible = false }

    function recordLaunch(id) {
        var list = (recentIds || []).slice()
        var idx  = list.indexOf(id)
        if (idx !== -1) list.splice(idx, 1)
        list.unshift(id)
        if (list.length > 12) list = list.slice(0, 12)
        recentIds = list
        _saveRecents()
    }

    function clearRecents() {
        recentIds = []
        _saveRecents()
    }
}
