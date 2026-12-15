import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Services
import "../Components"

ColumnLayout {
    id: defaultAppsTabCol

    required property var settingsRoot
    readonly property var root: settingsRoot
    Layout.fillWidth: true
    spacing: 18

    property string activeSubSection: "defaults"
    property string statusMessage: ""
    property string activeLaunchKey: ""
    property var activePickerCategory: null

    readonly property var categoryGroups: [
        { "id": "system", "title": qsTr("System & Core") },
        { "id": "productivity", "title": qsTr("Productivity & Files") },
        { "id": "media", "title": qsTr("Media") }
    ]

    function categoriesForGroup(groupId) {
        var list = DefaultAppsService.categories || [];
        var res = [];
        for (var i = 0; i < list.length; i++) {
            if ((list[i].group || "system") === groupId) {
                res.push(list[i]);
            }
        }
        return res;
    }

    function openAppPicker(cat) {
        activePickerCategory = cat;
    }

    function closeAppPicker() {
        activePickerCategory = null;
    }

    function iconUrl(iconName) {
        if (!iconName) return "";
        if (iconName.indexOf("/") === 0) return "file://" + iconName;
        return "image://icon/" + iconName;
    }

    function getSelectedAppInfo(cat) {
        if (!cat) return { name: qsTr("Not configured"), icon: "", cmd: "" };
        var cur = (DefaultAppsService.currentApps && DefaultAppsService.currentApps[cat.key] !== undefined)
            ? DefaultAppsService.currentApps[cat.key]
            : (cat.current || "");
        cur = String(cur).trim();
        if (!cur) {
            return { name: qsTr("Not configured"), icon: "", cmd: "" };
        }

        var curLower = cur.toLowerCase();
        var curTokens = curLower.split(/\s+/);
        var curBase = (curTokens.length >= 3 && curTokens[1] === "-e" ? curTokens[curTokens.length - 1] : curTokens[0]).split("/").pop();

        if (cat.options && cat.options.length > 0) {
            for (var i = 0; i < cat.options.length; i++) {
                var opt = cat.options[i];
                var optCmd = String(opt.cmd || "").trim().toLowerCase();
                var optTokens = optCmd.split(/\s+/);
                var optBase = (optTokens.length >= 3 && optTokens[1] === "-e" ? optTokens[optTokens.length - 1] : optTokens[0]).split("/").pop();
                if (curLower === optCmd || curBase === optBase) {
                    return {
                        name: opt.name || optBase,
                        icon: opt.icon || "",
                        cmd: opt.cmd || cur
                    };
                }
            }
        }

        if (cat.current && String(cat.current).trim().toLowerCase() === curLower && cat.currentName) {
            return {
                name: cat.currentName,
                icon: cat.currentIcon || "",
                cmd: cur
            };
        }

        var formatted = curBase.charAt(0).toUpperCase() + curBase.slice(1);
        return {
            name: formatted,
            icon: "",
            cmd: cur
        };
    }

    onVisibleChanged: {
        if (visible) {
            DefaultAppsService.loadSettings();
        } else {
            closeAppPicker();
        }
    }

    Timer {
        id: statusClearTimer
        interval: 3500
        repeat: false
        onTriggered: defaultAppsTabCol.statusMessage = ""
    }

    Connections {
        target: DefaultAppsService
        function onSettingsApplied() {
            defaultAppsTabCol.statusMessage = qsTr("Default applications saved and updated!");
            statusClearTimer.restart();
        }
    }

    // Clean Main Header
    SettingSectionHeader {
        title: qsTr("Applications")
        description: qsTr("Configure default system applications and manage hidden launcher apps")
        icon: "apps"
    }

    // Compact left-aligned M3 Segmented Control (2 focused tabs)
    Rectangle {
        Layout.alignment: Qt.AlignLeft
        implicitWidth: appsTabSegRow.implicitWidth + 8
        implicitHeight: 40
        radius: Config.m3PillRadius(implicitHeight)
        color: Colors.m3SurfaceContainer

        RowLayout {
            id: appsTabSegRow
            anchors.fill: parent
            anchors.margins: 4
            spacing: 4

            Repeater {
                model: [
                    { "id": "defaults", "label": qsTr("Default Applications"), "icon": "apps" },
                    { "id": "hidden", "label": qsTr("Hidden Applications"), "icon": "visibility_off" }
                ]

                Rectangle {
                    id: appsSubPill
                    required property var modelData
                    readonly property bool isSelected: defaultAppsTabCol.activeSubSection === modelData.id
                    readonly property int hiddenCount: (root.launcherHiddenAppsList) ? root.launcherHiddenAppsList.length : 0

                    implicitWidth: appsSubPillRow.implicitWidth + 24
                    Layout.fillHeight: true
                    radius: Config.m3PillRadius(height)
                    color: isSelected
                        ? Colors.m3SecondaryContainer
                        : (appsSubPillH.hovered ? Colors.m3SurfaceContainerHigh : "transparent")

                    Behavior on color {
                        ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
                    }

                    RowLayout {
                        id: appsSubPillRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: appsSubPill.modelData.icon
                            font.pixelSize: 15
                            font.family: "Material Symbols Rounded"
                            color: appsSubPill.isSelected ? Colors.m3OnSecondaryContainer : root.textMuted
                        }

                        Text {
                            text: appsSubPill.modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: appsSubPill.isSelected ? Font.DemiBold : Font.Medium
                            color: appsSubPill.isSelected ? Colors.m3OnSecondaryContainer : root.textColor
                        }

                        Rectangle {
                            visible: appsSubPill.modelData.id === "hidden" && appsSubPill.hiddenCount > 0
                            implicitWidth: tabBadgeText.implicitWidth + 10
                            implicitHeight: 18
                            radius: 9
                            color: appsSubPill.isSelected
                                ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16)
                                : Colors.m3SurfaceContainerHigh

                            Text {
                                id: tabBadgeText
                                anchors.centerIn: parent
                                text: appsSubPill.hiddenCount.toString()
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                font.bold: true
                                color: appsSubPill.isSelected ? Colors.m3OnSecondaryContainer : root.textMuted
                            }
                        }
                    }

                    HoverHandler { id: appsSubPillH }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: defaultAppsTabCol.activeSubSection = appsSubPill.modelData.id
                    }
                }
            }
        }
    }

    // Status notification banner
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 38
        radius: 12
        visible: defaultAppsTabCol.statusMessage !== ""
        color: Colors.m3SecondaryContainer

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 12
            spacing: 8

            Text {
                text: "check_circle"
                font.pixelSize: 18
                font.family: "Material Symbols Rounded"
                color: Colors.m3OnSecondaryContainer
            }

            Text {
                Layout.fillWidth: true
                text: defaultAppsTabCol.statusMessage
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.Medium
                color: Colors.m3OnSecondaryContainer
                elide: Text.ElideRight
            }

            Text {
                text: "close"
                font.pixelSize: 15
                font.family: "Material Symbols Rounded"
                color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.75)

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: defaultAppsTabCol.statusMessage = ""
                }
            }
        }
    }

    // =========================================================================
    // TAB 1: DEFAULT APPLICATIONS (3 M3 Segmented Groups)
    // =========================================================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 16
        visible: defaultAppsTabCol.activeSubSection === "defaults"

        Repeater {
            model: defaultAppsTabCol.categoryGroups

            delegate: ColumnLayout {
                id: groupBlock
                required property var modelData
                readonly property var groupCategories: {
                    var _ = DefaultAppsService.categories;
                    return defaultAppsTabCol.categoriesForGroup(modelData.id);
                }

                Layout.fillWidth: true
                spacing: 8
                visible: groupCategories.length > 0

                Text {
                    text: groupBlock.modelData.title
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: root.textMuted
                    Layout.leftMargin: 4
                }

                SettingCard {
                    margins: 12
                    spacing: 4

                    Repeater {
                        model: groupBlock.groupCategories

                        delegate: Rectangle {
                            id: categoryRow

                            required property var modelData
                            required property int index

                            readonly property var selApp: {
                                var _ = DefaultAppsService.currentApps;
                                return defaultAppsTabCol.getSelectedAppInfo(modelData);
                            }
                            readonly property bool hasSelection: selApp.cmd !== ""

                            Layout.fillWidth: true
                            implicitHeight: 56
                            radius: 14
                            color: rowHover.hovered ? Colors.m3SurfaceContainerHigh : "transparent"

                            Behavior on color {
                                ColorAnimation { duration: 130; easing.type: Easing.OutCubic }
                            }

                            HoverHandler { id: rowHover }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 12

                                // Category icon + title/keybind (strict fixed width for razor-sharp vertical alignment)
                                RowLayout {
                                    Layout.minimumWidth: 240
                                    Layout.preferredWidth: 240
                                    Layout.maximumWidth: 240
                                    Layout.fillWidth: false
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 12

                                    Rectangle {
                                        implicitWidth: 36
                                        implicitHeight: 36
                                        radius: 18
                                        color: Colors.m3IconContainer

                                        Text {
                                            anchors.centerIn: parent
                                            text: categoryRow.modelData.icon || "apps"
                                            font.pixelSize: 18
                                            font.family: "Material Symbols Rounded"
                                            color: root.color1
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: categoryRow.modelData.title
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            color: root.textBright
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: categoryRow.modelData.keybind || ("vars." + categoryRow.modelData.hyprVar)
                                            font.family: "Google Sans"
                                            font.pixelSize: 10
                                            color: root.textMuted
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                // Selected application display
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 10

                                    Rectangle {
                                        implicitWidth: 30
                                        implicitHeight: 30
                                        radius: 9
                                        color: Colors.m3SurfaceContainerHigh

                                        Image {
                                            id: activeAppIconImg
                                            anchors.centerIn: parent
                                            width: 20
                                            height: 20
                                            visible: categoryRow.selApp.icon !== "" && status === Image.Ready
                                            source: defaultAppsTabCol.iconUrl(categoryRow.selApp.icon)
                                            smooth: true
                                            mipmap: true
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !activeAppIconImg.visible
                                            text: categoryRow.hasSelection ? (categoryRow.modelData.icon || "apps") : "remove"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 16
                                            color: categoryRow.hasSelection ? root.color1 : root.textMuted
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: categoryRow.selApp.name
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: categoryRow.hasSelection ? Font.Medium : Font.Normal
                                            color: categoryRow.hasSelection ? root.textColor : root.textMuted
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            visible: categoryRow.hasSelection
                                            text: categoryRow.selApp.cmd
                                            font.family: "Google Sans"
                                            font.pixelSize: 10
                                            color: root.textMuted
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                // Compact tonal Change button (stays clearly distinct when row is hovered)
                                Rectangle {
                                    id: changeAppBtn
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitWidth: changeBtnRow.implicitWidth + 22
                                    implicitHeight: 32
                                    radius: Config.m3PillRadius(implicitHeight)
                                    color: changeBtnH.hovered
                                        ? root.color1
                                        : (rowHover.hovered ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh)

                                    Behavior on color {
                                        ColorAnimation { duration: 130; easing.type: Easing.OutCubic }
                                    }

                                    HoverHandler { id: changeBtnH }

                                    RowLayout {
                                        id: changeBtnRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Text {
                                            text: "edit"
                                            font.pixelSize: 14
                                            font.family: "Material Symbols Rounded"
                                            color: changeBtnH.hovered
                                                ? root.foreground
                                                : (rowHover.hovered ? Colors.m3OnSecondaryContainer : root.textColor)
                                        }

                                        Text {
                                            text: qsTr("Change")
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            color: changeBtnH.hovered
                                                ? root.foreground
                                                : (rowHover.hovered ? Colors.m3OnSecondaryContainer : root.textBright)
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: defaultAppsTabCol.openAppPicker(categoryRow.modelData)
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                z: -1
                                cursorShape: Qt.PointingHandCursor
                                onClicked: defaultAppsTabCol.openAppPicker(categoryRow.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // TAB 2: HIDDEN APPLICATIONS
    // =========================================================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 16
        visible: defaultAppsTabCol.activeSubSection === "hidden"

        // Currently Hidden Chips Card
        SettingCard {
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "visibility_off"
                    font.pixelSize: 18
                    font.family: "Material Symbols Rounded"
                    color: root.color1
                }

                Text {
                    text: qsTr("Currently Hidden")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: root.textBright
                }

                Rectangle {
                    implicitWidth: hiddenSectionBadgeText.implicitWidth + 12
                    implicitHeight: 20
                    radius: 10
                    color: (root.launcherHiddenAppsList && root.launcherHiddenAppsList.length > 0)
                        ? Colors.m3SecondaryContainer
                        : Colors.m3SurfaceContainerHigh

                    Text {
                        id: hiddenSectionBadgeText
                        anchors.centerIn: parent
                        text: (root.launcherHiddenAppsList ? root.launcherHiddenAppsList.length : 0).toString()
                        font.family: "Google Sans"
                        font.pixelSize: 10
                        font.bold: true
                        color: (root.launcherHiddenAppsList && root.launcherHiddenAppsList.length > 0)
                            ? Colors.m3OnSecondaryContainer
                            : root.textMuted
                    }
                }

                Item { Layout.fillWidth: true }

                SettingButton {
                    text: qsTr("Unhide All")
                    icon: "visibility"
                    compact: true
                    variant: "secondary"
                    visible: root.launcherHiddenAppsList && root.launcherHiddenAppsList.length > 0
                    onClicked: root.unhideAllApps()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: !root.launcherHiddenAppsList || root.launcherHiddenAppsList.length === 0

                Text {
                    text: "check_circle"
                    font.pixelSize: 18
                    font.family: "Material Symbols Rounded"
                    color: root.color1
                }

                Text {
                    Layout.fillWidth: true
                    text: qsTr("No applications are currently hidden. All installed apps appear in the launcher.")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: root.textMuted
                    wrapMode: Text.WordWrap
                }
            }

            Flow {
                id: hiddenAppsFlow
                Layout.fillWidth: true
                spacing: 8
                visible: root.launcherHiddenAppsList && root.launcherHiddenAppsList.length > 0

                Repeater {
                    model: root.launcherHiddenAppsList

                    Rectangle {
                        id: hiddenChipItem
                        required property var modelData

                        implicitWidth: hiddenChipRow.implicitWidth + 18
                        implicitHeight: 34
                        radius: Config.m3PillRadius(implicitHeight)
                        color: hiddenChipMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                        Behavior on color {
                            ColorAnimation { duration: 130; easing.type: Easing.OutCubic }
                        }

                        RowLayout {
                            id: hiddenChipRow
                            anchors.centerIn: parent
                            spacing: 7

                            Image {
                                id: hiddenChipIcon
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                visible: hiddenChipItem.modelData.icon && status === Image.Ready
                                source: defaultAppsTabCol.iconUrl(hiddenChipItem.modelData.icon)
                                smooth: true
                                mipmap: true
                            }

                            Text {
                                visible: !hiddenChipIcon.visible
                                text: "apps"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 15
                                color: hiddenChipMa.containsMouse ? Colors.m3OnSecondaryContainer : root.textMuted
                            }

                            Text {
                                text: hiddenChipItem.modelData.name || hiddenChipItem.modelData.id
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: hiddenChipMa.containsMouse ? Colors.m3OnSecondaryContainer : root.textBright
                                elide: Text.ElideRight
                                Layout.maximumWidth: 160
                            }

                            Text {
                                text: "close"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 14
                                color: hiddenChipMa.containsMouse ? Colors.m3OnSecondaryContainer : root.textMuted
                            }
                        }

                        MouseArea {
                            id: hiddenChipMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleAppHidden(hiddenChipItem.modelData.id)
                        }
                    }
                }
            }
        }

        // Installed Applications Search & Visibility Card
        SettingCard {
            spacing: 12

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
                            font.pixelSize: 16
                            color: root.textMuted
                        }

                        TextInput {
                            id: launcherAppSearchInput
                            Layout.fillWidth: true
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            color: root.textBright
                            clip: true
                            selectByMouse: true
                            text: root.launcherAppSearchQuery
                            onTextChanged: root.launcherAppSearchQuery = text

                            Text {
                                text: qsTr("Search applications to hide...")
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                color: root.textMuted
                                visible: launcherAppSearchInput.text === ""
                            }
                        }

                        Rectangle {
                            implicitWidth: 20
                            implicitHeight: 20
                            radius: 10
                            color: clearAppSearchMa.containsMouse ? Colors.m3SurfaceContainer : "transparent"
                            visible: root.launcherAppSearchQuery !== ""

                            Text {
                                anchors.centerIn: parent
                                text: "close"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 14
                                color: root.textMuted
                            }

                            MouseArea {
                                id: clearAppSearchMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.launcherAppSearchQuery = "";
                                    launcherAppSearchInput.text = "";
                                }
                            }
                        }
                    }
                }

                SettingPills {
                    currentValue: root.launcherAppFilter
                    model: [
                        { id: "all", label: qsTr("All") },
                        { id: "hidden", label: qsTr("Hidden") + (root.launcherHiddenAppsList && root.launcherHiddenAppsList.length > 0 ? (" (" + root.launcherHiddenAppsList.length + ")") : "") },
                        { id: "visible", label: qsTr("Visible") }
                    ]
                    onSelected: (val) => root.launcherAppFilter = val
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 380
                radius: 14
                color: Colors.m3SurfaceContainerLow
                clip: true

                ListView {
                    id: launcherAppsListView

                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    maximumFlickVelocity: 4000
                    flickDeceleration: 1500
                    model: root.launcherFilteredApps

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (event) => {
                            var delta = event.angleDelta.y;
                            if (delta === 0) return;
                            var step = (delta / 120) * 80;
                            var maxY = Math.max(0, launcherAppsListView.contentHeight - launcherAppsListView.height);
                            launcherAppsListView.contentY = Math.max(0, Math.min(maxY, launcherAppsListView.contentY - step));
                        }
                    }

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        background: Item {}
                        contentItem: Rectangle {
                            implicitWidth: 4
                            radius: 2
                            color: Qt.alpha(root.textMuted, 0.45)
                        }
                    }

                    delegate: Rectangle {
                        id: appRowDelegate
                        required property var modelData
                        readonly property bool appHidden: {
                            var _rev = root.launcherHiddenRevision;
                            return root.isAppHidden(modelData.id);
                        }

                        width: launcherAppsListView.width
                        height: 48
                        radius: 12
                        color: appRowMa.containsMouse ? Colors.m3SurfaceContainerHigh : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 12
                            spacing: 12

                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: 10
                                color: Colors.m3SurfaceContainerHigh
                                opacity: appHidden ? 0.5 : 1

                                Image {
                                    id: listAppIcon
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 22
                                    visible: modelData.icon && status === Image.Ready
                                    source: defaultAppsTabCol.iconUrl(modelData.icon)
                                    smooth: true
                                    mipmap: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !listAppIcon.visible
                                    text: "apps"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: root.color1
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name || ""
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    font.weight: appHidden ? Font.Normal : Font.Medium
                                    color: appHidden ? root.textMuted : root.textBright
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.genericName || modelData.id || ""
                                    font.family: "Google Sans"
                                    font.pixelSize: 10
                                    color: root.textMuted
                                    opacity: 0.78
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                implicitWidth: toggleBadgeRow.implicitWidth + 16
                                implicitHeight: 26
                                radius: Config.m3PillRadius(implicitHeight)
                                color: appHidden ? Colors.m3SurfaceContainerHigh : Colors.m3SecondaryContainer

                                RowLayout {
                                    id: toggleBadgeRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        text: appHidden ? "visibility_off" : "visibility"
                                        font.pixelSize: 14
                                        font.family: "Material Symbols Rounded"
                                        color: appHidden ? root.textMuted : Colors.m3OnSecondaryContainer
                                    }

                                    Text {
                                        text: appHidden ? qsTr("Hidden") : qsTr("Visible")
                                        font.family: "Google Sans"
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        color: appHidden ? root.textMuted : Colors.m3OnSecondaryContainer
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: appRowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleAppHidden(modelData.id)
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 6
                    visible: launcherAppsListView.count === 0

                    Text {
                        text: "search_off"
                        font.pixelSize: 24
                        font.family: "Material Symbols Rounded"
                        color: root.textMuted
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: qsTr("No applications found")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: root.textMuted
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }
    }
}
