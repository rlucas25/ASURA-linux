import "../Components"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Animations
import qs.Asura
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property string confirmForgetAddress: ""

    Layout.fillWidth: true
    spacing: 22

    Connections {
        target: BluetoothService
        function onBluetoothEnabledChanged() {
            if (!BluetoothService.bluetoothEnabled)
                subRoot.confirmForgetAddress = "";
        }
    }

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

    // Connected Devices Card (aligned with WifiSubpage connected card)
    SettingCard {
        visible: BluetoothService.bluetoothEnabled && BluetoothService.connectedDevices.length > 0

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: BluetoothService.connectedDevices

                delegate: ColumnLayout {
                    id: connItem
                    required property var modelData
                    readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)
                    readonly property bool confirmOpen: subRoot.confirmForgetAddress !== "" && subRoot.confirmForgetAddress === connItem.modelData.address

                    Layout.fillWidth: true
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: 42
                            implicitHeight: 42
                            radius: Config.m3PillRadius(width)
                            color: Colors.m3SecondaryContainer

                            Text {
                                anchors.centerIn: parent
                                text: BluetoothService.getDeviceIcon(connItem.modelData.icon, connItem.devName)
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 20
                                color: Colors.m3OnSecondaryContainer
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: connItem.devName
                                font.family: "Google Sans"
                                font.pixelSize: 14
                                font.bold: true
                                color: Colors.cfg.textBright
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Text {
                                Layout.fillWidth: true
                                readonly property int btPct: BluetoothService.getDeviceBatteryPercent(connItem.modelData)
                                text: [
                                    qsTr("Connected"),
                                    btPct >= 0 ? (btPct + "%") : "",
                                    connItem.modelData.address || ""
                                ].filter(function(x) { return x && x !== ""; }).join(" • ")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                color: Colors.cfg.textSecondary
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        Row {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 8

                            SettingButton {
                                text: qsTr("Disconnect")
                                icon: "link_off"
                                variant: "secondary"
                                compact: true
                                onClicked: {
                                    if (connItem.confirmOpen)
                                        subRoot.confirmForgetAddress = "";
                                    BluetoothService.disconnectDevice(connItem.modelData.address);
                                }
                            }

                            SettingButton {
                                text: qsTr("Forget")
                                icon: "delete"
                                variant: "danger"
                                compact: true
                                onClicked: subRoot.confirmForgetAddress = connItem.confirmOpen ? "" : connItem.modelData.address
                            }
                        }
                    }

                    // Inline Forget confirmation strip (Cancel / Confirm)
                    Item {
                        Layout.fillWidth: true
                        Layout.topMargin: connItem.confirmOpen ? 10 : 0
                        implicitHeight: connItem.confirmOpen ? 34 : 0
                        opacity: connItem.confirmOpen ? 1.0 : 0.0
                        visible: implicitHeight > 0.5
                        clip: true

                        Behavior on implicitHeight {
                            NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            NumberAnimation { duration: Motion.dur(140); easing.type: Easing.OutCubic }
                        }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: qsTr("Forget device?")
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Colors.cfg.textSecondary
                                elide: Text.ElideRight
                            }

                            SettingButton {
                                text: qsTr("Cancel")
                                variant: "secondary"
                                compact: true
                                onClicked: subRoot.confirmForgetAddress = ""
                            }

                            SettingButton {
                                text: qsTr("Confirm")
                                variant: "danger"
                                compact: true
                                onClicked: {
                                    subRoot.confirmForgetAddress = "";
                                    BluetoothService.removeDevice(connItem.modelData.address);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Paired Devices Card (aligned with WifiSubpage network list)
    SettingCard {
        visible: BluetoothService.bluetoothEnabled && BluetoothService.pairedDevices.length > 0

        Text {
            text: qsTr("Paired Devices")
            font.family: "Google Sans"
            font.pixelSize: 14
            font.bold: true
            color: Colors.cfg.textBright
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: BluetoothService.pairedDevices

                delegate: Rectangle {
                    id: pairedRow
                    required property var modelData
                    readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)
                    readonly property bool isConfirmingForget: subRoot.confirmForgetAddress !== "" && subRoot.confirmForgetAddress === pairedRow.modelData.address

                    Layout.fillWidth: true
                    implicitHeight: pairedRowCol.implicitHeight + 18
                    radius: Config.m3ItemRadius
                    color: pairedRowHover.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.07) : Colors.m3SurfaceContainerHigh
                    clip: true

                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on implicitHeight {
                        NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
                    }

                    HoverHandler { id: pairedRowHover }

                    ColumnLayout {
                        id: pairedRowCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                Layout.alignment: Qt.AlignVCenter
                                text: BluetoothService.getDeviceIcon(pairedRow.modelData.icon, pairedRow.devName)
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 19
                                color: Colors.cfg.primary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: pairedRow.devName
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Colors.cfg.textBright
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: [
                                        qsTr("Paired"),
                                        pairedRow.modelData.address || ""
                                    ].filter(function(x) { return x && x !== ""; }).join(" • ")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.textSecondary
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }

                            SettingButton {
                                Layout.alignment: Qt.AlignVCenter
                                text: BluetoothService.connectingAddress === pairedRow.modelData.address ? qsTr("Connecting...") : qsTr("Connect")
                                variant: "primary"
                                compact: true
                                disabled: BluetoothService.connectingAddress === pairedRow.modelData.address
                                onClicked: {
                                    subRoot.confirmForgetAddress = "";
                                    BluetoothService.connectDevice(pairedRow.modelData.address);
                                }
                            }

                            SettingButton {
                                Layout.alignment: Qt.AlignVCenter
                                text: qsTr("Forget")
                                icon: "delete"
                                variant: "danger"
                                compact: true
                                onClicked: subRoot.confirmForgetAddress = pairedRow.isConfirmingForget ? "" : pairedRow.modelData.address
                            }
                        }

                        // Inline Forget confirmation strip (Cancel / Confirm)
                        RowLayout {
                            visible: pairedRow.isConfirmingForget
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: qsTr("Forget device?")
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Colors.cfg.textSecondary
                                elide: Text.ElideRight
                            }

                            SettingButton {
                                text: qsTr("Cancel")
                                variant: "secondary"
                                compact: true
                                onClicked: subRoot.confirmForgetAddress = ""
                            }

                            SettingButton {
                                text: qsTr("Confirm")
                                variant: "danger"
                                compact: true
                                onClicked: {
                                    subRoot.confirmForgetAddress = "";
                                    BluetoothService.removeDevice(pairedRow.modelData.address);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Available Devices Card (aligned with WifiSubpage Available Networks)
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
                    id: availRow
                    required property var modelData
                    readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)

                    Layout.fillWidth: true
                    implicitHeight: availRowCol.implicitHeight + 18
                    radius: Config.m3ItemRadius
                    color: availRowHover.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.07) : Colors.m3SurfaceContainerHigh

                    Behavior on color { ColorAnimation { duration: 150 } }

                    HoverHandler { id: availRowHover }

                    ColumnLayout {
                        id: availRowCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                Layout.alignment: Qt.AlignVCenter
                                text: BluetoothService.getDeviceIcon(availRow.modelData.icon, availRow.devName)
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 19
                                color: Colors.cfg.primary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: availRow.devName
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Colors.cfg.textBright
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: availRow.modelData.address || ""
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.textSecondary
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }

                            SettingButton {
                                Layout.alignment: Qt.AlignVCenter
                                text: BluetoothService.connectingAddress === availRow.modelData.address ? qsTr("Pairing...") : qsTr("Pair")
                                variant: "primary"
                                compact: true
                                disabled: BluetoothService.connectingAddress === availRow.modelData.address
                                onClicked: BluetoothService.pairDevice(availRow.modelData.address)
                            }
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
