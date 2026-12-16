import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

// Floating M3 Contextual Inspector Bar shown in DIY Mode whenever a widget is selected.
Rectangle {
    id: inspectorRoot

    readonly property var selectedWidget: {
        var _rev = DesktopWidgetService.dataRevision;
        return DesktopWidgetService.getWidgetById(DesktopWidgetService.selectedWidgetId);
    }
    readonly property var widgetMeta: selectedWidget ? DesktopWidgetService.getWidgetMeta(selectedWidget.type) : null
    readonly property bool hasSelection: selectedWidget !== null && widgetMeta !== null
    readonly property bool clockUse24h: (selectedWidget && selectedWidget.options && selectedWidget.options.use24h !== undefined)
        ? Boolean(selectedWidget.options.use24h)
        : Boolean(Config.cfg && Config.cfg.clock24h)
    readonly property int currentAngle: selectedWidget ? Math.round(Number(selectedWidget.rotation || 0)) : 0
    readonly property int currentScalePct: selectedWidget ? Math.round(Number(selectedWidget.scale || 1.0) * 100) : 100

    visible: hasSelection
    implicitWidth: inspectorRow.implicitWidth + 24
    implicitHeight: 48
    width: implicitWidth
    height: implicitHeight
    radius: Config.m3PillRadius(height)
    color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.98)

    opacity: hasSelection ? 1.0 : 0.0
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    // Soft floating elevation shadow behind the contextual inspector bar
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        anchors.topMargin: 0
        anchors.bottomMargin: -6
        radius: parent.radius + 4
        color: Qt.rgba(0, 0, 0, 0.30)
        z: -1
    }

    // Absorb stray clicks
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    RowLayout {
        id: inspectorRow
        anchors.centerIn: parent
        spacing: 8

        // Widget type pill
        RowLayout {
            spacing: 6

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: inspectorRoot.widgetMeta ? inspectorRoot.widgetMeta.icon : "widgets"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: Colors.cfg.primary
                }
            }

            Text {
                text: inspectorRoot.widgetMeta ? inspectorRoot.widgetMeta.name : ""
                font.family: "Google Sans"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: Colors.cfg.textBright
            }
        }

        // Divider
        Rectangle {
            implicitWidth: 1
            implicitHeight: 22
            color: Qt.alpha(Colors.cfg.textBright, 0.12)
        }

        // Visual Modes selector (from WidgetRegistry)
        RowLayout {
            spacing: 4

            Repeater {
                model: (inspectorRoot.widgetMeta && inspectorRoot.widgetMeta.modes) ? inspectorRoot.widgetMeta.modes : []

                delegate: Rectangle {
                    id: modeChip
                    required property var modelData
                    readonly property bool isCurrent: inspectorRoot.selectedWidget && inspectorRoot.selectedWidget.mode === modelData.id

                    implicitWidth: modeChipLbl.implicitWidth + 22
                    implicitHeight: 32
                    radius: Config.m3PillRadius(implicitHeight)
                    color: isCurrent
                        ? Colors.m3SecondaryContainer
                        : (modeMa.containsMouse ? Qt.alpha(Colors.cfg.textBright, 0.08) : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 110 } }

                    Text {
                        id: modeChipLbl
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        font.weight: modeChip.isCurrent ? Font.DemiBold : Font.Medium
                        color: modeChip.isCurrent ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                    }

                    MouseArea {
                        id: modeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (inspectorRoot.selectedWidget) {
                                DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                                    "mode": modelData.id
                                }, true, true);
                            }
                        }
                    }
                }
            }
        }

        // Clock-specific 12h / 24h segmented toggle
        Rectangle {
            visible: inspectorRoot.selectedWidget && inspectorRoot.selectedWidget.type === "clock"
            implicitWidth: 1
            implicitHeight: 22
            color: Qt.alpha(Colors.cfg.textBright, 0.12)
        }

        Rectangle {
            visible: inspectorRoot.selectedWidget && inspectorRoot.selectedWidget.type === "clock"
            implicitWidth: fmtRow.implicitWidth + 6
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainer

            Row {
                id: fmtRow
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: [
                        { "label": "12h", "val": false },
                        { "label": "24h", "val": true }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool activeFmt: inspectorRoot.clockUse24h === modelData.val

                        width: 40
                        height: 26
                        radius: Config.m3PillRadius(height)
                        color: activeFmt ? Colors.m3SecondaryContainer : "transparent"

                        Behavior on color { ColorAnimation { duration: 110 } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: activeFmt ? Font.Bold : Font.Medium
                            color: activeFmt ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (inspectorRoot.selectedWidget) {
                                    DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, {
                                        "options": { "use24h": modelData.val }
                                    }, true, true);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Optional Reset Angle chip (only when rotated)
        Rectangle {
            visible: inspectorRoot.currentAngle !== 0
            implicitWidth: resetAngRow.implicitWidth + 16
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: resetAngMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

            RowLayout {
                id: resetAngRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    text: "rotate_left"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Colors.cfg.primary
                }
                Text {
                    text: inspectorRoot.currentAngle + "°"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.cfg.textBright
                }
            }

            MouseArea {
                id: resetAngMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (inspectorRoot.selectedWidget) {
                        DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "rotation": 0 }, true, true);
                    }
                }
            }
        }

        // Optional Reset Size chip (only when scaled away from 100%)
        Rectangle {
            visible: Math.abs(inspectorRoot.currentScalePct - 100) >= 2
            implicitWidth: resetSzRow.implicitWidth + 16
            implicitHeight: 32
            radius: Config.m3PillRadius(implicitHeight)
            color: resetSzMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

            RowLayout {
                id: resetSzRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                    text: "aspect_ratio"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Colors.cfg.primary
                }
                Text {
                    text: inspectorRoot.currentScalePct + "%"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.cfg.textBright
                }
            }

            MouseArea {
                id: resetSzMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (inspectorRoot.selectedWidget) {
                        DesktopWidgetService.updateWidget(inspectorRoot.selectedWidget.id, { "scale": 1.0 }, true, true);
                    }
                }
            }
        }

        // Delete button
        Rectangle {
            implicitWidth: 32
            implicitHeight: 32
            radius: 16
            color: delMa.containsMouse ? Qt.alpha(Colors.cfg.error, 0.22) : Colors.m3SurfaceContainer

            Behavior on color { ColorAnimation { duration: 110 } }

            Text {
                anchors.centerIn: parent
                text: "delete"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 17
                color: delMa.containsMouse ? Colors.cfg.error : Colors.cfg.textSecondary
            }

            MouseArea {
                id: delMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (inspectorRoot.selectedWidget) {
                        DesktopWidgetService.removeWidget(inspectorRoot.selectedWidget.id);
                    }
                }
            }
        }
    }
}
