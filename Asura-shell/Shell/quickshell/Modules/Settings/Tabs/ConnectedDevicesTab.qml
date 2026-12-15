import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

ColumnLayout {
    id: tabRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    Layout.fillWidth: true
    spacing: 22

    SettingSectionHeader {
        icon: "devices"
        title: qsTr("Connected devices")
        description: qsTr("Bluetooth peripherals, nearby sharing, and multi-device synchronization")
    }

    SettingNavGroup {
        SettingNavItem {
            icon: BluetoothService.bluetoothEnabled ? "bluetooth" : "bluetooth_disabled"
            title: qsTr("Bluetooth")
            description: BluetoothService.hasConnectedDevice
                ? qsTr("Connected to %1").arg(BluetoothService.activeDeviceName)
                : (BluetoothService.bluetoothEnabled ? qsTr("Enabled • Ready to pair") : qsTr("Disabled"))
            statusText: BluetoothService.hasConnectedDevice
                ? qsTr("%1 connected").arg(BluetoothService.connectedDevices.length)
                : (BluetoothService.bluetoothEnabled ? qsTr("On") : qsTr("Off"))
            statusAccent: BluetoothService.hasConnectedDevice
            onClicked: root.pushSubpage("bluetooth", qsTr("Bluetooth"), "bluetooth")
        }

        SettingNavItem {
            icon: "share"
            title: qsTr("Asura share")
            description: qsTr("Send files and links quickly to nearby devices")
            isInConstruction: true
            onClicked: root.pushSubpage("asura_share", qsTr("Asura share"), "share")
        }

        SettingNavItem {
            icon: "sync"
            title: qsTr("Asura sync")
            description: qsTr("Sync clipboard, notifications, and shell preferences across devices")
            isInConstruction: true
            showDivider: false
            onClicked: root.pushSubpage("asura_sync", qsTr("Asura sync"), "sync")
        }
    }
}

