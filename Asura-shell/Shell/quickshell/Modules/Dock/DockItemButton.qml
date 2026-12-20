import QtQuick
import qs.Asura
import qs.Services

Item {
    id: btnRoot

    required property var itemData
    required property string dockPosition
    required property int iconSize
    property real magnificationScale: 1.0

    readonly property bool isVertical: dockPosition === "left" || dockPosition === "right"
    readonly property int tileSize: iconSize + 12
    readonly property bool isRunning: Boolean(itemData && itemData.isRunning)
    readonly property bool isFocused: Boolean(itemData && itemData.isFocused)
    readonly property int winCount: (itemData && itemData.windowCount) ? itemData.windowCount : 0
    readonly property int dotCount: Math.min(4, winCount)
    readonly property bool isHovered: btnMa.containsMouse
    readonly property real smoothMag: Math.max(1.0, magnificationScale)
    property real pressFactor: btnMa.pressed ? 0.92 : 1.0
    property real hoverFallbackScale: (!Config.dockMagnification && isHovered) ? 1.07 : 1.0
    readonly property real liftPx: (smoothMag - 1.0) * iconSize * 0.32

    Behavior on pressFactor {
        NumberAnimation { duration: 60; easing.type: Easing.OutQuad }
    }
    Behavior on hoverFallbackScale {
        NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
    }

    signal hoveredItemChanged(var item, var sourceItem, bool hovered)
    signal contextMenuRequested(var item, var sourceItem)
    signal windowPickerRequested(var item, var sourceItem)

    width: isVertical ? tileSize : (tileSize * (1.0 + (smoothMag - 1.0) * 0.55))
    height: isVertical ? (tileSize * (1.0 + (smoothMag - 1.0) * 0.55)) : tileSize

    Rectangle {
        id: tileBg
        anchors.centerIn: parent
        width: btnRoot.tileSize
        height: btnRoot.tileSize
        radius: Math.min(Math.round(btnRoot.tileSize / 2), Config.m3ItemRadius)
        color: btnRoot.isFocused
            ? Colors.m3SecondaryContainer
            : (btnRoot.isHovered ? Colors.m3SurfaceContainerHigh : "transparent")

        Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

        Rectangle {
            z: 15
            visible: DesktopWidgetService.diyModeActive
                && btnRoot.itemData
                && DesktopWidgetService.selectedDockAppId !== ""
                && (DockService._normId(btnRoot.itemData.appId) === DockService._normId(DesktopWidgetService.selectedDockAppId)
                    || DockService._normId(btnRoot.itemData.key) === DockService._normId(DesktopWidgetService.selectedDockAppId))
            anchors.fill: parent
            anchors.margins: -3
            radius: Math.min(Math.round(width / 2), Config.m3ItemRadius + 2)
            color: Qt.alpha(Colors.cfg.primary, 0.22)
            border.width: 2
            border.color: Colors.cfg.primary
        }

        Item {
            id: iconWrap
            anchors.centerIn: parent
            anchors.verticalCenterOffset: btnRoot.dockPosition === "bottom"
                ? -btnRoot.liftPx
                : (btnRoot.dockPosition === "top" ? btnRoot.liftPx : 0)
            anchors.horizontalCenterOffset: btnRoot.dockPosition === "left"
                ? btnRoot.liftPx
                : (btnRoot.dockPosition === "right" ? -btnRoot.liftPx : 0)
            width: btnRoot.iconSize
            height: btnRoot.iconSize
            scale: (Config.dockMagnification ? btnRoot.smoothMag : btnRoot.hoverFallbackScale) * btnRoot.pressFactor

            Image {
                id: appImg
                anchors.fill: parent
                source: (btnRoot.itemData && btnRoot.itemData.icon)
                    ? IconService.resolveLauncherIcon(btnRoot.itemData.icon)
                    : ""
                sourceSize.width: Math.max(96, Math.round(btnRoot.iconSize * 2.5))
                sourceSize.height: Math.max(96, Math.round(btnRoot.iconSize * 2.5))
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                asynchronous: true
            }

            Rectangle {
                visible: appImg.status !== Image.Ready
                anchors.centerIn: parent
                width: Math.round(btnRoot.iconSize * 0.84)
                height: Math.round(btnRoot.iconSize * 0.84)
                radius: Math.round(width / 2)
                color: Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: (btnRoot.itemData && btnRoot.itemData.name)
                        ? btnRoot.itemData.name.charAt(0).toUpperCase()
                        : "?"
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(btnRoot.iconSize * 0.42))
                    font.bold: true
                    color: Colors.cfg.primary
                }
            }
        }

        // GNOME-style running indicator(s) anchored to outer screen-facing edge
        Item {
            id: indicatorHost
            visible: btnRoot.isRunning

            width: btnRoot.isVertical ? 4 : indicatorRow.implicitWidth
            height: btnRoot.isVertical ? indicatorCol.implicitHeight : 4

            anchors.bottom: btnRoot.dockPosition === "bottom" ? parent.bottom : undefined
            anchors.bottomMargin: btnRoot.dockPosition === "bottom" ? 2 : 0
            anchors.top: btnRoot.dockPosition === "top" ? parent.top : undefined
            anchors.topMargin: btnRoot.dockPosition === "top" ? 2 : 0
            anchors.left: btnRoot.dockPosition === "left" ? parent.left : undefined
            anchors.leftMargin: btnRoot.dockPosition === "left" ? 2 : 0
            anchors.right: btnRoot.dockPosition === "right" ? parent.right : undefined
            anchors.rightMargin: btnRoot.dockPosition === "right" ? 2 : 0
            anchors.horizontalCenter: !btnRoot.isVertical ? parent.horizontalCenter : undefined
            anchors.verticalCenter: btnRoot.isVertical ? parent.verticalCenter : undefined

            Row {
                id: indicatorRow
                visible: !btnRoot.isVertical
                spacing: 3

                Repeater {
                    model: btnRoot.dotCount

                    delegate: Rectangle {
                        width: (btnRoot.dotCount === 1 && btnRoot.isFocused) ? 14 : 5
                        height: 4
                        radius: 2
                        color: btnRoot.isFocused ? Colors.cfg.primary : Qt.alpha(Colors.cfg.textBright, 0.72)

                        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }
            }

            Column {
                id: indicatorCol
                visible: btnRoot.isVertical
                spacing: 3

                Repeater {
                    model: btnRoot.dotCount

                    delegate: Rectangle {
                        width: 4
                        height: (btnRoot.dotCount === 1 && btnRoot.isFocused) ? 14 : 5
                        radius: 2
                        color: btnRoot.isFocused ? Colors.cfg.primary : Qt.alpha(Colors.cfg.textBright, 0.72)

                        Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }

    MouseArea {
        id: btnMa
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onContainsMouseChanged: {
            btnRoot.hoveredItemChanged(btnRoot.itemData, btnRoot, containsMouse);
        }

        onClicked: (mouse) => {
            if (!btnRoot.itemData)
                return;
            if (mouse.button === Qt.RightButton) {
                btnRoot.contextMenuRequested(btnRoot.itemData, btnRoot);
            } else if (mouse.button === Qt.MiddleButton) {
                DockService.launchNewWindow(btnRoot.itemData);
            } else if (btnRoot.itemData.windows && btnRoot.itemData.windows.length > 1) {
                btnRoot.windowPickerRequested(btnRoot.itemData, btnRoot);
            } else {
                DockService.activateOrLaunch(btnRoot.itemData);
            }
        }
    }
}
