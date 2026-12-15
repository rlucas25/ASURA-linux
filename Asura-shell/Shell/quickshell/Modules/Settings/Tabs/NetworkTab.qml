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

    Component.onCompleted: {
        WifiService.refresh();
        WifiService.refreshVpns();
        WifiService.refreshDns();
    }

    SettingSectionHeader {
        icon: "wifi"
        title: qsTr("Network")
        description: qsTr("Manage Wi-Fi, airplane mode, hotspot, VPN, and DNS configuration")
    }

    SettingCard {
        SettingToggle {
            icon: "airplanemode_active"
            title: qsTr("Airplane Mode")
            description: qsTr("Disable all wireless radios (Wi-Fi, Bluetooth, and WWAN)")
            checked: WifiService.airplaneMode
            onToggled: (newState) => {
                WifiService.setAirplaneMode(newState);
                root.showToast(newState ? qsTr("Enabling Airplane Mode...") : qsTr("Disabling Airplane Mode..."), "airplanemode_active");
            }
        }
    }

    SettingNavGroup {
        SettingNavItem {
            icon: WifiService.getNetworkIcon()
            title: qsTr("Wi-Fi")
            description: WifiService.connected
                ? qsTr("Connected to %1").arg(WifiService.activeSsid)
                : (WifiService.wifiEnabled ? qsTr("Enabled • Not connected") : qsTr("Disabled"))
            statusText: WifiService.connected ? (WifiService.activeSignal + "%") : (WifiService.wifiEnabled ? qsTr("On") : qsTr("Off"))
            statusAccent: WifiService.connected
            onClicked: root.pushSubpage("wifi", qsTr("Wi-Fi"), "wifi")
        }

        SettingNavItem {
            icon: "wifi_tethering"
            title: qsTr("Hotspot")
            description: WifiService.hotspotActive
                ? qsTr("Broadcasting '%1'").arg(WifiService.hotspotSsid)
                : qsTr("Share your internet connection via Wi-Fi")
            statusText: WifiService.hotspotActive ? qsTr("Active") : qsTr("Off")
            statusAccent: WifiService.hotspotActive
            onClicked: root.pushSubpage("hotspot", qsTr("Hotspot"), "wifi_tethering")
        }

        SettingNavItem {
            icon: "vpn_lock"
            title: qsTr("VPN")
            description: qsTr("Manage NetworkManager VPN & WireGuard tunnels")
            statusText: {
                var active = (WifiService.vpnConnections || []).filter(function(v) { return v.active; });
                return active.length > 0 ? active[0].name : qsTr("Off");
            }
            statusAccent: (WifiService.vpnConnections || []).some(function(v) { return v.active; })
            onClicked: root.pushSubpage("vpn", qsTr("VPN"), "vpn_lock")
        }

        SettingNavItem {
            icon: "dns"
            title: qsTr("DNS")
            description: WifiService.dnsConnection
                ? qsTr("Connection: %1").arg(WifiService.dnsConnection)
                : qsTr("Configure custom DNS servers")
            statusText: WifiService.dnsAuto
                ? qsTr("Auto")
                : (WifiService.dnsConfigured.length > 0 ? WifiService.dnsConfigured[0] : qsTr("Custom"))
            statusAccent: !WifiService.dnsAuto
            showDivider: false
            onClicked: root.pushSubpage("dns", qsTr("DNS"), "dns")
        }
    }

    SettingCard {
        visible: WifiService.ethernetConnected

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                implicitWidth: 38
                implicitHeight: 38
                radius: 19
                color: Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: "lan"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 19
                    color: Colors.cfg.primary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: WifiService.ethernetName || qsTr("Wired Ethernet")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Text {
                    text: WifiService.ethernetIp ? (qsTr("Connected • ") + WifiService.ethernetIp) : qsTr("Connected")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: Colors.cfg.textSecondary
                }
            }
        }
    }
}

