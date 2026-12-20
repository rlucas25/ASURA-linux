import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Asura
import qs.Services

PanelWindow {
    id: menuWin

    property bool isOpen: false
    property var targetItem: null
    property real anchorX: 0
    property real anchorY: 0
    property string dockPosition: "bottom"

    signal menuClosed()

    visible: isOpen && targetItem !== null
    color: "transparent"
    WlrLayershell.namespace: "asura-dock-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function openFor(item, screenX, screenY, pos) {
        targetItem = item;
        anchorX = screenX;
        anchorY = screenY;
        dockPosition = pos || "bottom";
        isOpen = true;
    }

    function closeMenu() {
        if (!isOpen)
            return;
        isOpen = false;
        targetItem = null;
        menuClosed();
    }

    Item {
        anchors.fill: parent
        focus: menuWin.isOpen
        Keys.onEscapePressed: menuWin.closeMenu()

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: menuWin.closeMenu()
        }

        Rectangle {
            id: menuCard

            readonly property int menuW: 244
            readonly property int menuH: menuCol.implicitHeight + 16
            readonly property int pad: 12

            width: menuW
            height: menuH
            radius: Math.max(Config.m3ItemRadius, Config.effectiveGeneralRadius >= 16 ? 16 : Config.m3ItemRadius)
            color: Qt.alpha(Colors.m3SurfaceContainerHigh, Math.max(0.96, Config.effectiveDockOpacity))

            x: {
                var vw = menuWin.width > 0 ? menuWin.width : 1920;
                var tx = menuWin.anchorX - (menuW / 2);
                if (menuWin.dockPosition === "left")
                    tx = menuWin.anchorX + 12;
                else if (menuWin.dockPosition === "right")
                    tx = menuWin.anchorX - menuW - 12;
                return Math.round(Math.max(pad, Math.min(vw - menuW - pad, tx)));
            }

            y: {
                var vh = menuWin.height > 0 ? menuWin.height : 1080;
                var ty = menuWin.anchorY - menuH - 12;
                if (menuWin.dockPosition === "top")
                    ty = menuWin.anchorY + 12;
                else if (menuWin.dockPosition === "left" || menuWin.dockPosition === "right")
                    ty = menuWin.anchorY - (menuH / 2);
                return Math.round(Math.max(pad, Math.min(vh - menuH - pad, ty)));
            }

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: menuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 3

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    Layout.topMargin: 4
                    Layout.bottomMargin: 4
                    spacing: 8

                    Image {
                        visible: Boolean(menuWin.targetItem && menuWin.targetItem.icon)
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        source: (menuWin.targetItem && menuWin.targetItem.icon)
                            ? IconService.resolveLauncherIcon(menuWin.targetItem.icon)
                            : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (menuWin.targetItem && menuWin.targetItem.name) ? menuWin.targetItem.name : ""
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        font.bold: true
                        color: Colors.cfg.textBright
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: Boolean(menuWin.targetItem && menuWin.targetItem.windowCount > 0)
                        implicitHeight: 18
                        implicitWidth: winCntLbl.implicitWidth + 10
                        radius: Config.m3PillRadius(implicitHeight)
                        color: Colors.m3SecondaryContainer

                        Text {
                            id: winCntLbl
                            anchors.centerIn: parent
                            text: menuWin.targetItem ? String(menuWin.targetItem.windowCount || 0) : "0"
                            font.family: "Google Sans"
                            font.pixelSize: 10
                            font.bold: true
                            color: Colors.m3OnSecondaryContainer
                        }
                    }
                }

                // Open windows list (shown when 2+ windows are open for direct selection)
                Rectangle {
                    visible: Boolean(menuWin.targetItem && menuWin.targetItem.windows && menuWin.targetItem.windows.length > 1)
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    implicitHeight: 1
                    color: Qt.alpha(Colors.cfg.textBright, 0.08)
                }

                Repeater {
                    model: (menuWin.targetItem && menuWin.targetItem.windows && menuWin.targetItem.windows.length > 1)
                        ? menuWin.targetItem.windows
                        : []

                    delegate: Rectangle {
                        id: winRow
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: Config.m3ItemRadius > 0 ? Math.min(10, Config.m3ItemRadius) : 0
                        color: winRowMa.containsMouse
                            ? Colors.m3SecondaryContainer
                            : (modelData.focused ? Qt.alpha(Colors.m3SecondaryContainer, 0.45) : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: winRow.modelData.focused ? "radio_button_checked" : "web_asset"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 14
                                color: (winRowMa.containsMouse || winRow.modelData.focused)
                                    ? Colors.m3OnSecondaryContainer
                                    : Colors.cfg.textSecondary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: winRow.modelData.title || qsTr("Window")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                color: winRowMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: winRowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                DockService.focusWindow(winRow.modelData.address);
                                menuWin.closeMenu();
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 6
                    implicitHeight: 1
                    color: Qt.alpha(Colors.cfg.textBright, 0.08)
                }

                // Action: Open / New Window
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Config.m3ItemRadius > 0 ? Math.min(10, Config.m3ItemRadius) : 0
                    color: openMa.containsMouse ? Colors.m3SecondaryContainer : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 9

                        Text {
                            text: (menuWin.targetItem && menuWin.targetItem.isRunning) ? "open_in_new" : "play_arrow"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            color: openMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (menuWin.targetItem && menuWin.targetItem.isRunning) ? qsTr("New Window") : qsTr("Open")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            color: openMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }
                    }

                    MouseArea {
                        id: openMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            DockService.launchNewWindow(menuWin.targetItem);
                            menuWin.closeMenu();
                        }
                    }
                }

                // Action: Pin / Unpin
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Config.m3ItemRadius > 0 ? Math.min(10, Config.m3ItemRadius) : 0
                    color: pinMa.containsMouse ? Colors.m3SecondaryContainer : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 9

                        Text {
                            text: (menuWin.targetItem && menuWin.targetItem.pinned) ? "keep_off" : "keep"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            color: pinMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (menuWin.targetItem && menuWin.targetItem.pinned) ? qsTr("Unpin from Dock") : qsTr("Pin to Dock")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            color: pinMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }
                    }

                    MouseArea {
                        id: pinMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (menuWin.targetItem) {
                                if (menuWin.targetItem.pinned)
                                    DockService.unpinApp(menuWin.targetItem.rawPinId || menuWin.targetItem.appId);
                                else
                                    DockService.pinApp(menuWin.targetItem.appId);
                            }
                            menuWin.closeMenu();
                        }
                    }
                }

                // Action: Close Window / Close All (only when running)
                Rectangle {
                    visible: Boolean(menuWin.targetItem && menuWin.targetItem.isRunning)
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Config.m3ItemRadius > 0 ? Math.min(10, Config.m3ItemRadius) : 0
                    color: closeMa.containsMouse ? Qt.alpha(Colors.cfg.error || "#ff5555", 0.22) : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 9

                        Text {
                            text: "close"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 16
                            color: closeMa.containsMouse ? (Colors.cfg.error || "#ff5555") : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (menuWin.targetItem && menuWin.targetItem.windowCount > 1)
                                ? qsTr("Close All Windows")
                                : qsTr("Close Window")
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            color: closeMa.containsMouse ? (Colors.cfg.error || "#ff5555") : Colors.cfg.textBright
                        }
                    }

                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            DockService.closeAllWindows(menuWin.targetItem);
                            menuWin.closeMenu();
                        }
                    }
                }
            }
        }
    }
}

