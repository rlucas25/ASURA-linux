import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Animations
import qs.Asura
import qs.Services

Item {
    id: root

    property color primary: Colors.cfg.primary
    property color secondary: Colors.cfg.secondary
    property color background: Colors.m3Surface
    property color surfaceContainer: Colors.m3SurfaceContainer
    property color on_primary: Colors.cfg.on_primary
    property color text: Colors.cfg.text

    property alias color1: root.primary
    property alias color2: root.secondary
    property alias foreground: root.on_primary
    property alias textColor: root.text

    readonly property string currentEnergyMode: PowerProfileService.currentProfile

    readonly property bool isCharging: UPower.displayDevice ? (UPower.displayDevice.state === UPowerDeviceState.Charging) : false
    readonly property bool isPlugged: UPower.displayDevice ? (UPower.displayDevice.state === UPowerDeviceState.Unknown || isCharging) : false

    implicitWidth: 360
    implicitHeight: 420

    function setEnergyMode(modeName) {
        PowerProfileService.setProfile(modeName);
    }

    MenuEntrance {
        id: batteryEntrance

        active: root.visible
        duration: 320
        startOffsetY: 14
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12
        opacity: batteryEntrance.opacity

        transform: Translate {
            y: batteryEntrance.offsetY
        }

        RowLayout {
            id: header

            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "Energy Management"
                font.pixelSize: 16
                font.bold: true
                color: root.textColor
            }

            Item {
                Layout.fillWidth: true
            }
        }

        Rectangle {
            id: statusCard

            readonly property int batteryPercent: UPower.displayDevice ? Math.round(100 * UPower.displayDevice.percentage) : 100

            visible: !root.isPlugged
            anchors.horizontalCenter: parent.horizontalCenter
            Layout.preferredWidth: parent.width
            Layout.preferredHeight: 85
            radius: 14
            color: Qt.alpha(root.textColor, 0)

            RowLayout {
                anchors.fill: parent

                Rectangle {
                    Layout.preferredWidth: parent.width
                    Layout.preferredHeight: parent.height
                    radius: 10
                    color: Qt.alpha(root.textColor, 0.1)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * Math.max(0.05, Math.min(1, statusCard.batteryPercent / 100))
                        radius: 10
                        color: statusCard.batteryPercent > 20 ? root.color1 : Colors.cfg.warning
                    }

                    Text {
                        anchors.leftMargin: 20
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: statusCard.batteryPercent + "%"
                        color: root.background
                        font.pixelSize: 50
                        font.family: "Google Sans"
                    }
                }
            }
        }

        Text {
            text: "Power Profile"
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: Colors.cfg.textSecondary
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                topLeftRadius: Config.m3ClampedCardRadius(height)
                topRightRadius: Config.m3ClampedCardRadius(height)
                bottomLeftRadius: Config.m3SegmentInnerRadius
                bottomRightRadius: Config.m3SegmentInnerRadius
                color: root.currentEnergyMode === "performance"
                    ? Colors.m3SecondaryContainer
                    : (perfItemH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter
                        color: root.currentEnergyMode === "performance" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : Colors.m3SurfaceContainerHigh
                        radius: 20

                        Text {
                            anchors.centerIn: parent
                            text: "rocket_launch"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: root.currentEnergyMode === "performance" ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Performance Mode"
                            font.pixelSize: 13
                            font.family: "Google Sans"
                            font.bold: true
                            color: root.currentEnergyMode === "performance" ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Maximum performance of CPU/GPU"
                            font.family: "Google Sans"
                            font.pixelSize: 10
                            color: root.currentEnergyMode === "performance" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                        }
                    }

                    Text {
                        text: root.currentEnergyMode === "performance" ? "radio_button_checked" : "radio_button_unchecked"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: root.currentEnergyMode === "performance" ? Colors.cfg.primary : Colors.cfg.textSecondary
                    }
                }

                HoverHandler {
                    id: perfItemH
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setEnergyMode("performance")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                radius: Config.m3SegmentInnerRadius
                color: root.currentEnergyMode === "balanced"
                    ? Colors.m3SecondaryContainer
                    : (balItemH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter
                        color: root.currentEnergyMode === "balanced" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : Colors.m3SurfaceContainerHigh
                        radius: 20

                        Text {
                            anchors.centerIn: parent
                            text: "balance"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: root.currentEnergyMode === "balanced" ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Balanced Mode"
                            font.pixelSize: 13
                            font.family: "Google Sans"
                            font.bold: true
                            color: root.currentEnergyMode === "balanced" ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Dynamic and intelligent consumption"
                            font.pixelSize: 10
                            font.family: "Google Sans"
                            color: root.currentEnergyMode === "balanced" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                        }
                    }

                    Text {
                        text: root.currentEnergyMode === "balanced" ? "radio_button_checked" : "radio_button_unchecked"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: root.currentEnergyMode === "balanced" ? Colors.cfg.primary : Colors.cfg.textSecondary
                    }
                }

                HoverHandler {
                    id: balItemH
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setEnergyMode("balanced")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                topLeftRadius: Config.m3SegmentInnerRadius
                topRightRadius: Config.m3SegmentInnerRadius
                bottomLeftRadius: Config.m3ClampedCardRadius(height)
                bottomRightRadius: Config.m3ClampedCardRadius(height)
                color: root.currentEnergyMode === "power-saver"
                    ? Colors.m3SecondaryContainer
                    : (savItemH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter
                        color: root.currentEnergyMode === "power-saver" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : Colors.m3SurfaceContainerHigh
                        radius: 20

                        Text {
                            anchors.centerIn: parent
                            text: "energy_savings_leaf"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: root.currentEnergyMode === "power-saver" ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Power Saver Mode"
                            font.pixelSize: 13
                            font.family: "Google Sans"
                            font.bold: true
                            color: root.currentEnergyMode === "power-saver" ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Reduces consumption for maximum autonomy"
                            font.pixelSize: 10
                            font.family: "Google Sans"
                            color: root.currentEnergyMode === "power-saver" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                        }
                    }

                    Text {
                        text: root.currentEnergyMode === "power-saver" ? "radio_button_checked" : "radio_button_unchecked"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: root.currentEnergyMode === "power-saver" ? Colors.cfg.primary : Colors.cfg.textSecondary
                    }
                }

                HoverHandler {
                    id: savItemH
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setEnergyMode("power-saver")
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
