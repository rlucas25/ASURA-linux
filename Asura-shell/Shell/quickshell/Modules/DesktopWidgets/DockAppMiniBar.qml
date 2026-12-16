import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

// Floating M3 mini-capsule positioned right above/beside the selected Dock app icon inside DIY Mode.
Rectangle {
    id: miniRoot

    required property var cardGeom

    readonly property bool isDockTab: DesktopWidgetService.diyFocusTarget === "dock"
    readonly property var selectedInfo: {
        var _p = DockService.pinnedItems;
        var _u = DockService.runningUnpinnedItems;
        var _id = DesktopWidgetService.selectedDockAppId;
        return DesktopWidgetService.getSelectedDockItem();
    }
    readonly property var selectedItem: selectedInfo ? selectedInfo.item : null
    readonly property bool activeHere: isDockTab && selectedItem !== null && DesktopWidgetService.edgeDragTarget === ""

    readonly property rect dockRect: DesktopWidgetService.selectedDockCapsuleScreenRect
    readonly property real itemX: DesktopWidgetService.selectedDockItemScreenX
    readonly property real itemY: DesktopWidgetService.selectedDockItemScreenY
    readonly property string dockPos: Config.dockPosition
    readonly property real pad: 12
    readonly property real gap: 10

    readonly property real cardLeft: (cardGeom && cardGeom.x !== undefined) ? (cardGeom.x + pad) : pad
    readonly property real cardRight: (cardGeom && cardGeom.width !== undefined) ? (cardGeom.x + cardGeom.width - pad) : 1900
    readonly property real cardTop: (cardGeom && cardGeom.y !== undefined) ? (cardGeom.y + pad) : pad
    readonly property real cardBottom: (cardGeom && cardGeom.height !== undefined) ? (cardGeom.y + cardGeom.height - pad) : 1000

    visible: activeHere
    implicitWidth: miniRow.implicitWidth + 20
    implicitHeight: 42
    width: implicitWidth
    height: implicitHeight
    radius: Config.m3PillRadius(height)
    color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.98)

    x: {
        var rawX = itemX - width * 0.5;
        if (dockPos === "left")
            rawX = dockRect.x + dockRect.width + gap;
        else if (dockPos === "right")
            rawX = dockRect.x - width - gap;
        return Math.round(Math.max(cardLeft, Math.min(cardRight - width, rawX)));
    }
    y: {
        var rawY = dockRect.y - height - gap;
        if (dockPos === "top")
            rawY = dockRect.y + dockRect.height + gap;
        else if (dockPos === "left" || dockPos === "right")
            rawY = itemY - height * 0.5;
        return Math.round(Math.max(cardTop, Math.min(cardBottom - height, rawY)));
    }

    Behavior on x {
        enabled: miniRoot.visible
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }
    Behavior on y {
        enabled: miniRoot.visible
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    // Soft floating elevation shadow
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        anchors.topMargin: 0
        anchors.bottomMargin: -6
        radius: parent.radius + 4
        color: Qt.rgba(0, 0, 0, 0.32)
        z: -1
    }

    // Absorb stray clicks
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    RowLayout {
        id: miniRow
        anchors.centerIn: parent
        spacing: 8

        // App icon + name
        RowLayout {
            spacing: 7

            Image {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                source: (miniRoot.selectedItem && miniRoot.selectedItem.icon)
                    ? IconService.resolveLauncherIcon(miniRoot.selectedItem.icon)
                    : ""
                sourceSize.width: 44
                sourceSize.height: 44
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            Text {
                text: miniRoot.selectedItem ? miniRoot.selectedItem.name : ""
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Colors.cfg.textBright
                maximumLineCount: 1
                elide: Text.ElideRight
                Layout.maximumWidth: 150
            }
        }

        Rectangle {
            implicitWidth: 1
            implicitHeight: 20
            color: Qt.alpha(Colors.cfg.textBright, 0.14)
        }

        // Reorder Stepper (for pinned apps)
        Rectangle {
            visible: miniRoot.selectedInfo !== null && miniRoot.selectedInfo.pinned
            implicitWidth: stepMiniRow.implicitWidth + 4
            implicitHeight: 28
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            Row {
                id: stepMiniRow
                anchors.centerIn: parent
                spacing: 2

                Rectangle {
                    id: mPrevBtn
                    readonly property bool canPrev: miniRoot.selectedInfo !== null && miniRoot.selectedInfo.pinned && miniRoot.selectedInfo.index > 0
                    width: 26
                    height: 24
                    radius: Config.m3PillRadius(height)
                    color: (mPrevBtn.canPrev && mPrevMa.containsMouse) ? Colors.m3SecondaryContainer : "transparent"
                    opacity: mPrevBtn.canPrev ? 1.0 : 0.34

                    Text {
                        anchors.centerIn: parent
                        text: Config.isDockVertical ? "arrow_upward" : "arrow_back"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: (mPrevBtn.canPrev && mPrevMa.containsMouse) ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }

                    MouseArea {
                        id: mPrevMa
                        anchors.fill: parent
                        enabled: mPrevBtn.canPrev
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (miniRoot.selectedItem)
                                DesktopWidgetService.stepDockPinnedAppDiy(miniRoot.selectedItem.appId, -1);
                        }
                    }
                }

                Rectangle {
                    id: mNextBtn
                    readonly property bool canNext: miniRoot.selectedInfo !== null && miniRoot.selectedInfo.pinned && miniRoot.selectedInfo.index < (miniRoot.selectedInfo.count - 1)
                    width: 26
                    height: 24
                    radius: Config.m3PillRadius(height)
                    color: (mNextBtn.canNext && mNextMa.containsMouse) ? Colors.m3SecondaryContainer : "transparent"
                    opacity: mNextBtn.canNext ? 1.0 : 0.34

                    Text {
                        anchors.centerIn: parent
                        text: Config.isDockVertical ? "arrow_downward" : "arrow_forward"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: (mNextBtn.canNext && mNextMa.containsMouse) ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }

                    MouseArea {
                        id: mNextMa
                        anchors.fill: parent
                        enabled: mNextBtn.canNext
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (miniRoot.selectedItem)
                                DesktopWidgetService.stepDockPinnedAppDiy(miniRoot.selectedItem.appId, 1);
                        }
                    }
                }
            }
        }

        // Unpin button (for pinned apps)
        Rectangle {
            visible: miniRoot.selectedInfo !== null && miniRoot.selectedInfo.pinned
            implicitWidth: mUnpinRow.implicitWidth + 14
            implicitHeight: 28
            radius: Config.m3PillRadius(implicitHeight)
            color: mUnpinMa.containsMouse ? Qt.alpha(Colors.cfg.error, 0.22) : Colors.m3SurfaceContainer

            Behavior on color { ColorAnimation { duration: 110 } }

            Row {
                id: mUnpinRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "keep_off"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: mUnpinMa.containsMouse ? Colors.cfg.error : Colors.cfg.textSecondary
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Unpin")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: mUnpinMa.containsMouse ? Colors.cfg.error : Colors.cfg.textBright
                }
            }

            MouseArea {
                id: mUnpinMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (miniRoot.selectedItem)
                        DesktopWidgetService.unpinDockAppDiy(miniRoot.selectedItem.appId);
                }
            }
        }

        // Pin button (for running unpinned apps)
        Rectangle {
            visible: miniRoot.selectedInfo !== null && !miniRoot.selectedInfo.pinned
            implicitWidth: mPinRow.implicitWidth + 14
            implicitHeight: 28
            radius: Config.m3PillRadius(implicitHeight)
            color: mPinMa.containsMouse ? Qt.lighter(Colors.cfg.primary, 1.08) : Colors.cfg.primary

            Behavior on color { ColorAnimation { duration: 110 } }

            Row {
                id: mPinRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "keep"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Colors.cfg.on_primary
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Pin")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    color: Colors.cfg.on_primary
                }
            }

            MouseArea {
                id: mPinMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (miniRoot.selectedItem)
                        DesktopWidgetService.pinDockAppDiy(miniRoot.selectedItem.appId);
                }
            }
        }
    }
}

