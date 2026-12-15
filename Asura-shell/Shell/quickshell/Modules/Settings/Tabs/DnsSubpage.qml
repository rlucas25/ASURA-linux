import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property string customDnsInput: ""

    readonly property var dnsPresets: [
        { "id": "auto", "label": qsTr("Automatic (DHCP)"), "servers": "auto" },
        { "id": "cloudflare", "label": "Cloudflare (1.1.1.1)", "servers": "1.1.1.1 1.0.0.1" },
        { "id": "google", "label": "Google (8.8.8.8)", "servers": "8.8.8.8 8.8.4.4" },
        { "id": "quad9", "label": "Quad9 (9.9.9.9)", "servers": "9.9.9.9 149.112.112.112" },
        { "id": "adguard", "label": "AdGuard (94.140.14.14)", "servers": "94.140.14.14 94.140.15.15" }
    ]

    readonly property string activePresetId: {
        if (WifiService.dnsAuto) return "auto";
        var joined = (WifiService.dnsConfigured || []).join(" ");
        for (var i = 0; i < dnsPresets.length; i++) {
            if (dnsPresets[i].servers === joined)
                return dnsPresets[i].id;
        }
        return "custom";
    }

    Layout.fillWidth: true
    spacing: 22

    Component.onCompleted: {
        WifiService.refreshDns();
    }

    Connections {
        target: WifiService
        function onDnsConfiguredChanged() {
            if (!customDnsEdit.activeFocus) {
                subRoot.customDnsInput = (WifiService.dnsConfigured || []).join(", ");
            }
        }
    }

    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Rectangle {
                implicitWidth: 40
                implicitHeight: 40
                radius: Config.m3PillRadius(width)
                color: Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: "dns"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 20
                    color: Colors.cfg.primary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: WifiService.dnsConnection !== ""
                        ? qsTr("Active Connection: %1").arg(WifiService.dnsConnection)
                        : qsTr("No Active Connection")
                    font.family: "Google Sans"
                    font.pixelSize: 14
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Text {
                    text: WifiService.dnsEffective && WifiService.dnsEffective.length > 0
                        ? qsTr("Current DNS: %1").arg(WifiService.dnsEffective.join(", "))
                        : qsTr("Using system / DHCP default DNS")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: Colors.cfg.textSecondary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            SettingButton {
                text: qsTr("Refresh")
                icon: "refresh"
                variant: "secondary"
                compact: true
                onClicked: WifiService.refreshDns()
            }
        }
    }

    // DNS Provider Presets — M3 Expressive Segmented Cards
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            text: qsTr("DNS Provider Presets")
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: Colors.cfg.textSecondary
            Layout.leftMargin: 6
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            Repeater {
                model: subRoot.dnsPresets

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: subRoot.activePresetId === modelData.id
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === (subRoot.dnsPresets.length - 1)

                    Layout.fillWidth: true
                    implicitHeight: 54
                    topLeftRadius: isFirst ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
                    topRightRadius: isFirst ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
                    bottomLeftRadius: isLast ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
                    bottomRightRadius: isLast ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
                    color: isSelected
                        ? Colors.m3SecondaryContainer
                        : (presetH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        spacing: 12

                        Text {
                            text: modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 13
                            font.bold: isSelected
                            color: isSelected ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                            Layout.fillWidth: true
                        }

                        Text {
                            text: isSelected ? "radio_button_checked" : "radio_button_unchecked"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: isSelected ? Colors.cfg.primary : Colors.cfg.textSecondary
                        }
                    }

                    HoverHandler { id: presetH }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            WifiService.setDns(WifiService.dnsConnection, modelData.servers);
                        }
                    }
                }
            }
        }
    }

    SettingCard {
        Text {
            text: qsTr("Custom DNS Servers")
            font.family: "Google Sans"
            font.pixelSize: 14
            font.bold: true
            color: Colors.cfg.textBright
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: Config.m3PillRadius(height)
                color: Colors.m3SurfaceContainerHigh

                TextInput {
                    id: customDnsEdit
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    color: Colors.cfg.textBright
                    selectByMouse: true
                    text: subRoot.customDnsInput
                    onTextChanged: subRoot.customDnsInput = text
                    onAccepted: WifiService.setDns(WifiService.dnsConnection, subRoot.customDnsInput)

                    Text {
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        visible: !customDnsEdit.text
                        text: qsTr("e.g. 1.1.1.1, 8.8.8.8")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: Colors.cfg.textSecondary
                    }
                }
            }

            SettingButton {
                text: qsTr("Apply")
                icon: "check"
                variant: "primary"
                compact: true
                disabled: WifiService.dnsConnection === "" || subRoot.customDnsInput.trim() === ""
                onClicked: WifiService.setDns(WifiService.dnsConnection, subRoot.customDnsInput)
            }
        }

        Text {
            visible: WifiService.statusMessage !== ""
            text: WifiService.statusMessage
            font.family: "Google Sans"
            font.pixelSize: 12
            color: WifiService.isError ? Colors.cfg.error : Colors.cfg.primary
        }
    }
}
