import "../Components"
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Services

ColumnLayout {
    id: presetsTabCol

    required property var settingsRoot
    readonly property var root: settingsRoot

    property bool showSaveCard: false
    property string searchQuery: ""
    property string newPresetName: ""
    property string statusMessage: ""
    property bool statusIsError: false

    // Inline confirmation state per card
    property string confirmingActionId: ""
    property string confirmingActionType: "" // "restore" | "overwrite" | "delete"
    property var selectedModulesToRestore: []

    readonly property var allSystemModules: [
        { "id": "appearance", "name": qsTr("Appearance"), "icon": "palette" },
        { "id": "display", "name": qsTr("Display"), "icon": "monitor" },
        { "id": "power", "name": qsTr("Power"), "icon": "bolt" },
        { "id": "input", "name": qsTr("Input"), "icon": "keyboard" },
        { "id": "apps", "name": qsTr("Apps"), "icon": "apps" },
        { "id": "notifications", "name": qsTr("Notifications"), "icon": "notifications" },
        { "id": "shortcuts", "name": qsTr("Shortcuts"), "icon": "keyboard_command_key" }
    ]
    readonly property var allModuleIds: ["appearance", "display", "power", "input", "apps", "notifications", "shortcuts"]
    property var selectedModulesToSave: ["appearance", "display", "power", "input", "apps", "notifications", "shortcuts"]

    property string pendingExportPresetId: ""

    readonly property var filteredPresets: {
        var list = PresetService.presets || [];
        var q = presetsTabCol.searchQuery.trim().toLowerCase();
        if (!q)
            return list;

        return list.filter(function(item) {
            if (!item) return false;
            var nameMatch = item.name && item.name.toLowerCase().indexOf(q) !== -1;
            var themeMatch = item.theme && item.theme.toLowerCase().indexOf(q) !== -1;
            return nameMatch || themeMatch;
        });
    }

    function moduleMeta(modId) {
        var key = String(modId || "").toLowerCase();
        if (key === "appearance" || key === "theme" || key === "general" || key === "bar" || key === "dock" || key === "windows" || key === "launcher" || key === "apptheming")
            return { "id": "appearance", "icon": "palette", "name": qsTr("Appearance") };
        if (key === "display" || key === "monitors")
            return { "id": "display", "icon": "monitor", "name": qsTr("Display") };
        if (key === "power")
            return { "id": "power", "icon": "bolt", "name": qsTr("Power") };
        if (key === "input" || key === "keyboard")
            return { "id": "input", "icon": "keyboard", "name": qsTr("Input") };
        if (key === "apps" || key === "defaultapps")
            return { "id": "apps", "icon": "apps", "name": qsTr("Apps") };
        if (key === "notifications")
            return { "id": "notifications", "icon": "notifications", "name": qsTr("Notifications") };
        if (key === "shortcuts")
            return { "id": "shortcuts", "icon": "keyboard_command_key", "name": qsTr("Shortcuts") };
        return null;
    }

    function normalizedPresetModules(item) {
        var raw = (item && item.modules && Array.isArray(item.modules))
            ? item.modules
            : ((item && item.tabs && Array.isArray(item.tabs)) ? item.tabs : presetsTabCol.allModuleIds);
        var seen = {};
        for (var i = 0; i < raw.length; i++) {
            var meta = moduleMeta(raw[i]);
            if (meta) seen[meta.id] = true;
        }
        var ordered = [];
        for (var j = 0; j < presetsTabCol.allModuleIds.length; j++) {
            var cid = presetsTabCol.allModuleIds[j];
            if (seen[cid]) ordered.push(cid);
        }
        return ordered.length > 0 ? ordered : presetsTabCol.allModuleIds.slice();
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

    function showBanner(msg, isErr) {
        presetsTabCol.statusMessage = msg;
        presetsTabCol.statusIsError = !!isErr;
        statusClearTimer.restart();
    }

    Layout.fillWidth: true
    Layout.rightMargin: 14
    spacing: 18

    onVisibleChanged: {
        if (visible)
            PresetService.loadPresets();
    }

    Timer {
        id: statusClearTimer
        interval: 4500
        repeat: false
        onTriggered: presetsTabCol.statusMessage = ""
    }

    // Native file pickers for Import / Export
    Process {
        id: importFileProc
        command: ["bash", "-c", "f=$(zenity --file-selection --title='Import Asura Preset' --file-filter='Asura Presets (*.tar.gz *.json) | *.tar.gz *.json' 2>/dev/null); if [ -n \"$f\" ]; then printf '%s' \"$f\"; fi"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var picked = (this.text || text || "").trim();
                if (picked.length > 0)
                    PresetService.importPreset(picked);
            }
        }
    }

    Process {
        id: exportFileProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var dest = (this.text || text || "").trim();
                if (dest.length > 0 && presetsTabCol.pendingExportPresetId !== "")
                    PresetService.exportPreset(presetsTabCol.pendingExportPresetId, dest);
                presetsTabCol.pendingExportPresetId = "";
            }
        }
    }

    Connections {
        target: PresetService
        function onPresetSaved(id, name) {
            presetsTabCol.showSaveCard = false;
            presetsTabCol.newPresetName = "";
            presetsTabCol.confirmingActionId = "";
            presetsTabCol.confirmingActionType = "";
        }
        function onPresetApplied(id, name) {
            if (root && typeof root.showToast === "function")
                root.showToast(qsTr("Restored preset '%1'").arg(name), "restore");
            presetsTabCol.confirmingActionId = "";
            presetsTabCol.confirmingActionType = "";
        }
        function onPresetDeleted(id) {
            if (root && typeof root.showToast === "function")
                root.showToast(qsTr("Preset deleted"), "delete");
            presetsTabCol.confirmingActionId = "";
            presetsTabCol.confirmingActionType = "";
        }
        function onPresetExported(id, destPath) {
            if (root && typeof root.showToast === "function")
                root.showToast(qsTr("Preset exported"), "upload");
        }
        function onPresetImported(id, name) {
            if (root && typeof root.showToast === "function")
                root.showToast(qsTr("Imported preset '%1'").arg(name), "download");
        }
        function onPresetError(message) {
            if (root && typeof root.showToast === "function")
                root.showToast(message, "error");
        }
    }

    // Header: Title + Subtitle + Count Pill + Import (tonal) + Save Preset (primary)
    SettingSectionHeader {
        title: qsTr("Presets")
        description: qsTr("Save and restore complete Asura configuration snapshots")
        icon: "inventory_2"

        extraContent: RowLayout {
            spacing: 8

            Rectangle {
                implicitHeight: 28
                implicitWidth: presetCountText.implicitWidth + 20
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SecondaryContainer

                Text {
                    id: presetCountText
                    anchors.centerIn: parent
                    text: (PresetService.presets ? PresetService.presets.length : 0) + " " + qsTr("presets")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.m3OnSecondaryContainer
                }
            }

            SettingButton {
                text: qsTr("Import")
                icon: "download"
                variant: "secondary"
                compact: true
                onClicked: {
                    importFileProc.running = false;
                    importFileProc.running = true;
                }
            }

            SettingButton {
                text: presetsTabCol.showSaveCard ? qsTr("Cancel") : qsTr("Save Preset")
                icon: presetsTabCol.showSaveCard ? "close" : "add"
                variant: presetsTabCol.showSaveCard ? "secondary" : "primary"
                compact: true
                onClicked: {
                    presetsTabCol.showSaveCard = !presetsTabCol.showSaveCard;
                    if (presetsTabCol.showSaveCard) {
                        presetsTabCol.selectedModulesToSave = presetsTabCol.allModuleIds.slice();
                        newPresetNameInput.forceActiveFocus();
                    }
                }
            }
        }
    }

    // Search Filter Pill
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
                color: searchInput.activeFocus ? root.color1 : root.textMuted
            }

            TextInput {
                id: searchInput
                Layout.fillWidth: true
                text: presetsTabCol.searchQuery
                onTextChanged: presetsTabCol.searchQuery = text
                color: root.textBright
                font.family: "Google Sans"
                font.pixelSize: 12
                selectByMouse: true
                verticalAlignment: TextInput.AlignVCenter

                Text {
                    anchors.fill: parent
                    text: qsTr("Filter presets...")
                    color: root.textMuted
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    verticalAlignment: Text.AlignVCenter
                    visible: !parent.text && !parent.activeFocus
                }
            }

            Text {
                visible: presetsTabCol.searchQuery !== ""
                text: "close"
                font.pixelSize: 15
                font.family: "Material Symbols Rounded"
                color: root.textMuted

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: presetsTabCol.searchQuery = ""
                }
            }
        }
    }

    // Expandable Save Full System Snapshot Card
    SettingCard {
        id: saveCard
        visible: presetsTabCol.showSaveCard
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "backup"
                font.pixelSize: 18
                font.family: "Material Symbols Rounded"
                color: root.color1
            }

            Text {
                text: qsTr("Create System Configuration Snapshot")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: root.textBright
            }

            Item { Layout.fillWidth: true }

            SettingButton {
                text: qsTr("Select All")
                compact: true
                variant: "secondary"
                onClicked: presetsTabCol.selectedModulesToSave = presetsTabCol.allModuleIds.slice()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Modules to Include in Snapshot")
                font.family: "Google Sans"
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: root.textMuted
            }

            Flow {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: presetsTabCol.allSystemModules

                    delegate: Rectangle {
                        id: saveModChip
                        required property var modelData
                        readonly property bool isChecked: presetsTabCol.selectedModulesToSave.indexOf(modelData.id) !== -1

                        implicitHeight: 32
                        implicitWidth: saveModRow.implicitWidth + 22
                        radius: Config.m3PillRadius(implicitHeight)
                        color: isChecked
                            ? Colors.m3SecondaryContainer
                            : (saveModH.hovered ? Qt.alpha(Colors.m3SecondaryContainer, 0.45) : Colors.m3SurfaceContainerHigh)

                        Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                        RowLayout {
                            id: saveModRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: saveModChip.isChecked ? "check" : saveModChip.modelData.icon
                                font.pixelSize: 14
                                font.family: "Material Symbols Rounded"
                                color: saveModChip.isChecked ? Colors.m3OnSecondaryContainer : root.textMuted
                            }

                            Text {
                                text: saveModChip.modelData.name
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: saveModChip.isChecked ? Font.DemiBold : Font.Medium
                                color: saveModChip.isChecked ? Colors.m3OnSecondaryContainer : root.textColor
                            }
                        }

                        HoverHandler { id: saveModH }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var cur = presetsTabCol.selectedModulesToSave.slice();
                                var idx = cur.indexOf(saveModChip.modelData.id);
                                if (idx !== -1) cur.splice(idx, 1);
                                else cur.push(saveModChip.modelData.id);
                                presetsTabCol.selectedModulesToSave = cur;
                            }
                        }
                    }
                }
            }
        }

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
                        color: newPresetNameInput.activeFocus ? root.color1 : root.textMuted
                    }

                    TextInput {
                        id: newPresetNameInput
                        Layout.fillWidth: true
                        text: presetsTabCol.newPresetName
                        onTextChanged: presetsTabCol.newPresetName = text
                        color: root.textBright
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        selectByMouse: true
                        verticalAlignment: TextInput.AlignVCenter
                        onAccepted: confirmSavePresetBtn.clicked()

                        Text {
                            anchors.fill: parent
                            text: qsTr("Enter a profile name (e.g. Work Setup, Dual Monitor Backup)...")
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
                id: confirmSavePresetBtn
                text: qsTr("Save Snapshot")
                icon: "save"
                variant: "primary"
                disabled: presetsTabCol.selectedModulesToSave.length === 0
                onClicked: {
                    if (presetsTabCol.selectedModulesToSave.length === 0) return;
                    var nameToSave = presetsTabCol.newPresetName.trim();
                    if (!nameToSave)
                        nameToSave = qsTr("Profile ") + Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm");
                    PresetService.saveCurrentPreset(nameToSave, presetsTabCol.selectedModulesToSave);
                }
            }
        }
    }

    // Empty State
    SettingCard {
        visible: presetsTabCol.filteredPresets.length === 0
        implicitHeight: 190

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Item { Layout.fillHeight: true }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "inventory_2"
                font.pixelSize: 42
                font.family: "Material Symbols Rounded"
                color: root.textMuted
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: (PresetService.presets && PresetService.presets.length > 0)
                    ? qsTr("No presets found matching '%1'").arg(presetsTabCol.searchQuery)
                    : qsTr("No configuration snapshots saved yet")
                font.family: "Google Sans"
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: root.textBright
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: (PresetService.presets && PresetService.presets.length > 0)
                    ? qsTr("Try clearing your search filter")
                    : qsTr("Click '+ Save Preset' to back up your full Asura configuration, or Import an existing snapshot")
                font.family: "Google Sans"
                font.pixelSize: 11
                color: root.textMuted
            }

            Item { Layout.fillHeight: true }
        }
    }

    // Clean Horizontal List of Full Snapshot Cards (M3 surfaceContainer, zero 1px borders)
    ColumnLayout {
        visible: presetsTabCol.filteredPresets.length > 0
        Layout.fillWidth: true
        spacing: 10

        Repeater {
            model: presetsTabCol.filteredPresets

            delegate: Rectangle {
                id: presetRowCard
                required property var modelData
                required property int index

                readonly property bool isConfirmingThis: presetsTabCol.confirmingActionId === modelData.id
                readonly property var includedModules: presetsTabCol.normalizedPresetModules(modelData)
                readonly property bool hasThumbnail: !!(modelData.wallpaperCopyPath && String(modelData.wallpaperCopyPath).length > 0)

                Layout.fillWidth: true
                implicitHeight: rowCardCol.implicitHeight + 32
                radius: Config.m3CardRadius
                color: presetRowH.hovered
                    ? Qt.alpha(Colors.m3SurfaceContainerHigh, Math.min(1.0, Config.effectiveGeneralOpacity + 0.08))
                    : Qt.alpha(Colors.m3SurfaceContainer, Math.min(1.0, Config.effectiveGeneralOpacity + 0.05))
                clip: true

                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                HoverHandler { id: presetRowH }

                ColumnLayout {
                    id: rowCardCol
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 16
                    spacing: 12

                    // Main horizontal profile row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14

                        // Discrete mini-thumbnail or tonal icon badge (real rounded clipping via OpacityMask, respects global curvature)
                        Rectangle {
                            id: miniThumbContainer
                            readonly property int thumbRadius: Math.min(10, Config.m3ItemRadius)

                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: 64
                            implicitHeight: 46
                            radius: thumbRadius
                            color: Colors.m3IconContainer
                            clip: true

                            Image {
                                id: miniThumb
                                anchors.fill: parent
                                visible: false
                                source: presetRowCard.hasThumbnail ? ("file://" + presetRowCard.modelData.wallpaperCopyPath) : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                                mipmap: true
                                sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
                            }

                            OpacityMask {
                                anchors.fill: miniThumb
                                source: miniThumb
                                visible: presetRowCard.hasThumbnail && miniThumb.status === Image.Ready
                                maskSource: Rectangle {
                                    width: miniThumbContainer.width
                                    height: miniThumbContainer.height
                                    radius: miniThumbContainer.thumbRadius
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !(presetRowCard.hasThumbnail && miniThumb.status === Image.Ready)
                                text: "inventory_2"
                                font.pixelSize: 22
                                font.family: "Material Symbols Rounded"
                                color: root.color1
                            }

                            // Subtle accent dot in bottom-right corner
                            Rectangle {
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 5
                                width: 10
                                height: 10
                                radius: 5
                                color: presetRowCard.modelData.primaryColor || root.color1
                            }
                        }

                        // Name + Timestamp + Module Chips
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: presetRowCard.modelData.name || qsTr("Unnamed Preset")
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    color: root.textBright
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 260
                                }

                                Rectangle {
                                    visible: Boolean(presetRowCard.modelData.builtIn)
                                    implicitHeight: 20
                                    implicitWidth: defaultPresetBadgeRow.implicitWidth + 12
                                    radius: Config.m3PillRadius(implicitHeight)
                                    color: Colors.m3SurfaceContainerHigh

                                    RowLayout {
                                        id: defaultPresetBadgeRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Text {
                                            text: "verified"
                                            font.pixelSize: 11
                                            font.family: "Material Symbols Rounded"
                                            color: root.color1
                                        }

                                        Text {
                                            text: qsTr("Default")
                                            font.family: "Google Sans"
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: root.textBright
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    visible: !Boolean(presetRowCard.modelData.builtIn)
                                    text: presetsTabCol.formatDate(presetRowCard.modelData.updatedAt || presetRowCard.modelData.createdAt)
                                    font.family: "Google Sans"
                                    font.pixelSize: 10
                                    color: root.textMuted
                                }
                            }

                            // Clean single-badge for full snapshots, or individual chips for partial snapshots
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                visible: presetRowCard.includedModules.length === presetsTabCol.allModuleIds.length

                                Rectangle {
                                    implicitHeight: 22
                                    implicitWidth: fullBadgeRow.implicitWidth + 14
                                    radius: Config.m3PillRadius(implicitHeight)
                                    color: Colors.m3SecondaryContainer

                                    RowLayout {
                                        id: fullBadgeRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Text {
                                            text: "verified"
                                            font.pixelSize: 12
                                            font.family: "Material Symbols Rounded"
                                            color: Colors.m3OnSecondaryContainer
                                        }

                                        Text {
                                            text: qsTr("All %1 modules").arg(presetRowCard.includedModules.length)
                                            font.family: "Google Sans"
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                            color: Colors.m3OnSecondaryContainer
                                        }
                                    }
                                }
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: 5
                                visible: presetRowCard.includedModules.length !== presetsTabCol.allModuleIds.length

                                Repeater {
                                    model: presetRowCard.includedModules

                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property var meta: presetsTabCol.moduleMeta(modelData)

                                        visible: meta !== null
                                        implicitHeight: 20
                                        implicitWidth: chipRow.implicitWidth + 10
                                        radius: Config.m3PillRadius(implicitHeight)
                                        color: Colors.m3SurfaceContainerHigh

                                        RowLayout {
                                            id: chipRow
                                            anchors.centerIn: parent
                                            spacing: 4

                                            Text {
                                                text: meta ? meta.icon : ""
                                                font.pixelSize: 11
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
                        }

                        // Right-aligned action buttons: Restore, Update, Export, Delete
                        RowLayout {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 6

                            // Soft tonal Restore button (reserves bright primary for main Save Preset CTA)
                            Rectangle {
                                id: restoreRowBtn
                                implicitWidth: restoreBtnRow.implicitWidth + 22
                                implicitHeight: 34
                                radius: Config.m3PillRadius(implicitHeight)
                                color: restoreBtnH.hovered ? Qt.lighter(Colors.m3SecondaryContainer, 1.12) : Colors.m3SecondaryContainer

                                Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                                HoverHandler { id: restoreBtnH }

                                RowLayout {
                                    id: restoreBtnRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: "restore"
                                        font.pixelSize: 15
                                        font.family: "Material Symbols Rounded"
                                        color: Colors.m3OnSecondaryContainer
                                    }

                                    Text {
                                        text: qsTr("Restore")
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: Colors.m3OnSecondaryContainer
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        presetsTabCol.confirmingActionId = presetRowCard.modelData.id;
                                        presetsTabCol.confirmingActionType = "restore";
                                        presetsTabCol.selectedModulesToRestore = presetRowCard.includedModules.slice();
                                    }
                                }
                            }

                            SettingButton {
                                visible: !Boolean(presetRowCard.modelData.builtIn)
                                text: qsTr("Update")
                                icon: "sync"
                                variant: "secondary"
                                compact: true
                                onClicked: {
                                    presetsTabCol.confirmingActionId = presetRowCard.modelData.id;
                                    presetsTabCol.confirmingActionType = "overwrite";
                                }
                            }

                            SettingButton {
                                icon: "upload"
                                variant: "secondary"
                                compact: true
                                ToolTip.visible: exportBtnH.hovered
                                ToolTip.text: qsTr("Export preset archive")
                                HoverHandler { id: exportBtnH }
                                onClicked: {
                                    var safeName = (presetRowCard.modelData.name || "asura-preset").replace(/[^a-zA-Z0-9_\-]+/g, "_");
                                    presetsTabCol.pendingExportPresetId = presetRowCard.modelData.id;
                                    exportFileProc.command = [
                                        "bash", "-c",
                                        "f=$(zenity --file-selection --save --confirm-overwrite --title='Export Asura Preset' --filename='" + safeName + ".tar.gz' 2>/dev/null); if [ -n \"$f\" ]; then printf '%s' \"$f\"; fi"
                                    ];
                                    exportFileProc.running = false;
                                    exportFileProc.running = true;
                                }
                            }

                            SettingButton {
                                visible: !Boolean(presetRowCard.modelData.builtIn)
                                icon: "delete"
                                variant: "danger"
                                compact: true
                                ToolTip.visible: delBtnH.hovered
                                ToolTip.text: qsTr("Delete preset")
                                HoverHandler { id: delBtnH }
                                onClicked: {
                                    presetsTabCol.confirmingActionId = presetRowCard.modelData.id;
                                    presetsTabCol.confirmingActionType = "delete";
                                }
                            }
                        }
                    }

                    // Inline Confirmation Panel (Restore with module selection / Update / Delete)
                    Rectangle {
                        visible: presetRowCard.isConfirmingThis
                        Layout.fillWidth: true
                        implicitHeight: confirmInnerCol.implicitHeight + 24
                        radius: 14
                        color: Colors.m3SurfaceContainerHigh

                        ColumnLayout {
                            id: confirmInnerCol
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 12
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: presetsTabCol.confirmingActionType === "delete"
                                        ? "warning"
                                        : (presetsTabCol.confirmingActionType === "overwrite" ? "sync" : "restore")
                                    font.pixelSize: 18
                                    font.family: "Material Symbols Rounded"
                                    color: presetsTabCol.confirmingActionType === "delete" ? Colors.cfg.error : root.color1
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            if (presetsTabCol.confirmingActionType === "delete")
                                                return qsTr("Delete preset '%1'?").arg(presetRowCard.modelData.name);
                                            if (presetsTabCol.confirmingActionType === "overwrite")
                                                return qsTr("Update '%1' with your current system configuration?").arg(presetRowCard.modelData.name);
                                            return qsTr("Restore '%1'").arg(presetRowCard.modelData.name);
                                        }
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: presetsTabCol.confirmingActionType === "delete" ? Colors.cfg.error : root.textBright
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            if (presetsTabCol.confirmingActionType === "delete")
                                                return qsTr("This permanently removes the snapshot file and its archived wallpaper.");
                                            if (presetsTabCol.confirmingActionType === "overwrite")
                                                return qsTr("Replaces the saved snapshot with your current Appearance, Display, Power, Input, Apps, Notifications, and Shortcuts.");
                                            return qsTr("Choose which modules to restore. Selected modules will overwrite your current settings.");
                                        }
                                        font.family: "Google Sans"
                                        font.pixelSize: 10
                                        color: root.textMuted
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }

                            // Selective Restore Checkboxes
                            Flow {
                                visible: presetsTabCol.confirmingActionType === "restore"
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: presetRowCard.includedModules

                                    delegate: Rectangle {
                                        id: restoreModChip
                                        required property var modelData
                                        readonly property var meta: presetsTabCol.moduleMeta(modelData)
                                        readonly property bool isChecked: presetsTabCol.selectedModulesToRestore.indexOf(modelData) !== -1

                                        visible: meta !== null
                                        implicitHeight: 30
                                        implicitWidth: rChipRow.implicitWidth + 20
                                        radius: Config.m3PillRadius(implicitHeight)
                                        color: isChecked ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                                        Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                        RowLayout {
                                            id: rChipRow
                                            anchors.centerIn: parent
                                            spacing: 5

                                            Text {
                                                text: restoreModChip.isChecked ? "check" : (meta ? meta.icon : "")
                                                font.pixelSize: 13
                                                font.family: "Material Symbols Rounded"
                                                color: restoreModChip.isChecked ? Colors.m3OnSecondaryContainer : root.textMuted
                                            }

                                            Text {
                                                text: meta ? meta.name : ""
                                                font.family: "Google Sans"
                                                font.pixelSize: 11
                                                font.weight: restoreModChip.isChecked ? Font.DemiBold : Font.Medium
                                                color: restoreModChip.isChecked ? Colors.m3OnSecondaryContainer : root.textColor
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                var cur = presetsTabCol.selectedModulesToRestore.slice();
                                                var idx = cur.indexOf(restoreModChip.modelData);
                                                if (idx !== -1) cur.splice(idx, 1);
                                                else cur.push(restoreModChip.modelData);
                                                presetsTabCol.selectedModulesToRestore = cur;
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Item { Layout.fillWidth: true }

                                SettingButton {
                                    text: qsTr("Cancel")
                                    variant: "ghost"
                                    compact: true
                                    onClicked: {
                                        presetsTabCol.confirmingActionId = "";
                                        presetsTabCol.confirmingActionType = "";
                                    }
                                }

                                SettingButton {
                                    text: {
                                        if (presetsTabCol.confirmingActionType === "delete") return qsTr("Delete");
                                        if (presetsTabCol.confirmingActionType === "overwrite") return qsTr("Confirm Update");
                                        return (presetsTabCol.selectedModulesToRestore.length === presetRowCard.includedModules.length)
                                            ? qsTr("Restore All")
                                            : qsTr("Restore Selected (%1)").arg(presetsTabCol.selectedModulesToRestore.length);
                                    }
                                    variant: presetsTabCol.confirmingActionType === "delete" ? "danger" : "primary"
                                    compact: true
                                    disabled: presetsTabCol.confirmingActionType === "restore" && presetsTabCol.selectedModulesToRestore.length === 0
                                    onClicked: {
                                        if (presetsTabCol.confirmingActionType === "delete") {
                                            PresetService.deletePreset(presetRowCard.modelData.id);
                                        } else if (presetsTabCol.confirmingActionType === "overwrite") {
                                            PresetService.overwritePreset(presetRowCard.modelData.id, presetRowCard.includedModules);
                                        } else {
                                            PresetService.applyPreset(presetRowCard.modelData.id, presetsTabCol.selectedModulesToRestore);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
