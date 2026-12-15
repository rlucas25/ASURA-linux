import "../Components"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Services

ColumnLayout {
    id: myThemesCol

    required property var settingsRoot
    readonly property var root: settingsRoot

    property bool showSaveCard: false
    property string searchQuery: ""
    property string newThemeName: ""
    property string statusMessage: ""
    property bool statusIsError: false
    property string confirmingActionId: ""
    property string confirmingActionType: "" // "delete" | "overwrite"
    property string pendingExportThemeId: ""

    // Contextual Multi-Selection State
    property bool selectionMode: false
    property var selectedThemeIds: []
    property bool confirmingBatchDelete: false
    readonly property int selectedCount: selectedThemeIds ? selectedThemeIds.length : 0
    readonly property var deletableSelectedIds: {
        var ids = selectedThemeIds || [];
        var list = PresetService.themes || [];
        var builtInMap = {};
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].builtIn && list[i].id)
                builtInMap[list[i].id] = true;
        }
        return ids.filter(function(id) { return !builtInMap[id]; });
    }
    readonly property int deletableSelectedCount: deletableSelectedIds.length
    readonly property bool allVisibleSelected: filteredThemes.length > 0 && selectedCount >= filteredThemes.length

    function isThemeSelected(themeId) {
        return selectedThemeIds && selectedThemeIds.indexOf(themeId) !== -1;
    }

    function toggleThemeSelection(themeId) {
        if (!themeId) return;
        var cur = selectedThemeIds ? selectedThemeIds.slice() : [];
        var idx = cur.indexOf(themeId);
        if (idx !== -1) cur.splice(idx, 1);
        else cur.push(themeId);
        selectedThemeIds = cur;
        if (!selectionMode && cur.length > 0) {
            selectionMode = true;
            showSaveCard = false;
        }
    }

    function toggleSelectAll() {
        if (allVisibleSelected) {
            selectedThemeIds = [];
        } else {
            var allIds = [];
            for (var i = 0; i < filteredThemes.length; i++) {
                if (filteredThemes[i] && filteredThemes[i].id)
                    allIds.push(filteredThemes[i].id);
            }
            selectedThemeIds = allIds;
        }
    }

    function exitSelectionMode() {
        selectionMode = false;
        selectedThemeIds = [];
        confirmingBatchDelete = false;
    }

    readonly property var allAppearanceModules: [
        { "id": "wallpaper", "name": qsTr("Wallpaper"), "icon": "wallpaper" },
        { "id": "colors", "name": qsTr("Colors"), "icon": "palette" },
        { "id": "bar", "name": qsTr("Bar"), "icon": "toolbar" },
        { "id": "dock", "name": qsTr("Dock"), "icon": "dock_to_bottom" },
        { "id": "windows", "name": qsTr("Windows"), "icon": "space_dashboard" },
        { "id": "launcher", "name": qsTr("Launcher"), "icon": "rocket_launch" },
        { "id": "apptheming", "name": qsTr("App Theming"), "icon": "format_paint" }
    ]
    readonly property var defaultModuleIds: ["wallpaper", "colors", "bar", "dock", "windows", "launcher", "apptheming"]
    property var selectedModulesToSave: ["wallpaper", "colors", "bar", "dock", "windows", "launcher", "apptheming"]

    readonly property var filteredThemes: {
        var list = PresetService.themes || [];
        var q = myThemesCol.searchQuery.trim().toLowerCase();
        if (!q)
            return list;

        return list.filter(function(item) {
            if (!item) return false;
            var nameMatch = item.name && item.name.toLowerCase().indexOf(q) !== -1;
            var paletteMatch = item.theme && item.theme.toLowerCase().indexOf(q) !== -1;
            return nameMatch || paletteMatch;
        });
    }

    function moduleMeta(modId) {
        var key = String(modId || "").toLowerCase();
        if (key === "wallpaper") return { "icon": "wallpaper", "name": qsTr("Wallpaper") };
        if (key === "colors" || key === "theme") return { "icon": "palette", "name": qsTr("Colors") };
        if (key === "bar") return { "icon": "toolbar", "name": qsTr("Bar") };
        if (key === "windows") return { "icon": "space_dashboard", "name": qsTr("Windows") };
        if (key === "launcher") return { "icon": "rocket_launch", "name": qsTr("Launcher") };
        if (key === "apptheming" || key === "app theming") return { "icon": "format_paint", "name": qsTr("Theming") };
        return null;
    }

    function normalizedCardModules(item) {
        var raw = (item && item.modules && Array.isArray(item.modules))
            ? item.modules
            : ((item && item.tabs && Array.isArray(item.tabs)) ? item.tabs : myThemesCol.defaultModuleIds);
        var out = [];
        var seen = {};
        for (var i = 0; i < raw.length; i++) {
            var k = String(raw[i]).toLowerCase();
            if (k === "general") k = "wallpaper";
            if (k === "theme") k = "colors";
            var meta = moduleMeta(k);
            if (meta && !seen[k]) {
                seen[k] = true;
                out.push(k);
            }
        }
        return out.length > 0 ? out : myThemesCol.defaultModuleIds;
    }

    function formatDate(isoStr) {
        if (!isoStr) return "";
        try {
            var d = new Date(isoStr);
            if (isNaN(d.getTime())) return isoStr.substring(0, 10);
            var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
            var month = months[d.getMonth()] || "Jan";
            var is24 = (Config.cfg && Config.cfg.clock24h !== undefined) ? Config.cfg.clock24h : false;
            var timePart = Qt.formatTime(d, is24 ? "HH:mm" : "hh:mm AP");
            return month + " " + d.getDate() + ", " + d.getFullYear() + " • " + timePart;
        } catch (e) {
            return (isoStr || "").substring(0, 10);
        }
    }

    Layout.fillWidth: true
    Layout.rightMargin: 10
    spacing: 18

    onVisibleChanged: {
        if (visible)
            PresetService.loadThemes();
    }

    Timer {
        id: statusClearTimer
        interval: 4000
        repeat: false
        onTriggered: myThemesCol.statusMessage = ""
    }

    Process {
        id: importThemeProc
        command: ["bash", "-c", "zenity --file-selection --multiple --separator=$'\\n' --title='Import Asura Themes' --file-filter='Asura Themes (*.tar.gz *.json) | *.tar.gz *.json' 2>/dev/null"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = (this.text || text || "").trim();
                if (raw.length === 0) return;
                var lines = raw.split(/\r?\n/).map(function(s) { return s.trim(); }).filter(function(s) { return s.length > 0; });
                if (lines.length > 0)
                    PresetService.importThemesBatch(lines);
            }
        }
    }

    Process {
        id: exportBatchThemeProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var dest = (this.text || text || "").trim();
                if (dest.length > 0 && myThemesCol.selectedThemeIds.length > 0)
                    PresetService.exportThemesBatch(myThemesCol.selectedThemeIds, dest);
            }
        }
    }

    Process {
        id: exportThemeProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var dest = (this.text || text || "").trim();
                if (dest.length > 0 && myThemesCol.pendingExportThemeId !== "")
                    PresetService.exportTheme(myThemesCol.pendingExportThemeId, dest);
                myThemesCol.pendingExportThemeId = "";
            }
        }
    }

    Connections {
        target: PresetService
        function onThemeSaved(id, name) {
            myThemesCol.showSaveCard = false;
            myThemesCol.newThemeName = "";
            PresetService.loadThemes();
        }
        function onThemeApplied(id, name) {
            if (root && typeof root.showToast === "function")
                root.showToast(qsTr("Applied theme '%1'").arg(name), "style");
            PresetService.loadThemes();
        }
        function onThemeDeleted(id) {
            if (root && typeof root.showToast === "function")
                root.showToast(qsTr("Theme deleted"), "delete");
            myThemesCol.confirmingActionId = "";
            myThemesCol.confirmingActionType = "";
            PresetService.loadThemes();
        }
        function onThemeExported(id, destPath) {
            if (root && typeof root.showToast === "function")
                root.showToast(qsTr("Theme exported"), "upload");
        }
        function onThemeImported(id, name) {
            if (root && typeof root.showToast === "function")
                root.showToast(qsTr("Imported theme '%1'").arg(name), "download");
            PresetService.loadThemes();
        }
        function onThemesBatchDeleted(count) {
            myThemesCol.exitSelectionMode();
            if (root && typeof root.showToast === "function")
                root.showToast(count === 1 ? qsTr("1 theme deleted") : qsTr("%1 themes deleted").arg(count), "delete");
            PresetService.loadThemes();
        }
        function onThemesBatchExported(count, destPath) {
            myThemesCol.exitSelectionMode();
            if (root && typeof root.showToast === "function")
                root.showToast(count === 1 ? qsTr("1 theme exported") : qsTr("%1 themes exported").arg(count), "upload");
        }
        function onThemesBatchImported(count) {
            if (root && typeof root.showToast === "function")
                root.showToast(count === 1 ? qsTr("1 theme imported") : qsTr("%1 themes imported").arg(count), "download");
            PresetService.loadThemes();
        }
        function onThemeError(message) {
            if (root && typeof root.showToast === "function")
                root.showToast(message, "error");
        }
    }

    // Header
    SettingSectionHeader {
        title: qsTr("My Themes")
        description: qsTr("Save and switch your visual style: Wallpaper, Colors, Bar, Windows, Launcher, and App Theming")
        icon: "style"

        extraContent: RowLayout {
            spacing: 8

            Rectangle {
                implicitHeight: 28
                implicitWidth: themeCountText.implicitWidth + 20
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SecondaryContainer

                Text {
                    id: themeCountText
                    anchors.centerIn: parent
                    text: (PresetService.themes ? PresetService.themes.length : 0) + " " + qsTr("themes")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.m3OnSecondaryContainer
                }
            }

            SettingButton {
                visible: PresetService.themes && PresetService.themes.length > 0
                text: myThemesCol.selectionMode ? qsTr("Done") : qsTr("Select")
                icon: myThemesCol.selectionMode ? "check" : "checklist"
                variant: "secondary"
                compact: true
                onClicked: {
                    if (myThemesCol.selectionMode) {
                        myThemesCol.exitSelectionMode();
                    } else {
                        myThemesCol.selectionMode = true;
                        myThemesCol.showSaveCard = false;
                    }
                }
            }

            SettingButton {
                text: qsTr("Import")
                icon: "download"
                variant: "secondary"
                compact: true
                onClicked: {
                    importThemeProc.running = false;
                    importThemeProc.running = true;
                }
            }
        }
    }

    // Contextual Action Bar (replaces Search + Save row while selectionMode is active)
    Rectangle {
        visible: myThemesCol.selectionMode
        Layout.fillWidth: true
        implicitHeight: 52
        radius: Math.min(16, Config.m3ClampedCardRadius(implicitHeight))
        color: Colors.m3SecondaryContainer

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 12
            spacing: 10

            // Circular Close (exit selection mode)
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                color: exitSelH.hovered ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : "transparent"

                HoverHandler { id: exitSelH }

                Text {
                    anchors.centerIn: parent
                    text: "close"
                    font.pixelSize: 18
                    font.family: "Material Symbols Rounded"
                    color: Colors.m3OnSecondaryContainer
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: myThemesCol.exitSelectionMode()
                }
            }

            Text {
                text: qsTr("%1 selected").arg(myThemesCol.selectedCount)
                font.family: "Google Sans"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: Colors.m3OnSecondaryContainer
            }

            Rectangle {
                implicitWidth: selAllRow.implicitWidth + 18
                implicitHeight: 30
                radius: Config.m3PillRadius(implicitHeight)
                color: selAllH.hovered ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.18) : Qt.alpha(Colors.m3OnSecondaryContainer, 0.10)

                HoverHandler { id: selAllH }

                RowLayout {
                    id: selAllRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: myThemesCol.allVisibleSelected ? "deselect" : "select_all"
                        font.pixelSize: 14
                        font.family: "Material Symbols Rounded"
                        color: Colors.m3OnSecondaryContainer
                    }

                    Text {
                        text: myThemesCol.allVisibleSelected ? qsTr("Deselect All") : qsTr("Select All")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: Colors.m3OnSecondaryContainer
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: myThemesCol.toggleSelectAll()
                }
            }

            Item { Layout.fillWidth: true }

            // Export Selected (tonal pill)
            Rectangle {
                readonly property bool isEnabled: myThemesCol.selectedCount > 0
                implicitWidth: expSelRow.implicitWidth + 22
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                opacity: isEnabled ? 1.0 : 0.42
                color: (isEnabled && expSelH.hovered)
                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.22)
                    : Qt.alpha(Colors.m3OnSecondaryContainer, 0.12)

                HoverHandler { id: expSelH }

                RowLayout {
                    id: expSelRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: "upload"
                        font.pixelSize: 15
                        font.family: "Material Symbols Rounded"
                        color: Colors.m3OnSecondaryContainer
                    }

                    Text {
                        text: qsTr("Export Selected")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: Colors.m3OnSecondaryContainer
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: parent.isEnabled
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        exportBatchThemeProc.command = [
                            "bash", "-c",
                            "f=$(zenity --file-selection --save --confirm-overwrite --title='Export Selected Themes Bundle' --filename='asura-themes-bundle.tar.gz' 2>/dev/null); if [ -n \"$f\" ]; then printf '%s' \"$f\"; fi"
                        ];
                        exportBatchThemeProc.running = false;
                        exportBatchThemeProc.running = true;
                    }
                }
            }

            // Delete Selected (error-tinted pill; ignores built-in default theme)
            Rectangle {
                readonly property bool isEnabled: myThemesCol.deletableSelectedCount > 0
                implicitWidth: delSelRow.implicitWidth + 22
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                opacity: isEnabled ? 1.0 : 0.42
                color: (isEnabled && delSelH.hovered)
                    ? Qt.alpha(Colors.cfg.error, 0.30)
                    : Qt.alpha(Colors.cfg.error, 0.20)

                HoverHandler { id: delSelH }

                RowLayout {
                    id: delSelRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: "delete"
                        font.pixelSize: 15
                        font.family: "Material Symbols Rounded"
                        color: Colors.cfg.error
                    }

                    Text {
                        text: qsTr("Delete Selected")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: Colors.cfg.error
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: parent.isEnabled
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: myThemesCol.confirmingBatchDelete = true
                }
            }
        }
    }

    // Batch Delete Confirmation Card
    SettingCard {
        visible: myThemesCol.selectionMode && myThemesCol.confirmingBatchDelete && myThemesCol.deletableSelectedCount > 0
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: "warning"
                font.pixelSize: 20
                font.family: "Material Symbols Rounded"
                color: Colors.cfg.error
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: myThemesCol.deletableSelectedCount === 1
                        ? qsTr("Delete 1 selected theme?")
                        : qsTr("Delete %1 selected themes?").arg(myThemesCol.deletableSelectedCount)
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Colors.cfg.error
                }

                Text {
                    Layout.fillWidth: true
                    text: qsTr("This permanently removes the selected custom themes and their archived wallpapers.")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: root.textMuted
                }
            }

            SettingButton {
                text: qsTr("Cancel")
                variant: "ghost"
                compact: true
                onClicked: myThemesCol.confirmingBatchDelete = false
            }

            SettingButton {
                text: qsTr("Delete (%1)").arg(myThemesCol.deletableSelectedCount)
                icon: "delete"
                variant: "danger"
                compact: true
                onClicked: PresetService.deleteThemesBatch(myThemesCol.deletableSelectedIds)
            }
        }
    }

    // Search + Primary Save Button (hidden during selectionMode)
    RowLayout {
        visible: !myThemesCol.selectionMode
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainerHigh

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: "search"
                    font.pixelSize: 17
                    font.family: "Material Symbols Rounded"
                    color: themeSearchInput.activeFocus ? root.color1 : root.textMuted
                }

                TextInput {
                    id: themeSearchInput
                    Layout.fillWidth: true
                    text: myThemesCol.searchQuery
                    onTextChanged: myThemesCol.searchQuery = text
                    color: root.textBright
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter

                    Text {
                        anchors.fill: parent
                        text: qsTr("Filter themes...")
                        color: root.textMuted
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter
                        visible: !parent.text && !parent.activeFocus
                    }
                }

                Text {
                    visible: myThemesCol.searchQuery !== ""
                    text: "close"
                    font.pixelSize: 15
                    font.family: "Material Symbols Rounded"
                    color: root.textMuted

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: myThemesCol.searchQuery = ""
                    }
                }
            }
        }

        SettingButton {
            text: myThemesCol.showSaveCard ? qsTr("Cancel") : qsTr("Save Current Theme")
            icon: myThemesCol.showSaveCard ? "close" : "add"
            variant: myThemesCol.showSaveCard ? "secondary" : "primary"
            onClicked: {
                myThemesCol.showSaveCard = !myThemesCol.showSaveCard;
                if (myThemesCol.showSaveCard) {
                    myThemesCol.selectedModulesToSave = myThemesCol.defaultModuleIds.slice();
                    newThemeNameInput.forceActiveFocus();
                }
            }
        }
    }

    // Expandable Save Current Theme Card
    SettingCard {
        id: saveThemeCard
        visible: myThemesCol.showSaveCard
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "bookmark_add"
                font.pixelSize: 18
                font.family: "Material Symbols Rounded"
                color: root.color1
            }

            Text {
                text: qsTr("Save Current Appearance as Theme")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: root.textBright
            }

            Item { Layout.fillWidth: true }

            Text {
                text: qsTr("Only visual Appearance settings are stored")
                font.family: "Google Sans"
                font.pixelSize: 11
                color: root.textMuted
            }
        }

        // Current appearance preview strip
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 74
            radius: 14
            color: Colors.m3SurfaceContainerHigh

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 12

                Rectangle {
                    implicitWidth: 96
                    implicitHeight: 54
                    radius: 10
                    color: Colors.m3SurfaceContainer
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: Config.wallpaperUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    RowLayout {
                        spacing: 8

                        Text {
                            text: (Config.cfg && Config.cfg.colorsAutoGenerate)
                                ? qsTr("Dynamic Palette")
                                : ((Config.cfg && Config.cfg.theme) ? Config.cfg.theme.toUpperCase() : qsTr("Current Palette"))
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: root.textBright
                        }

                        Rectangle {
                            implicitHeight: 20
                            implicitWidth: curModeLbl.implicitWidth + 14
                            radius: Config.m3PillRadius(implicitHeight)
                            color: Colors.m3SecondaryContainer

                            Text {
                                id: curModeLbl
                                anchors.centerIn: parent
                                text: (Config.cfg && Config.cfg.isDarkMode) ? qsTr("Dark") : qsTr("Light")
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: Colors.m3OnSecondaryContainer
                            }
                        }
                    }

                    RowLayout {
                        spacing: 6

                        Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: Colors.cfg.primary }
                        Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: Colors.cfg.secondary }
                        Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: Colors.cfg.surface }
                        Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: Colors.cfg.base00 }
                    }
                }
            }
        }

        // Appearance modules selector chips
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Included Appearance Modules")
                font.family: "Google Sans"
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: root.textMuted
            }

            Flow {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: myThemesCol.allAppearanceModules

                    delegate: Rectangle {
                        id: themeModChip
                        required property var modelData
                        readonly property bool isChecked: myThemesCol.selectedModulesToSave.indexOf(modelData.id) !== -1

                        implicitHeight: 32
                        implicitWidth: modChipRow.implicitWidth + 22
                        radius: Config.m3PillRadius(implicitHeight)
                        color: isChecked
                            ? Colors.m3SecondaryContainer
                            : (modChipH.hovered ? Qt.alpha(Colors.m3SecondaryContainer, 0.45) : Colors.m3SurfaceContainerHigh)

                        Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                        RowLayout {
                            id: modChipRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: themeModChip.isChecked ? "check" : themeModChip.modelData.icon
                                font.pixelSize: 14
                                font.family: "Material Symbols Rounded"
                                color: themeModChip.isChecked ? Colors.m3OnSecondaryContainer : root.textMuted
                            }

                            Text {
                                text: themeModChip.modelData.name
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: themeModChip.isChecked ? Font.DemiBold : Font.Medium
                                color: themeModChip.isChecked ? Colors.m3OnSecondaryContainer : root.textColor
                            }
                        }

                        HoverHandler { id: modChipH }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var cur = myThemesCol.selectedModulesToSave.slice();
                                var idx = cur.indexOf(themeModChip.modelData.id);
                                if (idx !== -1) cur.splice(idx, 1);
                                else cur.push(themeModChip.modelData.id);
                                myThemesCol.selectedModulesToSave = cur;
                            }
                        }
                    }
                }
            }
        }

        // Theme Name + Confirm Save
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SurfaceContainerHigh

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 8

                    Text {
                        text: "edit"
                        font.pixelSize: 16
                        font.family: "Material Symbols Rounded"
                        color: newThemeNameInput.activeFocus ? root.color1 : root.textMuted
                    }

                    TextInput {
                        id: newThemeNameInput
                        Layout.fillWidth: true
                        text: myThemesCol.newThemeName
                        onTextChanged: myThemesCol.newThemeName = text
                        color: root.textBright
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        selectByMouse: true
                        verticalAlignment: TextInput.AlignVCenter
                        onAccepted: saveThemeBtn.clicked()

                        Text {
                            anchors.fill: parent
                            text: qsTr("Enter a theme name (e.g. Midnight Indigo, Warm Paper)...")
                            color: root.textMuted
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            verticalAlignment: Text.AlignVCenter
                            visible: !parent.text && !parent.activeFocus
                        }
                    }
                }
            }

            SettingButton {
                id: saveThemeBtn
                text: qsTr("Save Theme")
                icon: "save"
                variant: "primary"
                disabled: myThemesCol.selectedModulesToSave.length === 0
                onClicked: {
                    if (myThemesCol.selectedModulesToSave.length === 0) return;
                    var nameToSave = myThemesCol.newThemeName.trim();
                    if (!nameToSave)
                        nameToSave = (Config.cfg && Config.cfg.theme ? Config.cfg.theme : "Custom") + " Theme";
                    PresetService.saveCurrentTheme(nameToSave, myThemesCol.selectedModulesToSave);
                }
            }
        }
    }

    // Empty State
    SettingCard {
        visible: myThemesCol.filteredThemes.length === 0
        implicitHeight: 190

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignCenter
            spacing: 8

            Item { Layout.fillHeight: true }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "style"
                font.pixelSize: 42
                font.family: "Material Symbols Rounded"
                color: root.textMuted
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: (PresetService.themes && PresetService.themes.length > 0)
                    ? qsTr("No themes found matching '%1'").arg(myThemesCol.searchQuery)
                    : qsTr("No themes saved yet")
                font.family: "Google Sans"
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: root.textBright
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: (PresetService.themes && PresetService.themes.length > 0)
                    ? qsTr("Try clearing your search filter")
                    : qsTr("Click '+ Save Current Theme' above to save your visual setup")
                font.family: "Google Sans"
                font.pixelSize: 11
                color: root.textMuted
            }

            Item { Layout.fillHeight: true }
        }
    }

    // 2-Column Visual Theme Grid
    GridLayout {
        id: themeGrid

        visible: myThemesCol.filteredThemes.length > 0
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 14
        rowSpacing: 14

        Repeater {
            model: myThemesCol.filteredThemes

            delegate: Rectangle {
                id: themeCard
                required property var modelData
                required property int index

                readonly property bool isActiveTheme: {
                    if (PresetService.activeThemeId === modelData.id)
                        return true;
                    if (Config.cfg && Config.cfg.wallpaper && modelData.wallpaperCopyPath && Config.cfg.wallpaper.indexOf(modelData.id) !== -1)
                        return true;
                    return false;
                }
                readonly property bool isConfirmingThis: myThemesCol.confirmingActionId === modelData.id
                readonly property bool isSelectedForBatch: myThemesCol.isThemeSelected(modelData.id)
                readonly property var cardModules: myThemesCol.normalizedCardModules(modelData)

                Layout.fillWidth: true
                Layout.preferredWidth: (themeGrid.width - themeGrid.columnSpacing) / 2
                Layout.minimumWidth: 280
                implicitHeight: 256
                radius: Config.m3CardRadius
                color: Qt.alpha(Colors.m3SurfaceContainer, Math.min(1.0, Config.effectiveGeneralOpacity + 0.05))
                border.width: (isSelectedForBatch || isActiveTheme) ? 2 : 0
                border.color: isSelectedForBatch ? root.color1 : (isActiveTheme ? Qt.alpha(root.color1, 0.55) : "transparent")
                clip: true

                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                HoverHandler { id: themeCardH }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // Wallpaper preview header
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 118
                        color: Colors.m3SurfaceContainerHigh
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: themeCard.modelData.wallpaperCopyPath ? ("file://" + themeCard.modelData.wallpaperCopyPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize: Qt.size(400, 180)
                        }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.alpha("#111318", 0.42) }
                                GradientStop { position: 0.5; color: "transparent" }
                                GradientStop { position: 1.0; color: Qt.alpha("#111318", 0.68) }
                            }
                        }

                        // Top row: Selection circle (hover or selectionMode) + Active badge + Date pill
                        RowLayout {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 10
                            spacing: 6

                            Rectangle {
                                id: cardSelectCircle
                                visible: themeCardH.hovered || myThemesCol.selectionMode || themeCard.isSelectedForBatch
                                implicitWidth: 24
                                implicitHeight: 24
                                radius: 12
                                color: themeCard.isSelectedForBatch ? root.color1 : Qt.alpha("#111318", 0.68)
                                border.width: themeCard.isSelectedForBatch ? 0 : 1
                                border.color: Qt.alpha("#ffffff", 0.72)
                                z: 15

                                Text {
                                    anchors.centerIn: parent
                                    visible: themeCard.isSelectedForBatch
                                    text: "check"
                                    font.pixelSize: 15
                                    font.family: "Material Symbols Rounded"
                                    color: root.foreground
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: myThemesCol.toggleThemeSelection(themeCard.modelData.id)
                                }
                            }

                            Rectangle {
                                visible: Boolean(themeCard.modelData.builtIn)
                                implicitHeight: 24
                                implicitWidth: defaultThemePillRow.implicitWidth + 14
                                radius: Config.m3PillRadius(implicitHeight)
                                color: Qt.alpha("#111318", 0.78)

                                RowLayout {
                                    id: defaultThemePillRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: "verified"
                                        font.pixelSize: 12
                                        font.family: "Material Symbols Rounded"
                                        color: root.color1
                                    }

                                    Text {
                                        text: qsTr("DEFAULT")
                                        font.family: "Google Sans"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: "#ffffff"
                                    }
                                }
                            }

                            Rectangle {
                                visible: themeCard.isActiveTheme
                                implicitHeight: 24
                                implicitWidth: activePillRow.implicitWidth + 16
                                radius: Config.m3PillRadius(implicitHeight)
                                color: root.color1

                                RowLayout {
                                    id: activePillRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: "check"
                                        font.pixelSize: 12
                                        font.family: "Material Symbols Rounded"
                                        color: root.foreground
                                    }

                                    Text {
                                        text: qsTr("ACTIVE")
                                        font.family: "Google Sans"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: root.foreground
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                implicitHeight: 22
                                implicitWidth: themeDateText.implicitWidth + 14
                                radius: Config.m3PillRadius(implicitHeight)
                                color: Qt.alpha("#111318", 0.78)

                                Text {
                                    id: themeDateText
                                    anchors.centerIn: parent
                                    text: myThemesCol.formatDate(themeCard.modelData.updatedAt || themeCard.modelData.createdAt)
                                    font.family: "Google Sans"
                                    font.pixelSize: 9
                                    color: "#ffffff"
                                }
                            }
                        }

                        // Bottom-left color mode pill
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.margins: 10
                            implicitHeight: 22
                            implicitWidth: stylePillRow.implicitWidth + 14
                            radius: Config.m3PillRadius(implicitHeight)
                            color: Qt.alpha("#111318", 0.78)

                            RowLayout {
                                id: stylePillRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: "palette"
                                    font.pixelSize: 12
                                    font.family: "Material Symbols Rounded"
                                    color: themeCard.modelData.primaryColor || root.color1
                                }

                                Text {
                                    text: (themeCard.modelData.theme || qsTr("Theme")) + (themeCard.modelData.isDarkMode ? " • Dark" : " • Light")
                                    font.family: "Google Sans"
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    color: "#ffffff"
                                }
                            }
                        }
                    }

                    // Card body (normal vs confirmation)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8
                            visible: !themeCard.isConfirmingThis

                            // Name + Palette dots
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: themeCard.modelData.name || qsTr("Untitled Theme")
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    color: themeCard.isActiveTheme ? Colors.m3OnSecondaryContainer : root.textBright
                                    elide: Text.ElideRight
                                }

                                RowLayout {
                                    spacing: 4

                                    Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: themeCard.modelData.primaryColor || root.color1 }
                                    Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: themeCard.modelData.secondaryColor || root.color2 }
                                    Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: themeCard.modelData.surfaceColor || root.surface }
                                    Rectangle { implicitWidth: 14; implicitHeight: 14; radius: 7; color: themeCard.modelData.backgroundColor || root.background }
                                }
                            }

                            // Appearance-only module tags (compact single-row fit: Wallpaper, Colors, Bar, Windows, Launcher, Theming)
                            Flow {
                                Layout.fillWidth: true
                                spacing: 4

                                Repeater {
                                    model: themeCard.cardModules

                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property var meta: myThemesCol.moduleMeta(modelData)

                                        visible: meta !== null
                                        implicitHeight: 20
                                        implicitWidth: tagRow.implicitWidth + 10
                                        radius: Config.m3PillRadius(implicitHeight)
                                        color: Colors.m3SurfaceContainerHigh

                                        RowLayout {
                                            id: tagRow
                                            anchors.centerIn: parent
                                            spacing: 3

                                            Text {
                                                text: meta ? meta.icon : ""
                                                font.pixelSize: 10
                                                font.family: "Material Symbols Rounded"
                                                color: root.color1
                                            }

                                            Text {
                                                text: meta ? meta.name : ""
                                                font.family: "Google Sans"
                                                font.pixelSize: 9
                                                font.weight: Font.Medium
                                                color: root.textMuted
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Action buttons: Tonal Apply + separate Update pill + circular Export + circular Delete
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    id: applyThemeBtn
                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: Config.m3PillRadius(implicitHeight)
                                    color: applyThemeH.hovered
                                        ? Qt.lighter(Colors.m3SecondaryContainer, 1.12)
                                        : Colors.m3SecondaryContainer

                                    Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                                    HoverHandler { id: applyThemeH }

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Text {
                                            text: themeCard.isActiveTheme ? "check" : "play_arrow"
                                            font.pixelSize: 15
                                            font.family: "Material Symbols Rounded"
                                            color: Colors.m3OnSecondaryContainer
                                        }

                                        Text {
                                            text: themeCard.isActiveTheme ? qsTr("Active") : qsTr("Apply")
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            color: Colors.m3OnSecondaryContainer
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: PresetService.applyTheme(themeCard.modelData.id)
                                    }
                                }

                                Rectangle {
                                    id: updateThemeBtn
                                    visible: !Boolean(themeCard.modelData.builtIn)
                                    implicitWidth: updateThemeRow.implicitWidth + 20
                                    implicitHeight: 34
                                    radius: Config.m3PillRadius(implicitHeight)
                                    color: updateThemeH.hovered ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                                    Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                                    HoverHandler { id: updateThemeH }

                                    RowLayout {
                                        id: updateThemeRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Text {
                                            text: "sync"
                                            font.pixelSize: 15
                                            font.family: "Material Symbols Rounded"
                                            color: updateThemeH.hovered ? Colors.m3OnSecondaryContainer : root.textColor
                                        }

                                        Text {
                                            text: qsTr("Update")
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            color: updateThemeH.hovered ? Colors.m3OnSecondaryContainer : root.textBright
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            myThemesCol.confirmingActionId = themeCard.modelData.id;
                                            myThemesCol.confirmingActionType = "overwrite";
                                        }
                                    }
                                }

                                Rectangle {
                                    id: exportThemeIconBtn
                                    implicitWidth: 34
                                    implicitHeight: 34
                                    radius: Config.m3PillRadius(implicitHeight)
                                    color: exportThemeBtnH.hovered ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh
                                    ToolTip.visible: exportThemeBtnH.hovered
                                    ToolTip.text: qsTr("Export theme archive")

                                    Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                                    HoverHandler { id: exportThemeBtnH }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "upload"
                                        font.pixelSize: 16
                                        font.family: "Material Symbols Rounded"
                                        color: exportThemeBtnH.hovered ? Colors.m3OnSecondaryContainer : root.textColor
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            var safeName = (themeCard.modelData.name || "asura-theme").replace(/[^a-zA-Z0-9_\-]+/g, "_");
                                            myThemesCol.pendingExportThemeId = themeCard.modelData.id;
                                            exportThemeProc.command = [
                                                "bash", "-c",
                                                "f=$(zenity --file-selection --save --confirm-overwrite --title='Export Asura Theme' --filename='" + safeName + ".tar.gz' 2>/dev/null); if [ -n \"$f\" ]; then printf '%s' \"$f\"; fi"
                                            ];
                                            exportThemeProc.running = false;
                                            exportThemeProc.running = true;
                                        }
                                    }
                                }

                                Rectangle {
                                    id: deleteThemeIconBtn
                                    visible: !Boolean(themeCard.modelData.builtIn)
                                    implicitWidth: 34
                                    implicitHeight: 34
                                    radius: Config.m3PillRadius(implicitHeight)
                                    color: delThemeBtnH.hovered ? Qt.alpha(Colors.cfg.error, 0.24) : Qt.alpha(Colors.cfg.error, 0.14)
                                    ToolTip.visible: delThemeBtnH.hovered
                                    ToolTip.text: qsTr("Delete theme")

                                    Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                                    HoverHandler { id: delThemeBtnH }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "delete"
                                        font.pixelSize: 16
                                        font.family: "Material Symbols Rounded"
                                        color: Colors.cfg.error
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            myThemesCol.confirmingActionId = themeCard.modelData.id;
                                            myThemesCol.confirmingActionType = "delete";
                                        }
                                    }
                                }
                            }
                        }

                        // Inline confirmation overlay
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8
                            visible: themeCard.isConfirmingThis

                            Text {
                                Layout.fillWidth: true
                                text: myThemesCol.confirmingActionType === "delete"
                                    ? qsTr("Delete theme '%1'?").arg(themeCard.modelData.name)
                                    : qsTr("Update '%1' with current Appearance?").arg(themeCard.modelData.name)
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: myThemesCol.confirmingActionType === "delete" ? Colors.cfg.error : root.color1
                                wrapMode: Text.Wrap
                            }

                            Text {
                                Layout.fillWidth: true
                                text: myThemesCol.confirmingActionType === "delete"
                                    ? qsTr("Removes this theme and its saved wallpaper copy.")
                                    : qsTr("Replaces this theme with your current Wallpaper, Colors, Bar, Windows, Launcher, and App Theming.")
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                color: root.textMuted
                                wrapMode: Text.Wrap
                            }

                            Item { Layout.fillHeight: true }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                SettingButton {
                                    Layout.fillWidth: true
                                    text: myThemesCol.confirmingActionType === "delete" ? qsTr("Delete") : qsTr("Update")
                                    variant: myThemesCol.confirmingActionType === "delete" ? "danger" : "primary"
                                    compact: true
                                    onClicked: {
                                        if (myThemesCol.confirmingActionType === "delete") {
                                            PresetService.deleteTheme(themeCard.modelData.id);
                                        } else {
                                            PresetService.overwriteTheme(themeCard.modelData.id, themeCard.cardModules);
                                            myThemesCol.confirmingActionId = "";
                                            myThemesCol.confirmingActionType = "";
                                        }
                                    }
                                }

                                SettingButton {
                                    text: qsTr("Cancel")
                                    variant: "ghost"
                                    compact: true
                                    onClicked: {
                                        myThemesCol.confirmingActionId = "";
                                        myThemesCol.confirmingActionType = "";
                                    }
                                }
                            }
                        }
                    }
                }

                // Full-card click overlay while selectionMode is active
                MouseArea {
                    anchors.fill: parent
                    visible: myThemesCol.selectionMode
                    z: 20
                    cursorShape: Qt.PointingHandCursor
                    onClicked: myThemesCol.toggleThemeSelection(themeCard.modelData.id)
                }
            }
        }
    }
}

