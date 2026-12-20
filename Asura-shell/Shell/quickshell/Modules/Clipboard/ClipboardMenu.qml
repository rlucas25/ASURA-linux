import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Services
import qs.Animations

Item {
    id: root

    implicitWidth: 376
    implicitHeight: 492

    MenuEntrance {
        id: clipEntrance
        active: root.visible
        duration: 280
        startOffsetY: 12
    }

    property color primary: Colors.cfg.primary
    property color secondary: Colors.cfg.secondary
    property bool drawBackground: false
    property color background: Colors.cfg.background
    property color surface: Colors.cfg.surface
    property color surfaceContainer: Colors.cfg.surfaceContainer
    property color on_primary: Colors.cfg.on_primary
    property color text: Colors.cfg.text
    property color textSecondary: Colors.cfg.textSecondary
    property color warning: Colors.cfg.warning
    property color error: Colors.cfg.error

    property alias color1: root.primary
    property alias color2: root.secondary
    property alias foreground: root.on_primary
    property alias textColor: root.text
    property alias textMuted: root.textSecondary

    property string searchQuery: ""
    property int selectedIndex: 0

    signal hideMenu()

    readonly property var allItems: ClipboardService.items || []
    readonly property var filteredItems: {
        var query = root.searchQuery.trim().toLowerCase();
        if (!query || query === "") {
            return root.allItems;
        }
        return root.allItems.filter(function(item) {
            if (item.type === "text") {
                return (item.content || "").toLowerCase().indexOf(query) !== -1;
            } else if (item.type === "image") {
                return (item.size || "").toLowerCase().indexOf(query) !== -1 || query === "image" || query === "img";
            }
            return false;
        });
    }

    onFilteredItemsChanged: {
        if (selectedIndex >= filteredItems.length) {
            selectedIndex = Math.max(0, filteredItems.length - 1);
        }
    }

    function selectAndPaste(index) {
        if (index >= 0 && index < filteredItems.length) {
            var item = filteredItems[index];
            if (item && item.id) {
                ClipboardService.pasteItem(item.id);
                root.hideMenu();
            }
        }
    }

    Timer {
        id: menuRefreshTimer
        interval: 1500
        running: root.visible
        repeat: true
        onTriggered: {
            ClipboardService.refresh();
        }
    }

    focus: true
    Keys.forwardTo: [searchInput]

    Keys.onDownPressed: event => {
        if (filteredItems.length > 0) {
            selectedIndex = (selectedIndex + 1) % filteredItems.length;
            clipList.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
        event.accepted = true;
    }

    Keys.onUpPressed: event => {
        if (filteredItems.length > 0) {
            selectedIndex = (selectedIndex - 1 + filteredItems.length) % filteredItems.length;
            clipList.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
        event.accepted = true;
    }

    Keys.onReturnPressed: event => {
        selectAndPaste(selectedIndex);
        event.accepted = true;
    }

    Keys.onEnterPressed: event => {
        selectAndPaste(selectedIndex);
        event.accepted = true;
    }

    Keys.onEscapePressed: event => {
        root.hideMenu();
        event.accepted = true;
    }

    Rectangle {
        id: surfaceBg
        anchors.fill: parent
        radius: Config.m3ContainerRadius
        color: root.drawBackground ? Qt.alpha(Colors.m3SurfaceContainerLow, Config.effectiveGeneralOpacity) : "transparent"

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12
            opacity: clipEntrance.opacity
            transform: Translate {
                y: clipEntrance.offsetY
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: qsTr("Clipboard")
                    font.family: "Google Sans"
                    font.pixelSize: 18
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Rectangle {
                    implicitHeight: 22
                    implicitWidth: countText.implicitWidth + 14
                    radius: Config.m3PillRadius(height)
                    color: Colors.m3SecondaryContainer

                    Text {
                        id: countText
                        anchors.centerIn: parent
                        text: root.filteredItems.length.toString()
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.bold: true
                        color: Colors.m3OnSecondaryContainer
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    id: clearBtn
                    implicitWidth: clearRow.implicitWidth + 20
                    implicitHeight: 30
                    radius: Config.m3PillRadius(height)
                    color: clearMouse.containsMouse
                        ? Qt.alpha(root.error, 0.22)
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)
                    visible: root.allItems.length > 0

                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    RowLayout {
                        id: clearRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: "delete_sweep"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            color: clearMouse.containsMouse ? root.error : Colors.cfg.textBright
                        }

                        Text {
                            text: qsTr("Clear")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.bold: true
                            color: clearMouse.containsMouse ? root.error : Colors.cfg.textBright
                        }
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ClipboardService.clearAll();
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: Config.m3PillRadius(height)
                color: searchInput.activeFocus
                    ? Qt.alpha(Qt.lighter(Colors.m3SurfaceContainerHigh, 1.06), Config.effectiveGeneralOpacity)
                    : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: "search"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 17
                        color: searchInput.activeFocus ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: Colors.cfg.textBright
                        selectionColor: Colors.m3SecondaryContainer
                        selectedTextColor: Colors.m3OnSecondaryContainer
                        clip: true
                        selectByMouse: true
                        activeFocusOnTab: true
                        text: root.searchQuery
                        onTextChanged: {
                            root.searchQuery = text;
                            root.selectedIndex = 0;
                        }

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: qsTr("Search clipboard...")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            color: Qt.alpha(Colors.cfg.textSecondary, 0.72)
                            visible: !searchInput.text
                        }

                        Keys.onDownPressed: event => {
                            if (root.filteredItems.length > 0) {
                                root.selectedIndex = (root.selectedIndex + 1) % root.filteredItems.length;
                                clipList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                            }
                            event.accepted = true;
                        }

                        Keys.onUpPressed: event => {
                            if (root.filteredItems.length > 0) {
                                root.selectedIndex = (root.selectedIndex - 1 + root.filteredItems.length) % root.filteredItems.length;
                                clipList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                            }
                            event.accepted = true;
                        }

                        Keys.onReturnPressed: event => {
                            root.selectAndPaste(root.selectedIndex);
                            event.accepted = true;
                        }

                        Keys.onEnterPressed: event => {
                            root.selectAndPaste(root.selectedIndex);
                            event.accepted = true;
                        }

                        Keys.onEscapePressed: event => {
                            root.hideMenu();
                            event.accepted = true;
                        }
                    }

                    Rectangle {
                        visible: root.searchQuery.length > 0
                        implicitWidth: 22
                        implicitHeight: 22
                        radius: Config.m3PillRadius(width)
                        color: clearSearchMa.containsMouse ? Colors.m3SecondaryContainer : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "close"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: clearSearchMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        MouseArea {
                            id: clearSearchMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                root.searchQuery = "";
                            }
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: root.filteredItems.length === 0

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 52
                        implicitHeight: 52
                        radius: Config.m3PillRadius(width)
                        color: Colors.m3SurfaceContainer

                        Text {
                            anchors.centerIn: parent
                            text: root.allItems.length === 0 ? "content_paste_off" : "search_off"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 24
                            color: Colors.cfg.textSecondary
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.allItems.length === 0 ? qsTr("Clipboard is empty") : qsTr("No matching items found")
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.bold: true
                        color: Colors.cfg.textBright
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.allItems.length === 0 ? qsTr("Copy text or images to see them here") : qsTr("Try searching with different keywords")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: Colors.cfg.textSecondary
                    }
                }

                ListView {
                    id: clipList
                    anchors.fill: parent
                    visible: root.filteredItems.length > 0
                    clip: true
                    spacing: 8
                    model: root.filteredItems
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        width: 4
                        contentItem: Rectangle {
                            radius: 2
                            color: Qt.alpha(Colors.cfg.textSecondary, 0.35)
                        }
                        background: Item {}
                    }

                    delegate: Rectangle {
                        id: delegateItem
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: root.selectedIndex === index
                        readonly property bool isImage: modelData.type === "image"
                        readonly property bool isCardHovered: cardHover.hovered || copyBtnMouse.containsMouse || delBtnMouse.containsMouse

                        width: clipList.width
                        implicitHeight: isImage ? 94 : Math.min(86, Math.max(58, textPreviewCol.implicitHeight + 20))
                        radius: Config.m3ItemRadius
                        color: isSelected
                            ? Colors.m3SecondaryContainer
                            : (isCardHovered
                                ? Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)
                                : Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity))

                        Behavior on color {
                            ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
                        }

                        HoverHandler {
                            id: cardHover
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            anchors.topMargin: 10
                            anchors.bottomMargin: 10
                            spacing: 10

                            Item {
                                id: cardClickableArea
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                MouseArea {
                                    id: itemMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectedIndex = delegateItem.index;
                                        root.selectAndPaste(delegateItem.index);
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 3
                                        Layout.preferredHeight: delegateItem.isImage ? 44 : 28
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: 2
                                        color: delegateItem.isSelected
                                            ? Colors.m3OnSecondaryContainer
                                            : (delegateItem.isImage ? Colors.cfg.secondary : Colors.cfg.primary)
                                    }

                                    Item {
                                        id: imgThumbContainer
                                        visible: delegateItem.isImage
                                        Layout.preferredWidth: 108
                                        Layout.preferredHeight: 72
                                        Layout.alignment: Qt.AlignVCenter

                                        Rectangle {
                                            id: imgThumbBg
                                            anchors.fill: parent
                                            radius: Math.min(12, Config.m3ItemRadius)
                                            color: Colors.m3SurfaceContainerHigh
                                        }

                                        Image {
                                            id: image
                                            anchors.fill: parent
                                            source: delegateItem.isImage && delegateItem.modelData.content ? "file://" + delegateItem.modelData.content : ""
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            smooth: true
                                            layer.enabled: true
                                            layer.effect: OpacityMask {
                                                maskSource: Rectangle {
                                                    width: imgThumbContainer.width
                                                    height: imgThumbContainer.height
                                                    radius: Math.min(12, Config.m3ItemRadius)
                                                }
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        id: textPreviewCol
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 4

                                        Text {
                                            visible: !delegateItem.isImage
                                            Layout.fillWidth: true
                                            textFormat: Text.PlainText
                                            text: (delegateItem.modelData.preview || "")
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            color: delegateItem.isSelected ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: delegateItem.isImage
                                            Layout.fillWidth: true
                                            text: qsTr("Image")
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: delegateItem.isSelected ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                            elide: Text.ElideRight
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                text: delegateItem.modelData.size || ""
                                                font.family: "Google Sans"
                                                font.pixelSize: 10
                                                font.weight: Font.Medium
                                                color: delegateItem.isSelected
                                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78)
                                                    : Colors.cfg.textSecondary
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: "•"
                                                font.family: "Google Sans"
                                                font.pixelSize: 10
                                                color: delegateItem.isSelected
                                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.5)
                                                    : Qt.alpha(Colors.cfg.textSecondary, 0.55)
                                            }

                                            Text {
                                                text: {
                                                    if (delegateItem.modelData && delegateItem.modelData.timestamp) {
                                                        var is24 = (Config.cfg && Config.cfg.clock24h !== undefined) ? Config.cfg.clock24h : false;
                                                        return Qt.formatTime(new Date(delegateItem.modelData.timestamp * 1000), is24 ? "HH:mm" : "hh:mm AP");
                                                    }
                                                    return (delegateItem.modelData && delegateItem.modelData.time) ? delegateItem.modelData.time : "";
                                                }
                                                font.family: "Google Sans"
                                                font.pixelSize: 10
                                                color: delegateItem.isSelected
                                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78)
                                                    : Colors.cfg.textSecondary
                                            }

                                            Item { Layout.fillWidth: true }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                spacing: 4
                                Layout.alignment: Qt.AlignVCenter
                                visible: delegateItem.isCardHovered

                                Rectangle {
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    radius: Config.m3PillRadius(width)
                                    color: copyBtnMouse.containsMouse
                                        ? Colors.m3SecondaryContainer
                                        : (delegateItem.isSelected ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.14) : Colors.m3SurfaceContainer)

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "content_copy"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 15
                                        color: copyBtnMouse.containsMouse
                                            ? Colors.m3OnSecondaryContainer
                                            : (delegateItem.isSelected ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                                    }

                                    MouseArea {
                                        id: copyBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ClipboardService.copyItem(delegateItem.modelData.id);
                                            root.hideMenu();
                                        }
                                    }
                                }

                                Rectangle {
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    radius: Config.m3PillRadius(width)
                                    color: delBtnMouse.containsMouse
                                        ? Qt.alpha(root.error, 0.24)
                                        : (delegateItem.isSelected ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.14) : Colors.m3SurfaceContainer)

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "delete"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 15
                                        color: delBtnMouse.containsMouse
                                            ? root.error
                                            : (delegateItem.isSelected ? Colors.m3OnSecondaryContainer : Qt.alpha(root.error, 0.85))
                                    }

                                    MouseArea {
                                        id: delBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ClipboardService.deleteItem(delegateItem.modelData.id);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Item { Layout.fillWidth: true }

                Text {
                    text: "keyboard"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 13
                    color: Qt.alpha(Colors.cfg.textSecondary, 0.65)
                }

                Text {
                    text: qsTr("↑ / ↓ navigate • Enter / Click to paste • Esc to close")
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    color: Qt.alpha(Colors.cfg.textSecondary, 0.68)
                }

                Item { Layout.fillWidth: true }
            }
        }
    }

    Component.onCompleted: {
        ClipboardService.refresh();
        searchInput.forceActiveFocus();
    }
}
