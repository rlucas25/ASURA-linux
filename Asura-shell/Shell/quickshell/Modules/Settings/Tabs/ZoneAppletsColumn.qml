import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

Rectangle {
    id: zwc

    required property var settingsRoot
    readonly property var root: settingsRoot
    required property string zoneName
    required property string zoneTitle
    required property string zoneIcon
    required property var appletsList
    readonly property bool isDragging: Boolean(root && root.isDraggingApplet)
    readonly property bool isDropTarget: isDragging && root.appletDragHoverZone === zwc.zoneName
    readonly property bool isAddModalForThisZone: Boolean(root && root.showAddAppletModal && root.selectedAddZone === zwc.zoneName)

    function calculateInsertIndex(localY) {
        if (!appletsList || appletsList.length === 0)
            return 0;

        var listY = localY - 56;
        if (listY <= 0)
            return 0;

        var rowPitch = 56;
        var idx = Math.floor((listY + rowPitch / 2) / rowPitch);
        return Math.max(0, Math.min(idx, appletsList.length));
    }

    radius: Config.m3CardRadius
    color: isDropTarget ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer
    implicitHeight: Math.max(columnLayout.implicitHeight + 32, 220)

    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

    Component.onCompleted: {
        if (root && typeof root.registerZoneCol === "function")
            root.registerZoneCol(zwc.zoneName, zwc);
    }
    Component.onDestruction: {
        if (root && typeof root.registerZoneCol === "function")
            root.registerZoneCol(zwc.zoneName, null);
    }

    ColumnLayout {
        id: columnLayout

        anchors.fill: parent
        anchors.margins: 16
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 4
            spacing: 8

            Text {
                text: zwc.zoneIcon
                font.family: "Material Symbols Rounded"
                font.pixelSize: 15
                color: zwc.isDropTarget ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
            }

            Text {
                text: zwc.zoneTitle
                font.family: "Google Sans"
                font.pixelSize: 13
                font.bold: true
                color: zwc.isDropTarget ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
            }

            Rectangle {
                implicitWidth: countBadge.implicitWidth + 12
                implicitHeight: 20
                radius: 10
                color: Colors.m3IconContainer

                Text {
                    id: countBadge

                    anchors.centerIn: parent
                    text: (zwc.appletsList ? zwc.appletsList.length : 0).toString()
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    font.bold: true
                    color: Colors.cfg.primary
                }
            }

            Item {
                Layout.fillWidth: true
            }

            Rectangle {
                id: addZoneBtn

                implicitWidth: 28
                implicitHeight: 28
                radius: Config.m3PillRadius(width)
                color: (zwc.isAddModalForThisZone || addZoneBtnH.hovered)
                    ? Colors.m3SecondaryContainer
                    : Colors.m3SurfaceContainerHigh

                Behavior on color { ColorAnimation { duration: 140 } }

                HoverHandler {
                    id: addZoneBtnH
                }

                Text {
                    anchors.centerIn: parent
                    text: zwc.isAddModalForThisZone ? "close" : "add"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: (zwc.isAddModalForThisZone || addZoneBtnH.hovered)
                        ? Colors.m3OnSecondaryContainer
                        : Colors.cfg.textBright
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!root)
                            return;
                        if (root.showAddAppletModal && root.selectedAddZone === zwc.zoneName) {
                            root.showAddAppletModal = false;
                        } else {
                            root.selectedAddZone = zwc.zoneName;
                            root.showAddAppletModal = true;
                        }
                    }
                }
            }
        }

        Repeater {
            model: zwc.appletsList

            delegate: ColumnLayout {
                id: itemRowWrap

                required property var modelData
                required property int index

                Layout.fillWidth: true
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 3
                    radius: 1.5
                    color: Colors.cfg.primary
                    visible: zwc.isDragging && root.appletDragHoverZone === zwc.zoneName && root.appletDragHoverIndex === index
                    opacity: visible ? 1.0 : 0.0
                }

                Rectangle {
                    id: itemCard

                    readonly property bool isHidden: modelData.visible === false
                    readonly property bool isDraggingThis: zwc.isDragging && root.appletDragData && root.appletDragData.id === modelData.id
                    readonly property bool showActions: itemCardH.hovered || visBtnH.hovered || appletConfigH.hovered || delBtnH.hovered

                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: Config.m3ItemRadius
                    color: cardDragMa.pressed
                        ? Colors.m3SecondaryContainer
                        : (itemCard.showActions ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.07) : Colors.m3SurfaceContainerHigh)
                    opacity: isDraggingThis ? 0.35 : (isHidden ? 0.5 : 1.0)

                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 160 } }

                    HoverHandler {
                        id: itemCardH
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 6

                        Item {
                            id: dragHandleArea

                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            MouseArea {
                                id: cardDragMa

                                anchors.fill: parent
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                preventStealing: true
                                onPressed: (mouse) => {
                                    if (!root)
                                        return;
                                    var glob = cardDragMa.mapToItem(root.windowRootItem, mouse.x, mouse.y);
                                    var hasBg = BarAppletService.itemHasBackground(modelData);
                                    root.startAppletDrag(zwc.zoneName, index, modelData.id, BarAppletService.getAppletInfo(modelData.type).name, BarAppletService.getAppletInfo(modelData.type).icon, hasBg, glob.x, glob.y);
                                }
                                onPositionChanged: (mouse) => {
                                    if (!zwc.isDragging)
                                        return;

                                    var glob = cardDragMa.mapToItem(root.windowRootItem, mouse.x, mouse.y);
                                    var foundZone = "";
                                    var foundIdx = -1;
                                    var zoneTargets = [{
                                        "name": "left",
                                        "col": root.registeredZones["left"]
                                    }, {
                                        "name": "center",
                                        "col": root.registeredZones["center"]
                                    }, {
                                        "name": "right",
                                        "col": root.registeredZones["right"]
                                    }];
                                    for (var i = 0; i < zoneTargets.length; i++) {
                                        var zt = zoneTargets[i];
                                        if (!zt.col)
                                            continue;

                                        var pt = cardDragMa.mapToItem(zt.col, mouse.x, mouse.y);
                                        if (pt.x >= -20 && pt.x <= zt.col.width + 20 && pt.y >= 0 && pt.y <= zt.col.height + 30) {
                                            foundZone = zt.name;
                                            foundIdx = zt.col.calculateInsertIndex(pt.y);
                                            break;
                                        }
                                    }
                                    root.updateAppletDrag(glob.x, glob.y, foundZone, foundIdx);
                                }
                                onReleased: {
                                    if (root)
                                        root.finishAppletDrag();
                                }
                                onCanceled: {
                                    if (root)
                                        root.cancelAppletDrag();
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 8

                                Text {
                                    text: "drag_indicator"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: Colors.cfg.textSecondary
                                    opacity: itemCard.showActions ? 0.85 : 0.42

                                    Behavior on opacity { NumberAnimation { duration: 140 } }
                                }

                                Text {
                                    text: BarAppletService.getAppletInfo(modelData.type).icon
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    color: itemCard.isHidden
                                        ? Colors.cfg.textSecondary
                                        : (BarAppletService.itemHasBackground(modelData) ? Colors.cfg.primary : Colors.cfg.secondary)
                                }

                                Text {
                                    text: BarAppletService.getAppletInfo(modelData.type).name
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: itemCard.isHidden ? Colors.cfg.textSecondary : Colors.cfg.textBright
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }

                        RowLayout {
                            id: actionsRow

                            spacing: 2
                            Layout.alignment: Qt.AlignVCenter

                            Rectangle {
                                id: visBtn

                                visible: itemCard.isHidden || itemCard.showActions
                                implicitWidth: 26
                                implicitHeight: 26
                                radius: 13
                                color: visBtnH.hovered ? Colors.m3SecondaryContainer : "transparent"

                                Behavior on color { ColorAnimation { duration: 140 } }

                                HoverHandler {
                                    id: visBtnH
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: itemCard.isHidden ? "visibility_off" : "visibility"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: visBtnH.hovered
                                        ? Colors.m3OnSecondaryContainer
                                        : Colors.cfg.textBright
                                    opacity: visBtnH.hovered ? 1.0 : 0.82
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        BarAppletService.toggleVisibility(zwc.zoneName, modelData.id);
                                    }
                                }
                            }

                            Rectangle {
                                id: appletConfigBtn

                                visible: itemCard.showActions
                                implicitWidth: 26
                                implicitHeight: 26
                                radius: 13
                                color: appletConfigH.hovered ? Colors.m3SecondaryContainer : "transparent"

                                Behavior on color { ColorAnimation { duration: 140 } }

                                HoverHandler {
                                    id: appletConfigH
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "tune"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: appletConfigH.hovered
                                        ? Colors.m3OnSecondaryContainer
                                        : Colors.cfg.textBright
                                    opacity: appletConfigH.hovered ? 1.0 : 0.82
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root)
                                            root.openAppletConfigModal(modelData, zwc.zoneName);
                                    }
                                }
                            }

                            Rectangle {
                                id: delBtn

                                visible: itemCard.showActions
                                implicitWidth: 26
                                implicitHeight: 26
                                radius: 13
                                color: delBtnH.hovered ? Qt.alpha(Colors.cfg.error || "#ff5555", 0.22) : "transparent"

                                Behavior on color { ColorAnimation { duration: 140 } }

                                HoverHandler {
                                    id: delBtnH
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "delete"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: delBtnH.hovered
                                        ? (Colors.cfg.error || "#ff5555")
                                        : Colors.cfg.textBright
                                    opacity: delBtnH.hovered ? 1.0 : 0.82
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        BarAppletService.removeApplet(zwc.zoneName, modelData.id);
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 3
                    radius: 1.5
                    color: Colors.cfg.primary
                    visible: zwc.isDragging && root.appletDragHoverZone === zwc.zoneName && root.appletDragHoverIndex === zwc.appletsList.length && index === zwc.appletsList.length - 1
                    opacity: visible ? 1.0 : 0.0
                }
            }
        }

        Item {
            id: dropHintArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: (!zwc.appletsList || zwc.appletsList.length === 0) ? 96 : 24

            Text {
                anchors.centerIn: parent
                visible: dropHintArea.height >= 44 || !zwc.appletsList || zwc.appletsList.length === 0 || zwc.isDropTarget
                text: qsTr("Drop applets here")
                font.family: "Google Sans"
                font.pixelSize: 12
                color: zwc.isDropTarget ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                opacity: zwc.isDropTarget ? 0.85 : 0.32

                Behavior on opacity { NumberAnimation { duration: 160 } }
            }
        }
    }
}
