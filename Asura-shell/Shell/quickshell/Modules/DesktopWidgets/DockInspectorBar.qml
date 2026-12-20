import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

// Floating M3 Contextual Inspector Bar shown in DIY Mode on the Dock tab.
// Permanently displays global Dock controls (position, size S/M/L, visibility, launcher, magnification);
// individual app actions appear in their own floating DockAppMiniBar directly above the selected icon.
Rectangle {
    id: dockInspectorRoot

    readonly property bool isDockFocus: DesktopWidgetService.diyFocusTarget === "dock"

    visible: isDockFocus
    implicitWidth: dockRow.implicitWidth + 24
    implicitHeight: 48
    width: implicitWidth
    height: implicitHeight
    radius: Config.m3PillRadius(height)
    color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.98)

    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        anchors.topMargin: 0
        anchors.bottomMargin: -6
        radius: parent.radius + 4
        color: Qt.rgba(0, 0, 0, 0.30)
        z: -1
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    // Global Dock Settings (always visible on the Dock tab)
    RowLayout {
        id: dockRow
        anchors.centerIn: parent
        spacing: 8

        RowLayout {
            spacing: 6

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: "dock_to_bottom"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: Colors.cfg.primary
                }
            }

            Text {
                text: qsTr("Dock")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: Colors.cfg.textBright
            }
        }

        Rectangle { implicitWidth: 1; implicitHeight: 22; color: Qt.alpha(Colors.cfg.textBright, 0.12) }

        // 4 Valid Screen Edges
        Rectangle {
            implicitWidth: dockEdgeSeg.implicitWidth + 6
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            Row {
                id: dockEdgeSeg
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: [
                        { "id": "bottom", "label": qsTr("Bottom") },
                        { "id": "top", "label": qsTr("Top") },
                        { "id": "left", "label": qsTr("Left") },
                        { "id": "right", "label": qsTr("Right") }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: Config.dockPosition === modelData.id
                        implicitWidth: deLbl.implicitWidth + 16
                        height: 26
                        width: implicitWidth
                        radius: Config.m3PillRadius(height)
                        color: active
                            ? Colors.cfg.primary
                            : (deMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.10) : "transparent")

                        Behavior on color { ColorAnimation { duration: 110 } }

                        Text {
                            id: deLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: active ? Font.Bold : Font.Medium
                            color: active ? Colors.cfg.on_primary : Qt.alpha(Colors.cfg.textBright, 0.80)
                        }

                        MouseArea {
                            id: deMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DesktopWidgetService.commitEdgeMove("dock", modelData.id)
                        }
                    }
                }
            }
        }

        Rectangle { implicitWidth: 1; implicitHeight: 22; color: Qt.alpha(Colors.cfg.textBright, 0.12) }

        // Icon Size Preset: S (36px) | M (44px) | L (54px)
        RowLayout {
            spacing: 6

            Text {
                text: qsTr("Size")
                font.family: "Google Sans"
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Colors.cfg.textSecondary
            }

            Rectangle {
                implicitWidth: dockSizeSeg.implicitWidth + 6
                implicitHeight: 32
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SurfaceContainer

                Row {
                    id: dockSizeSeg
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: [
                            { "label": "S", "px": 36 },
                            { "label": "M", "px": 44 },
                            { "label": "L", "px": 54 }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property int curPx: (Config.cfg && Config.cfg.dockIconSize) ? Config.cfg.dockIconSize : 44
                            readonly property bool active: (modelData.label === "S" && curPx <= 39)
                                || (modelData.label === "M" && curPx > 39 && curPx <= 49)
                                || (modelData.label === "L" && curPx > 49)
                            width: 28
                            height: 26
                            radius: Config.m3PillRadius(height)
                            color: active
                                ? Colors.cfg.primary
                                : (dsMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.10) : "transparent")

                            Behavior on color { ColorAnimation { duration: 110 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: active ? Font.Bold : Font.Medium
                                color: active ? Colors.cfg.on_primary : Qt.alpha(Colors.cfg.textBright, 0.80)
                            }

                            MouseArea {
                                id: dsMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: DesktopWidgetService.setDockIconSizeDiy(modelData.px)
                            }
                        }
                    }
                }
            }
        }

        Rectangle { implicitWidth: 1; implicitHeight: 22; color: Qt.alpha(Colors.cfg.textBright, 0.12) }

        // Visibility Mode (Smart Dodge / Always / Auto-hide)
        Rectangle {
            implicitWidth: dockVisSeg.implicitWidth + 6
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            Row {
                id: dockVisSeg
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: [
                        { "id": "dodge", "label": qsTr("Dodge") },
                        { "id": "always", "label": qsTr("Always") },
                        { "id": "autohide", "label": qsTr("Auto-hide") }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: Config.dockVisibilityMode === modelData.id
                        implicitWidth: dvLbl.implicitWidth + 14
                        height: 26
                        width: implicitWidth
                        radius: Config.m3PillRadius(height)
                        color: active
                            ? Colors.cfg.primary
                            : (dvMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.10) : "transparent")

                        Text {
                            id: dvLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: active ? Font.Bold : Font.Medium
                            color: active ? Colors.cfg.on_primary : Qt.alpha(Colors.cfg.textBright, 0.80)
                        }

                        MouseArea {
                            id: dvMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DesktopWidgetService.setDockVisibilityModeDiy(modelData.id)
                        }
                    }
                }
            }
        }

        Rectangle { implicitWidth: 1; implicitHeight: 22; color: Qt.alpha(Colors.cfg.textBright, 0.12) }

        // Launcher Button Toggle
        Rectangle {
            implicitWidth: dlRow.implicitWidth + 16
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Config.dockShowLauncher
                ? Colors.m3SecondaryContainer
                : (dlMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

            Row {
                id: dlRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "apps"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Config.dockShowLauncher ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Launcher")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Config.dockShowLauncher ? Font.DemiBold : Font.Medium
                    color: Config.dockShowLauncher ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                }
            }

            MouseArea {
                id: dlMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: DesktopWidgetService.toggleDockShowLauncherDiy()
            }
        }

        // Magnification Toggle
        Rectangle {
            implicitWidth: dmRow.implicitWidth + 16
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Config.dockMagnification
                ? Colors.m3SecondaryContainer
                : (dmMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

            Row {
                id: dmRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "zoom_in"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Config.dockMagnification ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Magnify")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Config.dockMagnification ? Font.DemiBold : Font.Medium
                    color: Config.dockMagnification ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                }
            }

            MouseArea {
                id: dmMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: DesktopWidgetService.toggleDockMagnificationDiy()
            }
        }
    }
}

