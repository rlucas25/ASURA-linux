import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Animations
import qs.Asura
import qs.Services

Item {
    id: root

    property color background: Colors.m3Surface
    property color surfaceContainer: Colors.m3SurfaceContainer
    property color primary: Colors.cfg.primary
    property color on_primary: Colors.cfg.on_primary
    property color textColor: Colors.cfg.text
    property color secondary: Colors.cfg.secondary
    property color warning: Colors.cfg.warning
    property color success: Colors.cfg.success

    implicitWidth: 360
    implicitHeight: 460
    clip: true

    MenuEntrance {
        id: btEntrance
        active: root.visible
        duration: 320
        startOffsetY: 14
    }

    onVisibleChanged: {
        if (visible && BluetoothService.bluetoothEnabled) {
            BluetoothService.startScan();
        } else if (!visible && BluetoothService.isScanning) {
            BluetoothService.stopScan();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10
        opacity: btEntrance.opacity
        transform: Translate {
            y: btEntrance.offsetY
        }

        // M3 Header Card (matches Settings > Connected Devices > Bluetooth)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 62
            radius: Config.m3ItemRadius
            color: Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    implicitWidth: 38
                    implicitHeight: 38
                    radius: Config.m3PillRadius(width)
                    color: BluetoothService.bluetoothEnabled
                        ? Colors.m3SecondaryContainer
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                    Text {
                        anchors.centerIn: parent
                        text: BluetoothService.bluetoothEnabled ? "bluetooth" : "bluetooth_disabled"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: BluetoothService.bluetoothEnabled ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: qsTr("Bluetooth")
                        font.family: "Google Sans"
                        font.pixelSize: 15
                        font.bold: true
                        color: Colors.cfg.textBright
                    }

                    Text {
                        Layout.fillWidth: true
                        text: !BluetoothService.bluetoothEnabled
                            ? qsTr("Turned off")
                            : (BluetoothService.hasConnectedDevice
                                ? qsTr("%1 device(s) connected").arg(BluetoothService.connectedDevices.length)
                                : (BluetoothService.isScanning ? qsTr("Scanning for devices...") : qsTr("Ready for connections")))
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: BluetoothService.hasConnectedDevice ? Colors.cfg.primary : Colors.cfg.textSecondary
                        elide: Text.ElideRight
                    }
                }

                // Scan toggle icon button
                Rectangle {
                    visible: BluetoothService.bluetoothEnabled
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: Config.m3PillRadius(width)
                    color: (scanMouse.containsMouse || BluetoothService.isScanning)
                        ? Colors.m3SecondaryContainer
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        id: scanIcon
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 17
                        color: (scanMouse.containsMouse || BluetoothService.isScanning)
                            ? Colors.m3OnSecondaryContainer
                            : Colors.cfg.textBright

                        RotationAnimator {
                            target: scanIcon
                            from: 0
                            to: 360
                            duration: 850
                            loops: Animation.Infinite
                            running: BluetoothService.isScanning
                        }
                    }

                    MouseArea {
                        id: scanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothService.toggleScan()
                    }
                }

                // M3 Switch
                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 24
                    radius: Config.m3PillRadius(height)
                    color: BluetoothService.bluetoothEnabled
                        ? Colors.cfg.primary
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Math.max(0.75, Config.effectiveGeneralOpacity))

                    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: BluetoothService.bluetoothEnabled ? parent.width - width - 3 : 3
                        color: BluetoothService.bluetoothEnabled ? Colors.cfg.on_primary : Colors.cfg.textSecondary

                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothService.togglePower()
                    }
                }
            }
        }

        // Status Banner
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 30
            radius: Config.m3ItemRadius
            visible: BluetoothService.statusMessage !== ""
            color: Qt.alpha(Colors.cfg.primary, 0.16)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Text {
                    text: "info"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Colors.cfg.primary
                }

                Text {
                    Layout.fillWidth: true
                    text: BluetoothService.statusMessage
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.cfg.primary
                    elide: Text.ElideRight
                }
            }
        }

        // Disabled Empty State
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !BluetoothService.bluetoothEnabled

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 10

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 52
                    implicitHeight: 52
                    radius: Config.m3PillRadius(width)
                    color: Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

                    Text {
                        anchors.centerIn: parent
                        text: "bluetooth_disabled"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 26
                        color: Colors.cfg.textSecondary
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Bluetooth is turned off")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Enable Bluetooth above to connect devices")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: Colors.cfg.textSecondary
                }
            }
        }

        // Scrollable Devices Area
        Flickable {
            id: btFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: BluetoothService.bluetoothEnabled
            clip: true
            contentWidth: width
            contentHeight: btContentCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                width: 4
            }

            ColumnLayout {
                id: btContentCol
                width: btFlick.width
                spacing: 8

                // Connected Devices Section
                Text {
                    visible: BluetoothService.connectedDevices.length > 0
                    Layout.leftMargin: 4
                    text: qsTr("Connected")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: Colors.cfg.primary
                }

                Repeater {
                    model: BluetoothService.connectedDevices

                    delegate: Rectangle {
                        id: connCard
                        required property var modelData
                        readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)

                        Layout.fillWidth: true
                        implicitHeight: 56
                        radius: Config.m3ItemRadius
                        color: Colors.m3SecondaryContainer

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: Config.m3PillRadius(width)
                                color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.14)

                                Text {
                                    anchors.centerIn: parent
                                    text: BluetoothService.getDeviceIcon(connCard.modelData.icon, connCard.devName)
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    color: Colors.m3OnSecondaryContainer
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: connCard.devName
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Colors.m3OnSecondaryContainer
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: connCard.modelData.battery !== undefined && connCard.modelData.battery >= 0
                                        ? qsTr("Connected • %1%").arg(connCard.modelData.battery)
                                        : (connCard.modelData.address || qsTr("Connected"))
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.78)
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                implicitWidth: btDiscLbl.implicitWidth + 18
                                implicitHeight: 28
                                radius: Config.m3PillRadius(height)
                                color: btDiscMa.containsMouse
                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.22)
                                    : Qt.alpha(Colors.m3OnSecondaryContainer, 0.12)

                                Text {
                                    id: btDiscLbl
                                    anchors.centerIn: parent
                                    text: qsTr("Disconnect")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: Colors.m3OnSecondaryContainer
                                }

                                MouseArea {
                                    id: btDiscMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothService.disconnectDevice(connCard.modelData.address)
                                }
                            }
                        }
                    }
                }

                // Paired Devices Section
                Text {
                    visible: BluetoothService.pairedDevices.length > 0
                    Layout.topMargin: BluetoothService.connectedDevices.length > 0 ? 4 : 0
                    Layout.leftMargin: 4
                    text: qsTr("Paired Devices")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: Colors.cfg.textSecondary
                }

                Repeater {
                    model: BluetoothService.pairedDevices

                    delegate: Rectangle {
                        id: pairedCard
                        required property var modelData
                        readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)

                        Layout.fillWidth: true
                        implicitHeight: 56
                        radius: Config.m3ItemRadius
                        color: pairedHover.hovered
                            ? Qt.alpha(Colors.m3SurfaceContainerHigh, Math.min(1.0, Config.effectiveGeneralOpacity + 0.08))
                            : Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

                        Behavior on color { ColorAnimation { duration: 140 } }

                        HoverHandler { id: pairedHover }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: Config.m3PillRadius(width)
                                color: Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                Text {
                                    anchors.centerIn: parent
                                    text: BluetoothService.getDeviceIcon(pairedCard.modelData.icon, pairedCard.devName)
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    color: Colors.cfg.textBright
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: pairedCard.devName
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: Colors.cfg.textBright
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: pairedCard.modelData.address || ""
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.textSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                implicitWidth: btConnLbl.implicitWidth + 16
                                implicitHeight: 28
                                radius: Config.m3PillRadius(height)
                                color: btConnMa.containsMouse
                                    ? Colors.m3SecondaryContainer
                                    : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                Text {
                                    id: btConnLbl
                                    anchors.centerIn: parent
                                    text: qsTr("Connect")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: btConnMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                }

                                MouseArea {
                                    id: btConnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothService.connectDevice(pairedCard.modelData.address)
                                }
                            }

                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 28
                                radius: Config.m3PillRadius(width)
                                color: btRemMa.containsMouse
                                    ? Qt.alpha(Colors.cfg.error, 0.22)
                                    : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "delete"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: btRemMa.containsMouse ? Colors.cfg.error : Colors.cfg.textSecondary
                                }

                                MouseArea {
                                    id: btRemMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothService.removeDevice(pairedCard.modelData.address)
                                }
                            }
                        }
                    }
                }

                // Available Devices Section
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: (BluetoothService.connectedDevices.length > 0 || BluetoothService.pairedDevices.length > 0) ? 4 : 0
                    Layout.leftMargin: 4
                    Layout.rightMargin: 4

                    Text {
                        text: qsTr("Available Devices")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        font.bold: true
                        color: Colors.cfg.textSecondary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: BluetoothService.isScanning
                        text: qsTr("Scanning...")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: Colors.cfg.primary
                    }
                }

                Repeater {
                    model: BluetoothService.availableDevices

                    delegate: Rectangle {
                        id: availCard
                        required property var modelData
                        readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)

                        Layout.fillWidth: true
                        implicitHeight: 54
                        radius: Config.m3ItemRadius
                        color: availHover.hovered
                            ? Qt.alpha(Colors.m3SurfaceContainerHigh, Math.min(1.0, Config.effectiveGeneralOpacity + 0.08))
                            : Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

                        Behavior on color { ColorAnimation { duration: 140 } }

                        HoverHandler { id: availHover }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: Config.m3PillRadius(width)
                                color: Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                Text {
                                    anchors.centerIn: parent
                                    text: BluetoothService.getDeviceIcon(availCard.modelData.icon, availCard.devName)
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    color: Colors.cfg.textSecondary
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: availCard.devName
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: Colors.cfg.textBright
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: availCard.modelData.address || ""
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.textSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                implicitWidth: pairLbl.implicitWidth + 16
                                implicitHeight: 28
                                radius: Config.m3PillRadius(height)
                                color: pairMa.containsMouse
                                    ? Colors.cfg.primary
                                    : Colors.m3SecondaryContainer

                                Text {
                                    id: pairLbl
                                    anchors.centerIn: parent
                                    text: qsTr("Pair")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: pairMa.containsMouse ? Colors.cfg.on_primary : Colors.m3OnSecondaryContainer
                                }

                                MouseArea {
                                    id: pairMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothService.pairDevice(availCard.modelData.address)
                                }
                            }
                        }
                    }
                }

                // Empty Available State
                Text {
                    visible: BluetoothService.availableDevices.length === 0
                        && BluetoothService.pairedDevices.length === 0
                        && BluetoothService.connectedDevices.length === 0
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 24
                    text: BluetoothService.isScanning ? qsTr("Searching for nearby devices...") : qsTr("No Bluetooth devices found")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: Colors.cfg.textSecondary
                }
            }
        }
    }
}
