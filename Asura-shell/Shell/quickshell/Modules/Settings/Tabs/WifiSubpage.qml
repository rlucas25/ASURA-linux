import "../Components"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Asura
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property string passwordPromptSsid: ""
    property string passwordInputText: ""

    Layout.fillWidth: true
    spacing: 22

    Component.onCompleted: {
        WifiService.refresh();
    }

    SettingCard {
        SettingToggle {
            icon: WifiService.wifiEnabled ? "wifi" : "wifi_off"
            title: qsTr("Wi-Fi")
            description: WifiService.connected
                ? qsTr("Connected to %1 (%2)").arg(WifiService.activeSsid).arg(WifiService.activeIp || WifiService.activeBand)
                : (WifiService.wifiEnabled ? qsTr("Searching for wireless networks") : qsTr("Wireless radio is turned off"))
            checked: WifiService.wifiEnabled
            onToggled: (newState) => {
                WifiService.toggleWifi(newState);
            }
        }
    }

    SettingCard {
        visible: WifiService.connected

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                implicitWidth: 42
                implicitHeight: 42
                radius: Config.m3PillRadius(width)
                color: Colors.m3SecondaryContainer

                Text {
                    anchors.centerIn: parent
                    text: WifiService.getSignalIcon(WifiService.activeSignal, true)
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 20
                    color: Colors.m3OnSecondaryContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: WifiService.activeSsid
                    font.family: "Google Sans"
                    font.pixelSize: 14
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Text {
                    text: [
                        WifiService.activeSignal + "%",
                        WifiService.activeBand,
                        WifiService.activeIp,
                        WifiService.activeSecurity || qsTr("Open")
                    ].filter(function(x) { return x && x !== ""; }).join(" • ")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: Colors.cfg.textSecondary
                }
            }

            SettingButton {
                text: qsTr("Disconnect")
                icon: "link_off"
                variant: "secondary"
                compact: true
                onClicked: WifiService.disconnect()
            }

            SettingButton {
                text: qsTr("Forget")
                icon: "delete"
                variant: "danger"
                compact: true
                onClicked: WifiService.forget(WifiService.activeSsid)
            }
        }
    }

    SettingCard {
        visible: WifiService.wifiEnabled

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: qsTr("Available Networks")
                font.family: "Google Sans"
                font.pixelSize: 14
                font.bold: true
                color: Colors.cfg.textBright
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: WifiService.statusMessage !== ""
                text: WifiService.statusMessage
                font.family: "Google Sans"
                font.pixelSize: 11
                color: WifiService.isError ? Colors.cfg.error : Colors.cfg.primary
            }

            SettingButton {
                text: WifiService.isScanning ? qsTr("Scanning...") : qsTr("Rescan")
                icon: "refresh"
                variant: "secondary"
                compact: true
                disabled: WifiService.isScanning
                onClicked: WifiService.rescan()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: (WifiService.networks || []).filter(function(n) { return !n.active; })

                delegate: Rectangle {
                    id: netRow
                    required property var modelData
                    readonly property bool isPrompting: subRoot.passwordPromptSsid === modelData.ssid

                    Layout.fillWidth: true
                    implicitHeight: netRowCol.implicitHeight + 18
                    radius: Config.m3ItemRadius
                    color: isPrompting
                        ? Colors.m3SecondaryContainer
                        : (netHover.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.07) : Colors.m3SurfaceContainerHigh)

                    Behavior on color { ColorAnimation { duration: 150 } }

                    HoverHandler { id: netHover }

                    ColumnLayout {
                        id: netRowCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: WifiService.getSignalIcon(netRow.modelData.signal, true)
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 19
                                color: Colors.cfg.primary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: netRow.modelData.ssid
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Colors.cfg.textBright
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: [
                                        netRow.modelData.signal + "%",
                                        netRow.modelData.band,
                                        netRow.modelData.saved ? qsTr("Saved") : (netRow.modelData.secure ? (netRow.modelData.security || qsTr("Secured")) : qsTr("Open"))
                                    ].filter(function(x) { return x && x !== ""; }).join(" • ")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.textSecondary
                                }
                            }

                            SettingButton {
                                visible: netRow.modelData.saved
                                text: qsTr("Forget")
                                variant: "secondary"
                                compact: true
                                onClicked: WifiService.forget(netRow.modelData.ssid)
                            }

                            SettingButton {
                                text: WifiService.connectingSsid === netRow.modelData.ssid ? qsTr("Connecting...") : qsTr("Connect")
                                variant: "primary"
                                compact: true
                                disabled: WifiService.connectingSsid === netRow.modelData.ssid
                                onClicked: {
                                    if (netRow.modelData.saved || !netRow.modelData.secure) {
                                        subRoot.passwordPromptSsid = "";
                                        WifiService.connect(netRow.modelData.ssid, "", false);
                                    } else {
                                        subRoot.passwordPromptSsid = netRow.modelData.ssid;
                                        subRoot.passwordInputText = "";
                                    }
                                }
                            }
                        }

                        RowLayout {
                            visible: netRow.isPrompting
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 38
                                radius: Config.m3PillRadius(height)
                                color: Colors.m3Surface

                                TextInput {
                                    id: pwdInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    verticalAlignment: TextInput.AlignVCenter
                                    echoMode: TextInput.Password
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    color: Colors.cfg.textBright
                                    selectByMouse: true
                                    text: subRoot.passwordInputText
                                    onTextChanged: subRoot.passwordInputText = text
                                    onAccepted: {
                                        WifiService.connect(netRow.modelData.ssid, subRoot.passwordInputText, false);
                                        subRoot.passwordPromptSsid = "";
                                    }

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: !pwdInput.text
                                        text: qsTr("Enter Wi-Fi password...")
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        color: Colors.cfg.base04
                                    }
                                }
                            }

                            SettingButton {
                                text: qsTr("Join")
                                variant: "primary"
                                compact: true
                                onClicked: {
                                    WifiService.connect(netRow.modelData.ssid, subRoot.passwordInputText, false);
                                    subRoot.passwordPromptSsid = "";
                                }
                            }

                            SettingButton {
                                text: qsTr("Cancel")
                                variant: "secondary"
                                compact: true
                                onClicked: subRoot.passwordPromptSsid = ""
                            }
                        }
                    }
                }
            }

            Text {
                visible: ((WifiService.networks || []).filter(function(n) { return !n.active; }).length === 0)
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: WifiService.isScanning ? qsTr("Scanning nearby networks...") : qsTr("No other Wi-Fi networks found.")
                font.family: "Google Sans"
                font.pixelSize: 12
                color: Colors.cfg.textSecondary
                topPadding: 10
                bottomPadding: 10
            }
        }
    }
}

