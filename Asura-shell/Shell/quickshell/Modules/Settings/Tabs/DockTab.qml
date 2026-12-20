import "../Components"
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Asura
import qs.Components
import qs.Services

ColumnLayout {
    id: dockTabRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property bool showAddAppPanel: false
    property string appSearchQuery: ""
    property int dragFromIndex: -1
    property int dragHoverIndex: -1

    readonly property bool showLauncherInPreview: Boolean(Config.cfg && Config.cfg.dockShowLauncher === true)
    readonly property string launcherPosInPreview: (Config.cfg && Config.cfg.dockLauncherPosition) ? Config.cfg.dockLauncherPosition : "start"

    readonly property var pinnedList: {
        var ids = Config.cfg ? Config.toArray(Config.cfg.dockPinnedApps) : [];
        var apps = DesktopEntries.applications.values || [];
        var out = [];
        for (var i = 0; i < ids.length; i++) {
            var rawId = String(ids[i] || "").trim();
            if (!rawId)
                continue;
            var norm = rawId.replace(/\.desktop$/i, "").toLowerCase();
            var matched = null;
            for (var j = 0; j < apps.length; j++) {
                var e = apps[j];
                if (!e || !e.id)
                    continue;
                if (String(e.id).replace(/\.desktop$/i, "").toLowerCase() === norm) {
                    matched = e;
                    break;
                }
            }
            out.push({
                "rawId": rawId,
                "name": (matched && matched.name) ? matched.name : ActiveWindowService.getAppFriendlyName(rawId, ""),
                "icon": (matched && matched.icon) ? String(matched.icon) : IconService.getAppIcon(rawId, "")
            });
        }
        return out;
    }

    readonly property var currentlyOpenApps: {
        var q = appSearchQuery.trim().toLowerCase();
        var pinnedIds = Config.cfg ? Config.toArray(Config.cfg.dockPinnedApps) : [];
        var pinnedSet = {};
        for (var p = 0; p < pinnedIds.length; p++) {
            pinnedSet[String(pinnedIds[p] || "").replace(/\.desktop$/i, "").toLowerCase()] = true;
        }

        var combined = [];
        var seen = {};
        var allSources = (DockService.pinnedItems || []).concat(DockService.runningUnpinnedItems || []);
        for (var i = 0; i < allSources.length; i++) {
            var it = allSources[i];
            if (!it || !it.isRunning)
                continue;
            var cleanId = String(it.appId || it.rawPinId || "").replace(/\.desktop$/i, "");
            var key = cleanId.toLowerCase();
            if (!key || seen[key])
                continue;
            seen[key] = true;
            var nm = String(it.name || cleanId);
            if (q && nm.toLowerCase().indexOf(q) === -1 && key.indexOf(q) === -1)
                continue;
            combined.push({
                "id": cleanId,
                "name": nm,
                "icon": it.icon ? String(it.icon) : "",
                "isPinned": Boolean(pinnedSet[key] || it.pinned),
                "windowCount": it.windowCount || 1
            });
        }
        return combined;
    }

    readonly property var installedAppsList: {
        var apps = DesktopEntries.applications.values || [];
        var q = appSearchQuery.trim().toLowerCase();
        var pinnedIds = Config.cfg ? Config.toArray(Config.cfg.dockPinnedApps) : [];
        var pinnedSet = {};
        for (var p = 0; p < pinnedIds.length; p++) {
            pinnedSet[String(pinnedIds[p] || "").replace(/\.desktop$/i, "").toLowerCase()] = true;
        }
        var res = [];
        var seen = {};
        for (var i = 0; i < apps.length; i++) {
            var e = apps[i];
            if (!e || !e.id || !e.name)
                continue;
            var cleanId = String(e.id).replace(/\.desktop$/i, "");
            var key = cleanId.toLowerCase();
            if (seen[key])
                continue;
            seen[key] = true;
            if (q && e.name.toLowerCase().indexOf(q) === -1 && key.indexOf(q) === -1)
                continue;
            res.push({
                "id": cleanId,
                "name": e.name,
                "icon": e.icon ? String(e.icon) : "",
                "isPinned": Boolean(pinnedSet[key])
            });
        }
        res.sort(function(a, b) { return a.name.localeCompare(b.name); });
        return res.slice(0, 60);
    }

    function togglePinFromPicker(appObj) {
        if (!appObj || !appObj.id)
            return;
        if (DockService.isPinned(appObj.id)) {
            DockService.unpinApp(appObj.id);
        } else {
            DockService.pinApp(appObj.id);
        }
    }

    Layout.fillWidth: true
    spacing: 0

    Component.onCompleted: {
        var icons = [];
        var apps = DesktopEntries.applications.values || [];
        for (var i = 0; i < apps.length; i++) {
            if (apps[i] && apps[i].icon)
                icons.push(apps[i].icon);
        }
        if (icons.length > 0)
            GtkThemeService.resolveIcons(icons);
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.rightMargin: 14
        spacing: 20

        // Master Enable Card
        SettingCard {
            SettingToggle {
                icon: "dock_to_bottom"
                title: qsTr("Enable Application Dock")
                hint: qsTr("Displays a GNOME-style floating dock for pinned and open applications")
                checked: Config.dockEnabled
                onToggled: (val) => {
                    Config.cfg.dockEnabled = val;
                    Config.save();
                }
            }
        }

        // Position & Visibility Behavior
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10
            opacity: Config.dockEnabled ? 1.0 : 0.48
            enabled: Config.dockEnabled

            Text {
                text: qsTr("Position & Behavior")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.bold: true
                color: root.textBright
            }

            SettingCard {
                SettingPills {
                    icon: "desktop_windows"
                    title: qsTr("Screen Edge Position")
                    hint: qsTr("Choose which edge of the screen anchors the dock")
                    currentValue: Config.dockPosition
                    model: [
                        { "label": qsTr("Bottom"), "val": "bottom", "icon": "dock_to_bottom" },
                        { "label": qsTr("Top"), "val": "top", "icon": "dock_to_bottom" },
                        { "label": qsTr("Left"), "val": "left", "icon": "dock_to_left" },
                        { "label": qsTr("Right"), "val": "right", "icon": "dock_to_right" }
                    ]
                    onSelected: (val) => {
                        Config.cfg.dockPosition = val;
                        Config.save();
                    }
                }

                SettingDivider {}

                SettingPills {
                    icon: "visibility"
                    title: qsTr("Visibility Mode")
                    hint: qsTr("Smart Dodge hides automatically when windows overlap the dock and returns on edge hover")
                    currentValue: Config.dockVisibilityMode
                    model: [
                        { "label": qsTr("Smart Dodge"), "val": "dodge" },
                        { "label": qsTr("Always Visible"), "val": "always" },
                        { "label": qsTr("Auto-hide"), "val": "autohide" }
                    ]
                    onSelected: (val) => {
                        Config.cfg.dockVisibilityMode = val;
                        Config.save();
                    }
                }

                SettingDivider {}

                SettingPills {
                    icon: "monitor"
                    title: qsTr("Multi-Monitor Display")
                    hint: qsTr("Choose which displays show the application dock")
                    currentValue: Config.dockMonitorMode
                    model: [
                        { "label": qsTr("Primary"), "val": "primary" },
                        { "label": qsTr("Focused"), "val": "focused" },
                        { "label": qsTr("All Monitors"), "val": "all" }
                    ]
                    onSelected: (val) => {
                        Config.cfg.dockMonitorMode = val;
                        Config.save();
                    }
                }
            }
        }

        // Launcher & Running Apps
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10
            opacity: Config.dockEnabled ? 1.0 : 0.48
            enabled: Config.dockEnabled

            Text {
                text: qsTr("Launcher & Running Apps")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.bold: true
                color: root.textBright
            }

            SettingCard {
                SettingToggle {
                    icon: "apps"
                    title: qsTr("Show App Launcher Button")
                    hint: qsTr("Adds an icon on the dock to open the Application Launcher")
                    checked: Boolean(Config.cfg && Config.cfg.dockShowLauncher === true)
                    onToggled: (val) => {
                        Config.cfg.dockShowLauncher = val;
                        Config.save();
                    }
                }

                SettingDivider {
                    visible: Boolean(Config.cfg && Config.cfg.dockShowLauncher === true)
                }

                SettingPills {
                    visible: Boolean(Config.cfg && Config.cfg.dockShowLauncher === true)
                    icon: "swap_horiz"
                    title: qsTr("Launcher Button Position")
                    hint: qsTr("Place the Applications button at the start or end of the dock")
                    currentValue: (Config.cfg && Config.cfg.dockLauncherPosition) ? Config.cfg.dockLauncherPosition : "start"
                    model: [
                        { "label": qsTr("Start"), "val": "start" },
                        { "label": qsTr("End"), "val": "end" }
                    ]
                    onSelected: (val) => {
                        Config.cfg.dockLauncherPosition = val;
                        Config.save();
                    }
                }

                SettingDivider {}

                SettingToggle {
                    icon: "open_in_browser"
                    title: qsTr("Show Open Unpinned Apps")
                    hint: qsTr("Temporarily displays running apps that are not pinned after a subtle separator")
                    checked: !Config.cfg || Config.cfg.dockShowRunningUnpinned !== false
                    onToggled: (val) => {
                        Config.cfg.dockShowRunningUnpinned = val;
                        Config.save();
                    }
                }
            }
        }

        // Pinned Applications — Interactive Horizontal Dock Capsule
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10
            opacity: Config.dockEnabled ? 1.0 : 0.48
            enabled: Config.dockEnabled

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: qsTr("Pinned Applications")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: root.textBright
                }

                Rectangle {
                    implicitHeight: 20
                    implicitWidth: pinCountLbl.implicitWidth + 12
                    radius: Config.m3PillRadius(implicitHeight)
                    color: Colors.m3SurfaceContainerHigh

                    Text {
                        id: pinCountLbl
                        anchors.centerIn: parent
                        text: dockTabRoot.pinnedList.length.toString()
                        font.family: "Google Sans"
                        font.pixelSize: 10
                        font.bold: true
                        color: root.textMuted
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: qsTr("Drag tiles to reorder • Hover to remove")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: root.textMuted
                }
            }

            SettingCard {
                spacing: 12

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 112

                    Flickable {
                        id: capsuleFlick
                        anchors.centerIn: parent
                        width: Math.min(parent.width, previewCapsule.implicitWidth)
                        height: previewCapsule.implicitHeight
                        contentWidth: previewCapsule.implicitWidth
                        contentHeight: previewCapsule.implicitHeight
                        clip: true
                        interactive: contentWidth > width
                        boundsBehavior: Flickable.StopAtBounds

                        Rectangle {
                            id: previewCapsule
                            implicitWidth: previewCapsuleRow.implicitWidth + 24
                            implicitHeight: 96
                            width: implicitWidth
                            height: implicitHeight
                            radius: Math.min(22, Config.effectiveDockRadius)
                            color: Colors.m3SurfaceContainerHigh

                            Row {
                                id: previewCapsuleRow
                                anchors.centerIn: parent
                                spacing: 8

                                // Launcher Preview Tile (Start)
                                Rectangle {
                                    visible: dockTabRoot.showLauncherInPreview && dockTabRoot.launcherPosInPreview === "start"
                                    width: 68
                                    height: 76
                                    radius: Config.m3ItemRadius
                                    color: Colors.m3SecondaryContainer

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: parent.width - 8
                                        spacing: 6

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: "apps"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 28
                                            color: Colors.m3OnSecondaryContainer
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: qsTr("Apps")
                                            font.family: "Google Sans"
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                            color: Colors.m3OnSecondaryContainer
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                // Divider after Start Launcher
                                Rectangle {
                                    visible: dockTabRoot.showLauncherInPreview && dockTabRoot.launcherPosInPreview === "start"
                                    width: 2
                                    height: 44
                                    anchors.verticalCenter: parent.verticalCenter
                                    radius: 1
                                    color: Qt.alpha(root.textBright, 0.14)
                                }

                                // Pinned App Tiles Container (supports horizontal drag & drop)
                                Row {
                                    id: pinnedTilesRow
                                    spacing: 8

                                    Repeater {
                                        model: dockTabRoot.pinnedList

                                        delegate: Item {
                                            id: pinTileWrap
                                            required property var modelData
                                            required property int index

                                            readonly property bool isBeingDragged: dockTabRoot.dragFromIndex === index
                                            readonly property bool showDropBefore: dockTabRoot.dragFromIndex !== -1
                                                && dockTabRoot.dragHoverIndex === index
                                                && dockTabRoot.dragFromIndex !== index
                                            readonly property bool showDropAfter: dockTabRoot.dragFromIndex !== -1
                                                && index === dockTabRoot.pinnedList.length - 1
                                                && dockTabRoot.dragHoverIndex === dockTabRoot.pinnedList.length

                                            width: 72
                                            height: 76

                                            Rectangle {
                                                visible: pinTileWrap.showDropBefore
                                                anchors.left: parent.left
                                                anchors.leftMargin: -5
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 3
                                                height: 52
                                                radius: 2
                                                color: Colors.cfg.primary
                                                z: 25
                                            }

                                            Rectangle {
                                                visible: pinTileWrap.showDropAfter
                                                anchors.right: parent.right
                                                anchors.rightMargin: -5
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 3
                                                height: 52
                                                radius: 2
                                                color: Colors.cfg.primary
                                                z: 25
                                            }

                                            Rectangle {
                                                id: pinTileCard
                                                anchors.fill: parent
                                                radius: Config.m3ItemRadius
                                                color: pinTileWrap.isBeingDragged
                                                    ? Colors.m3SecondaryContainer
                                                    : (tileHover.hovered ? Qt.lighter(Colors.m3SurfaceContainer, 1.12) : Colors.m3SurfaceContainer)
                                                opacity: pinTileWrap.isBeingDragged ? 0.65 : 1.0
                                                scale: pinTileWrap.isBeingDragged ? 0.96 : 1.0

                                                Behavior on color { ColorAnimation { duration: 130 } }
                                                Behavior on opacity { NumberAnimation { duration: 130 } }
                                                Behavior on scale { NumberAnimation { duration: 130 } }

                                                HoverHandler { id: tileHover }

                                                MouseArea {
                                                    id: tileDragMa
                                                    anchors.fill: parent
                                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                                    preventStealing: true

                                                    onPressed: {
                                                        dockTabRoot.dragFromIndex = pinTileWrap.index;
                                                        dockTabRoot.dragHoverIndex = pinTileWrap.index;
                                                    }

                                                    onPositionChanged: (mouse) => {
                                                        if (dockTabRoot.dragFromIndex === -1)
                                                            return;
                                                        var pt = tileDragMa.mapToItem(pinnedTilesRow, mouse.x, mouse.y);
                                                        var pitch = 80;
                                                        var target = Math.floor((pt.x + pitch * 0.35) / pitch);
                                                        target = Math.max(0, Math.min(dockTabRoot.pinnedList.length, target));
                                                        dockTabRoot.dragHoverIndex = target;
                                                    }

                                                    onReleased: {
                                                        var fromIdx = dockTabRoot.dragFromIndex;
                                                        var toIdx = dockTabRoot.dragHoverIndex;
                                                        dockTabRoot.dragFromIndex = -1;
                                                        dockTabRoot.dragHoverIndex = -1;
                                                        if (fromIdx !== -1 && toIdx !== -1) {
                                                            var clamped = toIdx > fromIdx ? (toIdx - 1) : toIdx;
                                                            clamped = Math.max(0, Math.min(dockTabRoot.pinnedList.length - 1, clamped));
                                                            if (clamped !== fromIdx) {
                                                                DockService.movePinnedApp(fromIdx, clamped);
                                                            }
                                                        }
                                                    }

                                                    onCanceled: {
                                                        dockTabRoot.dragFromIndex = -1;
                                                        dockTabRoot.dragHoverIndex = -1;
                                                    }
                                                }

                                                ColumnLayout {
                                                    anchors.centerIn: parent
                                                    width: parent.width - 10
                                                    spacing: 6

                                                    Image {
                                                        Layout.alignment: Qt.AlignHCenter
                                                        Layout.preferredWidth: 32
                                                        Layout.preferredHeight: 32
                                                        source: pinTileWrap.modelData.icon
                                                            ? IconService.resolveLauncherIcon(pinTileWrap.modelData.icon)
                                                            : ""
                                                        sourceSize.width: 64
                                                        sourceSize.height: 64
                                                        fillMode: Image.PreserveAspectFit
                                                        smooth: true
                                                        mipmap: true
                                                        asynchronous: true
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        horizontalAlignment: Text.AlignHCenter
                                                        text: pinTileWrap.modelData.name
                                                        font.family: "Google Sans"
                                                        font.pixelSize: 10
                                                        font.weight: Font.Medium
                                                        color: pinTileWrap.isBeingDragged ? Colors.m3OnSecondaryContainer : root.textBright
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                // Hover circular × button (top-right)
                                                Rectangle {
                                                    id: hoverUnpinBtn
                                                    visible: (tileHover.hovered || unpinBtnH.hovered) && dockTabRoot.dragFromIndex === -1
                                                    anchors.top: parent.top
                                                    anchors.right: parent.right
                                                    anchors.topMargin: -4
                                                    anchors.rightMargin: -4
                                                    width: 20
                                                    height: 20
                                                    radius: 10
                                                    z: 10
                                                    color: unpinBtnH.hovered
                                                        ? (Colors.cfg.error || "#ff5555")
                                                        : Qt.alpha(Colors.m3SurfaceContainerLow, 0.94)

                                                    Behavior on color { ColorAnimation { duration: 110 } }
                                                    HoverHandler { id: unpinBtnH }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "close"
                                                        font.family: "Material Symbols Rounded"
                                                        font.pixelSize: 13
                                                        color: unpinBtnH.hovered ? "#ffffff" : Colors.cfg.textBright
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: DockService.unpinApp(pinTileWrap.modelData.rawId)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Integrated Tonal "+" Add App Button inside capsule
                                Rectangle {
                                    id: addTileBtn
                                    width: 64
                                    height: 76
                                    radius: Config.m3ItemRadius
                                    color: (dockTabRoot.showAddAppPanel || addTileH.hovered)
                                        ? Colors.m3SecondaryContainer
                                        : Colors.m3SurfaceContainer

                                    Behavior on color { ColorAnimation { duration: 130 } }
                                    HoverHandler { id: addTileH }

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            implicitWidth: 32
                                            implicitHeight: 32
                                            radius: Config.m3PillRadius(width)
                                            color: (dockTabRoot.showAddAppPanel || addTileH.hovered)
                                                ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16)
                                                : Colors.m3SurfaceContainerHigh

                                            Text {
                                                anchors.centerIn: parent
                                                text: dockTabRoot.showAddAppPanel ? "close" : "add"
                                                font.family: "Material Symbols Rounded"
                                                font.pixelSize: 18
                                                color: (dockTabRoot.showAddAppPanel || addTileH.hovered)
                                                    ? Colors.m3OnSecondaryContainer
                                                    : root.color1
                                            }
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: dockTabRoot.showAddAppPanel ? qsTr("Done") : qsTr("Add")
                                            font.family: "Google Sans"
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                            color: (dockTabRoot.showAddAppPanel || addTileH.hovered)
                                                ? Colors.m3OnSecondaryContainer
                                                : root.textMuted
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            dockTabRoot.showAddAppPanel = !dockTabRoot.showAddAppPanel;
                                            if (dockTabRoot.showAddAppPanel) {
                                                dockTabRoot.appSearchQuery = "";
                                                addAppSearchInput.forceActiveFocus();
                                            }
                                        }
                                    }
                                }

                                // Divider before End Launcher
                                Rectangle {
                                    visible: dockTabRoot.showLauncherInPreview && dockTabRoot.launcherPosInPreview === "end"
                                    width: 2
                                    height: 44
                                    anchors.verticalCenter: parent.verticalCenter
                                    radius: 1
                                    color: Qt.alpha(root.textBright, 0.14)
                                }

                                // Launcher Preview Tile (End)
                                Rectangle {
                                    visible: dockTabRoot.showLauncherInPreview && dockTabRoot.launcherPosInPreview === "end"
                                    width: 68
                                    height: 76
                                    radius: Config.m3ItemRadius
                                    color: Colors.m3SecondaryContainer

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: parent.width - 8
                                        spacing: 6

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: "apps"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 28
                                            color: Colors.m3OnSecondaryContainer
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: qsTr("Apps")
                                            font.family: "Google Sans"
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                            color: Colors.m3OnSecondaryContainer
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Expandable Multi-Select App Picker ("Currently Open" + "Installed Applications")
            SettingCard {
                visible: dockTabRoot.showAddAppPanel
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: Config.m3PillRadius(implicitHeight)
                        color: Colors.m3SurfaceContainerHigh

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: "search"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 17
                                color: addAppSearchInput.activeFocus ? root.color1 : root.textMuted
                            }

                            TextInput {
                                id: addAppSearchInput
                                Layout.fillWidth: true
                                text: dockTabRoot.appSearchQuery
                                onTextChanged: dockTabRoot.appSearchQuery = text
                                color: root.textBright
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                selectByMouse: true
                                verticalAlignment: TextInput.AlignVCenter

                                Text {
                                    anchors.fill: parent
                                    text: qsTr("Search applications...")
                                    color: root.textMuted
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    verticalAlignment: TextInput.AlignVCenter
                                    visible: !parent.text
                                }
                            }

                            Rectangle {
                                visible: dockTabRoot.appSearchQuery !== ""
                                implicitWidth: 22
                                implicitHeight: 22
                                radius: Config.m3PillRadius(width)
                                color: clearAppSearchH.hovered ? Colors.m3SecondaryContainer : "transparent"

                                HoverHandler { id: clearAppSearchH }

                                Text {
                                    anchors.centerIn: parent
                                    text: "close"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 14
                                    color: clearAppSearchH.hovered ? Colors.m3OnSecondaryContainer : root.textMuted
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: dockTabRoot.appSearchQuery = ""
                                }
                            }
                        }
                    }

                    SettingButton {
                        text: qsTr("Done")
                        icon: "check"
                        variant: "secondary"
                        compact: true
                        onClicked: dockTabRoot.showAddAppPanel = false
                    }
                }

                // Section 1: Currently Open
                ColumnLayout {
                    visible: dockTabRoot.currentlyOpenApps.length > 0
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        spacing: 6

                        Text {
                            text: "radio_button_checked"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: root.color1
                        }

                        Text {
                            text: qsTr("Currently Open")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.bold: true
                            color: root.textBright
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: dockTabRoot.currentlyOpenApps

                            delegate: Rectangle {
                                id: openPickCard
                                required property var modelData
                                readonly property bool checked: Boolean(modelData.isPinned)

                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: 46
                                radius: Config.m3ItemRadius
                                color: checked
                                    ? Colors.m3SecondaryContainer
                                    : (openPickH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.08) : Colors.m3SurfaceContainerHigh)

                                Behavior on color { ColorAnimation { duration: 120 } }
                                HoverHandler { id: openPickH }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Image {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        source: openPickCard.modelData.icon
                                            ? IconService.resolveLauncherIcon(openPickCard.modelData.icon)
                                            : ""
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        asynchronous: true
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: openPickCard.modelData.name
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        font.weight: openPickCard.checked ? Font.DemiBold : Font.Normal
                                        color: openPickCard.checked ? Colors.m3OnSecondaryContainer : root.textBright
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: openPickCard.checked ? "check_circle" : "add_circle_outline"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 18
                                        color: openPickCard.checked ? Colors.m3OnSecondaryContainer : root.textMuted
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: dockTabRoot.togglePinFromPicker(openPickCard.modelData)
                                }
                            }
                        }
                    }
                }

                // Section 2: Installed Applications
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        spacing: 6

                        Text {
                            text: "apps"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: root.textMuted
                        }

                        Text {
                            text: qsTr("Installed Applications")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.bold: true
                            color: root.textBright
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: dockTabRoot.installedAppsList

                            delegate: Rectangle {
                                id: pickAppCard
                                required property var modelData
                                readonly property bool checked: Boolean(modelData.isPinned)

                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: 46
                                radius: Config.m3ItemRadius
                                color: checked
                                    ? Colors.m3SecondaryContainer
                                    : (pickAppH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.08) : Colors.m3SurfaceContainerHigh)

                                Behavior on color { ColorAnimation { duration: 120 } }
                                HoverHandler { id: pickAppH }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Image {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        source: pickAppCard.modelData.icon
                                            ? IconService.resolveLauncherIcon(pickAppCard.modelData.icon)
                                            : ""
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        asynchronous: true
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: pickAppCard.modelData.name
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        font.weight: pickAppCard.checked ? Font.DemiBold : Font.Normal
                                        color: pickAppCard.checked ? Colors.m3OnSecondaryContainer : root.textBright
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: pickAppCard.checked ? "check_circle" : "add_circle_outline"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 18
                                        color: pickAppCard.checked ? Colors.m3OnSecondaryContainer : root.textMuted
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: dockTabRoot.togglePinFromPicker(pickAppCard.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Sizing & Appearance
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10
            opacity: Config.dockEnabled ? 1.0 : 0.48
            enabled: Config.dockEnabled

            Text {
                text: qsTr("Sizing & Appearance")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.bold: true
                color: root.textBright
            }

            SettingCard {
                SettingToggle {
                    icon: "zoom_in"
                    title: qsTr("Icon Magnification")
                    hint: qsTr("Smoothly enlarges dock icons in a wave as the pointer moves across them")
                    checked: Config.dockMagnification
                    onToggled: (val) => {
                        Config.cfg.dockMagnification = val;
                        Config.save();
                    }
                }

                SettingDivider {}

                SettingSlider {
                    title: qsTr("Icon Size")
                    from: 32
                    to: 64
                    stepSize: 2
                    unit: "px"
                    value: (Config.cfg && Config.cfg.dockIconSize) ? Config.cfg.dockIconSize : 44
                    showReset: true
                    resetValue: 44
                    onValueModified: (val) => {
                        Config.cfg.dockIconSize = Math.round(val);
                        Config.saveDebounced(100);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.dockIconSize = Math.round(val);
                        Config.save();
                    }
                }

                SettingDivider {}

                SettingSlider {
                    title: qsTr("Icon Spacing")
                    from: 4
                    to: 16
                    stepSize: 1
                    unit: "px"
                    value: (Config.cfg && Config.cfg.dockSpacing !== undefined) ? Config.cfg.dockSpacing : 8
                    showReset: true
                    resetValue: 8
                    onValueModified: (val) => {
                        Config.cfg.dockSpacing = Math.round(val);
                        Config.saveDebounced(100);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.dockSpacing = Math.round(val);
                        Config.save();
                    }
                }

                SettingDivider {}

                SettingSlider {
                    title: qsTr("Edge Distance")
                    from: 0
                    to: 24
                    stepSize: 1
                    unit: "px"
                    value: (Config.cfg && Config.cfg.dockEdgeMargin !== undefined) ? Config.cfg.dockEdgeMargin : 10
                    showReset: true
                    resetValue: 10
                    onValueModified: (val) => {
                        Config.cfg.dockEdgeMargin = Math.round(val);
                        Config.saveDebounced(100);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.dockEdgeMargin = Math.round(val);
                        Config.save();
                    }
                }

                SettingDivider {}

                SettingToggle {
                    icon: "opacity"
                    title: qsTr("Follow General Transparency")
                    hint: qsTr("Automatically matches the global surface transparency setting")
                    checked: !Config.cfg || Config.cfg.dockFollowsGeneralOpacity !== false
                    onToggled: (val) => {
                        Config.cfg.dockFollowsGeneralOpacity = val;
                        Config.save();
                    }
                }

                SettingSlider {
                    visible: Config.cfg && Config.cfg.dockFollowsGeneralOpacity === false
                    title: qsTr("Dock Opacity")
                    from: 0.35
                    to: 1.0
                    stepSize: 0.05
                    value: (Config.cfg && Config.cfg.dockOpacity !== undefined) ? Config.cfg.dockOpacity : 0.9
                    customValueText: Math.round(((Config.cfg && Config.cfg.dockOpacity !== undefined) ? Config.cfg.dockOpacity : 0.9) * 100) + "%"
                    showReset: true
                    resetValue: 0.9
                    onValueModified: (val) => {
                        Config.cfg.dockOpacity = Math.round(val * 100) / 100;
                        Config.saveDebounced(100);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.dockOpacity = Math.round(val * 100) / 100;
                        Config.save();
                    }
                }

                SettingDivider {}

                SettingToggle {
                    icon: "rounded_corner"
                    title: qsTr("Follow General Curvature")
                    hint: qsTr("Automatically matches the global corner roundness setting")
                    checked: !Config.cfg || Config.cfg.dockFollowsGeneralRadius !== false
                    onToggled: (val) => {
                        Config.cfg.dockFollowsGeneralRadius = val;
                        Config.save();
                    }
                }

                SettingSlider {
                    visible: Config.cfg && Config.cfg.dockFollowsGeneralRadius === false
                    title: qsTr("Dock Corner Curvature")
                    from: 0
                    to: 36
                    stepSize: 1
                    unit: "px"
                    value: (Config.cfg && Config.cfg.dockRadius !== undefined) ? Config.cfg.dockRadius : 22
                    showReset: true
                    resetValue: 22
                    onValueModified: (val) => {
                        Config.cfg.dockRadius = Math.round(val);
                        Config.saveDebounced(100);
                    }
                    onValueCommitted: (val) => {
                        Config.cfg.dockRadius = Math.round(val);
                        Config.save();
                    }
                }
            }
        }
    }
}
