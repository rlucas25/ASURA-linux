import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    Layout.fillWidth: true
    spacing: 22

    SettingCard {
        SettingToggle {
            icon: BluetoothService.bluetoothEnabled ? "bluetooth" : "bluetooth_disabled"
            title: qsTr("Bluetooth")
            description: BluetoothService.hasConnectedDevice
                ? qsTr("%1 device(s) connected").arg(BluetoothService.connectedDevices.length)
                : (BluetoothService.bluetoothEnabled ? qsTr("Discoverable and ready for connections") : qsTr("Bluetooth adapter is turned off"))
            checked: BluetoothService.bluetoothEnabled
            onToggled: BluetoothService.togglePower()
        }
    }

    SettingCard {
        visible: BluetoothService.bluetoothEnabled && BluetoothService.connectedDevices.length > 0

        Text {
            text: qsTr("Connected")
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: Colors.cfg.primary
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: BluetoothService.connectedDevices

                delegate: Rectangle {
                    required property var modelData
                    readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)

                    Layout.fillWidth: true
                    implicitHeight: 58
                    radius: Config.m3ItemRadius
                    color: Colors.m3SecondaryContainer

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: BluetoothService.getDeviceIcon(modelData.icon, devName)
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: Colors.cfg.primary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: devName
                                font.family: "Google Sans"
                                font.pixelSize: 13
                                font.bold: true
                                color: Colors.cfg.textBright
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.address || ""
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                color: Colors.cfg.textSecondary
                            }
                        }

                        SettingButton {
                            text: qsTr("Disconnect")
                            variant: "secondary"
                            compact: true
                            onClicked: BluetoothService.disconnectDevice(modelData.address)
                        }
                    }
                }
            }
        }
    }

    SettingCard {
        visible: BluetoothService.bluetoothEnabled && BluetoothService.pairedDevices.length > 0

        Text {
            text: qsTr("Paired Devices")
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: Colors.cfg.textBright
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: BluetoothService.pairedDevices

                delegate: Rectangle {
                    required property var modelData
                    readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)

                    Layout.fillWidth: true
                    implicitHeight: 58
                    radius: Config.m3ItemRadius
                    color: Colors.m3SurfaceContainerHigh

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: BluetoothService.getDeviceIcon(modelData.icon, devName)
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: Colors.cfg.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: devName
                                font.family: "Google Sans"
                                font.pixelSize: 13
                                font.bold: true
                                color: Colors.cfg.textBright
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.address || ""
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                color: Colors.cfg.textSecondary
                            }
                        }

                        SettingButton {
                            text: qsTr("Forget")
                            variant: "secondary"
                            compact: true
                            onClicked: BluetoothService.removeDevice(modelData.address)
                        }

                        SettingButton {
                            text: BluetoothService.connectingAddress === modelData.address ? qsTr("Connecting...") : qsTr("Connect")
                            variant: "primary"
                            compact: true
                            disabled: BluetoothService.connectingAddress === modelData.address
                            onClicked: BluetoothService.connectDevice(modelData.address)
                        }
                    }
                }
            }
        }
    }

    SettingCard {
        visible: BluetoothService.bluetoothEnabled

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Available Devices")
                font.family: "Google Sans"
                font.pixelSize: 14
                font.bold: true
                color: Colors.cfg.textBright
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: BluetoothService.statusMessage !== ""
                text: BluetoothService.statusMessage
                font.family: "Google Sans"
                font.pixelSize: 11
                color: Colors.cfg.primary
            }

            SettingButton {
                text: BluetoothService.isScanning ? qsTr("Stop Scan") : qsTr("Scan")
                icon: BluetoothService.isScanning ? "stop" : "bluetooth_searching"
                variant: BluetoothService.isScanning ? "primary" : "secondary"
                compact: true
                onClicked: BluetoothService.toggleScan()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: BluetoothService.availableDevices

                delegate: Rectangle {
                    required property var modelData
                    readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)

                    Layout.fillWidth: true
                    implicitHeight: 56
                    radius: Config.m3ItemRadius
                    color: Colors.m3SurfaceContainerHigh

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: BluetoothService.getDeviceIcon(modelData.icon, devName)
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 19
                            color: Colors.cfg.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: devName
                                font.family: "Google Sans"
                                font.pixelSize: 13
                                font.bold: true
                                color: Colors.cfg.textBright
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.address || ""
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                color: Colors.cfg.textSecondary
                            }
                        }

                        SettingButton {
                            text: BluetoothService.connectingAddress === modelData.address ? qsTr("Pairing...") : qsTr("Pair")
                            variant: "primary"
                            compact: true
                            disabled: BluetoothService.connectingAddress === modelData.address
                            onClicked: BluetoothService.pairDevice(modelData.address)
                        }
                    }
                }
            }

            Text {
                visible: BluetoothService.availableDevices.length === 0
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: BluetoothService.isScanning ? qsTr("Scanning for nearby Bluetooth devices...") : qsTr("Click Scan to discover new devices.")
                font.family: "Google Sans"
                font.pixelSize: 12
                color: Colors.cfg.textSecondary
                topPadding: 10
                bottomPadding: 10
            }
        }
    }
}

