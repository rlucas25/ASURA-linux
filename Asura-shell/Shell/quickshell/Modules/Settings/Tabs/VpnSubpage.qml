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

    Component.onCompleted: {
        WifiService.refreshVpns();
    }

    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: qsTr("VPN & WireGuard Profiles")
                    font.family: "Google Sans"
                    font.pixelSize: 14
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Text {
                    text: qsTr("Connections configured in NetworkManager")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: Colors.cfg.textSecondary
                }
            }

            SettingButton {
                text: qsTr("Refresh")
                icon: "refresh"
                variant: "secondary"
                compact: true
                onClicked: WifiService.refreshVpns()
            }
        }

        Text {
            visible: WifiService.statusMessage !== ""
            text: WifiService.statusMessage
            font.family: "Google Sans"
            font.pixelSize: 12
            color: WifiService.isError ? Colors.cfg.error : Colors.cfg.primary
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: WifiService.vpnConnections || []

                delegate: Rectangle {
                    required property var modelData

                    Layout.fillWidth: true
                    implicitHeight: 62
                    radius: Config.m3ItemRadius
                    color: modelData.active ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Rectangle {
                            implicitWidth: 38
                            implicitHeight: 38
                            radius: Config.m3PillRadius(width)
                            color: modelData.active ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : Colors.m3IconContainer

                            Text {
                                anchors.centerIn: parent
                                text: "vpn_lock"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 18
                                color: modelData.active ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: modelData.name
                                font.family: "Google Sans"
                                font.pixelSize: 13
                                font.bold: true
                                color: Colors.cfg.textBright
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: (modelData.type || "vpn").toUpperCase() + (modelData.active ? qsTr(" • Connected") : qsTr(" • Disconnected"))
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                color: modelData.active ? Colors.cfg.primary : Colors.cfg.textSecondary
                            }
                        }

                        SettingButton {
                            text: modelData.active ? qsTr("Disconnect") : qsTr("Connect")
                            variant: modelData.active ? "secondary" : "primary"
                            compact: true
                            disabled: WifiService.vpnBusy
                            onClicked: WifiService.toggleVpn(modelData.name, !modelData.active)
                        }
                    }
                }
            }

            Text {
                visible: !WifiService.vpnConnections || WifiService.vpnConnections.length === 0
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("No VPN or WireGuard profiles found in NetworkManager.\nImport a profile with nmcli or nm-connection-editor to manage it here.")
                font.family: "Google Sans"
                font.pixelSize: 12
                lineHeight: 1.4
                color: Colors.cfg.textSecondary
                wrapMode: Text.Wrap
                topPadding: 14
                bottomPadding: 14
            }
        }
    }
}

