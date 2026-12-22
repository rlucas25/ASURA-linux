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

    property string passwordPromptSsid: ""
    property string passwordInputText: ""
    property string confirmForgetSsid: ""

    Layout.fillWidth: true
    spacing: 22

    Component.onCompleted: {
        WifiService.refresh();
    }

    Connections {
        target: WifiService
        function onWifiEnabledChanged() {
            if (!WifiService.wifiEnabled)
                subRoot.confirmForgetSsid = "";
        }
        function onActiveSsidChanged() {
            subRoot.confirmForgetSsid = "";
        }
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
        id: activeWifiCard
        visible: WifiService.connected

        readonly property bool confirmOpen: subRoot.confirmForgetSsid !== "" && subRoot.confirmForgetSsid === WifiService.activeSsid

        ColumnLayout {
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
                        text: WifiService.getSignalIcon(WifiService.activeSignal, true)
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
                        text: WifiService.activeSsid
                        font.family: "Google Sans"
                        font.pixelSize: 14
                        font.bold: true
                        color: Colors.cfg.textBright
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    Text {
                        Layout.fillWidth: true
                        text: [
                            WifiService.activeSignal + "%",
                            WifiService.activeBand,
                            WifiService.activeIp,
                            WifiService.activeSecurity || qsTr("Open")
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
                            subRoot.confirmForgetSsid = "";
                            WifiService.disconnect();
                        }
                    }

                    SettingButton {
                        text: qsTr("Forget")
                        icon: "delete"
                        variant: "danger"
                        compact: true
                        onClicked: subRoot.confirmForgetSsid = activeWifiCard.confirmOpen ? "" : WifiService.activeSsid
                    }
                }
            }

            // Inline Forget confirmation strip (Cancel / Confirm)
            Item {
                Layout.fillWidth: true
                Layout.topMargin: activeWifiCard.confirmOpen ? 10 : 0
                implicitHeight: activeWifiCard.confirmOpen ? 34 : 0
                opacity: activeWifiCard.confirmOpen ? 1.0 : 0.0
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
                        text: qsTr("Forget network?")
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
                        onClicked: subRoot.confirmForgetSsid = ""
                    }

                    SettingButton {
                        text: qsTr("Confirm")
                        variant: "danger"
                        compact: true
                        onClicked: {
                            subRoot.confirmForgetSsid = "";
                            WifiService.forget(WifiService.activeSsid);
                        }
                    }
                }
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
                    readonly property bool isConfirmingForget: subRoot.confirmForgetSsid !== "" && subRoot.confirmForgetSsid === modelData.ssid

                    Layout.fillWidth: true
                    implicitHeight: netRowCol.implicitHeight + 18
                    radius: Config.m3ItemRadius
                    color: isPrompting
                        ? Colors.m3SecondaryContainer
                        : (netHover.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.07) : Colors.m3SurfaceContainerHigh)
                    clip: true

                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on implicitHeight {
                        NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
                    }

                    HoverHandler { id: netHover }

                    ColumnLayout {
                        id: netRowCol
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
                                text: WifiService.getSignalIcon(netRow.modelData.signal, true)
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
                                    text: netRow.modelData.ssid
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Colors.cfg.textBright
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    Layout.fillWidth: true
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: [
                                        netRow.modelData.signal + "%",
                                        netRow.modelData.band,
                                        netRow.modelData.saved ? qsTr("Saved") : (netRow.modelData.secure ? (netRow.modelData.security || qsTr("Secured")) : qsTr("Open"))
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
                                text: WifiService.connectingSsid === netRow.modelData.ssid ? qsTr("Connecting...") : qsTr("Connect")
                                variant: "primary"
                                compact: true
                                disabled: WifiService.connectingSsid === netRow.modelData.ssid
                                onClicked: {
                                    subRoot.confirmForgetSsid = "";
                                    if (netRow.modelData.saved || !netRow.modelData.secure) {
                                        subRoot.passwordPromptSsid = "";
                                        WifiService.connect(netRow.modelData.ssid, "", false);
                                    } else {
                                        subRoot.passwordPromptSsid = netRow.modelData.ssid;
                                        subRoot.passwordInputText = "";
                                    }
                                }
                            }

                            SettingButton {
                                visible: netRow.modelData.saved
                                Layout.alignment: Qt.AlignVCenter
                                text: qsTr("Forget")
                                icon: "delete"
                                variant: "danger"
                                compact: true
                                onClicked: {
                                    subRoot.passwordPromptSsid = "";
                                    subRoot.confirmForgetSsid = netRow.isConfirmingForget ? "" : netRow.modelData.ssid;
                                }
                            }
                        }

                        // Inline Forget confirmation strip for saved networks
                        RowLayout {
                            visible: netRow.isConfirmingForget
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: qsTr("Forget network?")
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
                                onClicked: subRoot.confirmForgetSsid = ""
                            }

                            SettingButton {
                                text: qsTr("Confirm")
                                variant: "danger"
                                compact: true
                                onClicked: {
                                    subRoot.confirmForgetSsid = "";
                                    WifiService.forget(netRow.modelData.ssid);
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

