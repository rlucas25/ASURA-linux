import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property string ssidInput: WifiService.hotspotSsid !== "" ? WifiService.hotspotSsid : "Asura-Hotspot"
    property string passwordInput: "asura1234"
    property bool showPassword: false

    Layout.fillWidth: true
    spacing: 22

    Component.onCompleted: {
        WifiService.refresh();
    }

    SettingCard {
        SettingToggle {
            icon: "wifi_tethering"
            title: qsTr("Wi-Fi Hotspot")
            description: WifiService.hotspotActive
                ? qsTr("Active • Broadcasting '%1'").arg(WifiService.hotspotSsid || subRoot.ssidInput)
                : qsTr("Create a wireless access point using your Wi-Fi adapter")
            checked: WifiService.hotspotActive
            onToggled: (newState) => {
                if (newState) {
                    if (subRoot.ssidInput.trim() === "") {
                        root.showToast(qsTr("Enter a network name (SSID)"), "error");
                        return;
                    }
                    if (subRoot.passwordInput.trim().length < 8) {
                        root.showToast(qsTr("Password must be at least 8 characters"), "error");
                        return;
                    }
                    WifiService.startHotspot(subRoot.ssidInput.trim(), subRoot.passwordInput.trim());
                } else {
                    WifiService.stopHotspot();
                }
            }
        }
    }

    SettingCard {
        Text {
            text: qsTr("Hotspot Configuration")
            font.family: "Google Sans"
            font.pixelSize: 14
            font.bold: true
            color: Colors.cfg.textBright
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                text: qsTr("Network Name (SSID)")
                font.family: "Google Sans"
                font.pixelSize: 12
                color: Colors.cfg.textSecondary
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: Config.m3PillRadius(height)
                color: Colors.m3SurfaceContainerHigh

                TextInput {
                    id: ssidEdit
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    color: Colors.cfg.textBright
                    selectByMouse: true
                    text: subRoot.ssidInput
                    onTextChanged: subRoot.ssidInput = text
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                text: qsTr("Password (minimum 8 characters)")
                font.family: "Google Sans"
                font.pixelSize: 12
                color: Colors.cfg.textSecondary
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: Config.m3PillRadius(height)
                    color: Colors.m3SurfaceContainerHigh

                    TextInput {
                        id: pwdEdit
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: subRoot.showPassword ? TextInput.Normal : TextInput.Password
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        color: Colors.cfg.textBright
                        selectByMouse: true
                        text: subRoot.passwordInput
                        onTextChanged: subRoot.passwordInput = text
                    }
                }

                SettingButton {
                    text: subRoot.showPassword ? qsTr("Hide") : qsTr("Show")
                    icon: subRoot.showPassword ? "visibility_off" : "visibility"
                    variant: "secondary"
                    compact: true
                    onClicked: subRoot.showPassword = !subRoot.showPassword
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                visible: WifiService.statusMessage !== ""
                text: WifiService.statusMessage
                font.family: "Google Sans"
                font.pixelSize: 12
                color: WifiService.isError ? Colors.cfg.error : Colors.cfg.primary
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Item {
                visible: WifiService.statusMessage === ""
                Layout.fillWidth: true
            }

            SettingButton {
                text: WifiService.hotspotActive ? qsTr("Restart Hotspot") : qsTr("Start Hotspot")
                icon: "wifi_tethering"
                variant: "primary"
                compact: true
                onClicked: {
                    if (subRoot.ssidInput.trim() === "" || subRoot.passwordInput.trim().length < 8) {
                        root.showToast(qsTr("Provide SSID and at least 8-character password"), "error");
                        return;
                    }
                    WifiService.startHotspot(subRoot.ssidInput.trim(), subRoot.passwordInput.trim());
                }
            }
        }
    }
}

