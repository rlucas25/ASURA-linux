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

    property string expandingSsid: ""
    property string currentPassword: ""
    property bool showPasswordText: false
    property bool showHiddenConnect: false
    property string hiddenSsid: ""
    property string hiddenPassword: ""
    property bool confirmForgetOpen: false

    implicitWidth: 360
    implicitHeight: 460
    clip: true

    Binding {
        target: WifiService
        property: "paused"
        value: (root.expandingSsid !== "" || root.showHiddenConnect)
    }

    Timer {
        id: rescanDelayTimer
        interval: 420
        repeat: false
        onTriggered: {
            if (root.visible)
                WifiService.rescan();
        }
    }

    onVisibleChanged: {
        if (!visible) {
            rescanDelayTimer.stop();
            root.expandingSsid = "";
            root.currentPassword = "";
            root.showPasswordText = false;
            root.showHiddenConnect = false;
            root.hiddenSsid = "";
            root.hiddenPassword = "";
            root.confirmForgetOpen = false;
        } else {
            rescanDelayTimer.restart();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // M3 Header Card (matches Settings > Network > Wi-Fi)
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
                    color: WifiService.wifiEnabled
                        ? Colors.m3SecondaryContainer
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                    Text {
                        anchors.centerIn: parent
                        text: WifiService.wifiEnabled ? "wifi" : "wifi_off"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: WifiService.wifiEnabled ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: qsTr("Wi-Fi")
                        font.family: "Google Sans"
                        font.pixelSize: 15
                        font.bold: true
                        color: Colors.cfg.textBright
                    }

                    Text {
                        Layout.fillWidth: true
                        text: !WifiService.wifiEnabled
                            ? qsTr("Turned off")
                            : (WifiService.connected
                                ? qsTr("Connected to %1").arg(WifiService.activeSsid)
                                : (WifiService.isScanning ? qsTr("Scanning...") : qsTr("Ready to connect")))
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: WifiService.connected ? Colors.cfg.primary : Colors.cfg.textSecondary
                        elide: Text.ElideRight
                    }
                }

                // Rescan icon button
                Rectangle {
                    visible: WifiService.wifiEnabled
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: Config.m3PillRadius(width)
                    color: rescanArea.containsMouse
                        ? Colors.m3SecondaryContainer
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        id: scanIcon
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 17
                        color: rescanArea.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright

                        RotationAnimator {
                            target: scanIcon
                            from: 0
                            to: 360
                            duration: 850
                            loops: Animation.Infinite
                            running: WifiService.isScanning
                        }
                    }

                    MouseArea {
                        id: rescanArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WifiService.rescan()
                    }
                }

                // M3 Switch
                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 24
                    radius: Config.m3PillRadius(height)
                    color: WifiService.wifiEnabled
                        ? Colors.cfg.primary
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Math.max(0.75, Config.effectiveGeneralOpacity))

                    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: WifiService.wifiEnabled ? parent.width - width - 3 : 3
                        color: WifiService.wifiEnabled ? Colors.cfg.on_primary : Colors.cfg.textSecondary

                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WifiService.toggleWifi(!WifiService.wifiEnabled)
                    }
                }
            }
        }

        // Status / Error Banner
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 30
            radius: Config.m3ItemRadius
            visible: WifiService.statusMessage !== ""
            color: WifiService.isError
                ? Qt.alpha(Colors.cfg.error, 0.18)
                : Qt.alpha(Colors.cfg.primary, 0.16)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Text {
                    text: WifiService.isError ? "error" : "info"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: WifiService.isError ? Colors.cfg.error : Colors.cfg.primary
                }

                Text {
                    Layout.fillWidth: true
                    text: WifiService.statusMessage
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: WifiService.isError ? Colors.cfg.error : Colors.cfg.primary
                    elide: Text.ElideRight
                }
            }
        }

        // Ethernet Connected Card (when wired link is active)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 54
            radius: Config.m3ItemRadius
            visible: WifiService.ethernetConnected
            color: Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Rectangle {
                    implicitWidth: 34
                    implicitHeight: 34
                    radius: Config.m3PillRadius(width)
                    color: Colors.m3SecondaryContainer

                    Text {
                        anchors.centerIn: parent
                        text: "settings_ethernet"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                        color: Colors.m3OnSecondaryContainer
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: WifiService.ethernetName || qsTr("Ethernet")
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.bold: true
                        color: Colors.cfg.textBright
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: [WifiService.ethernetIface, WifiService.ethernetIp].filter(function(x) { return x && x !== ""; }).join(" • ")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: Colors.cfg.textSecondary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }
        }

        // Disabled Empty State
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !WifiService.wifiEnabled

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
                        text: "wifi_off"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 26
                        color: Colors.cfg.textSecondary
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Wi-Fi is turned off")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Enable Wi-Fi above to see nearby networks")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: Colors.cfg.textSecondary
                }
            }
        }

        // Scrollable Networks Area
        Flickable {
            id: netFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: WifiService.wifiEnabled
            clip: true
            contentWidth: width
            contentHeight: netContentCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                width: 4
            }

            ColumnLayout {
                id: netContentCol
                width: netFlick.width
                spacing: 8

                // Connected Wi-Fi Card (M3 SecondaryContainer, compact single-row with icon actions + inline forget confirm)
                Rectangle {
                    Layout.fillWidth: true
                    visible: WifiService.connected
                    implicitHeight: activeNetCol.implicitHeight + 20
                    radius: Config.m3ItemRadius
                    color: Colors.m3SecondaryContainer
                    clip: true

                    Behavior on implicitHeight {
                        NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
                    }

                    Connections {
                        target: WifiService
                        function onConnectedChanged() {
                            if (!WifiService.connected)
                                root.confirmForgetOpen = false;
                        }
                        function onActiveSsidChanged() {
                            root.confirmForgetOpen = false;
                        }
                    }

                    ColumnLayout {
                        id: activeNetCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 0

                        RowLayout {
                            id: activeNetRow
                            Layout.fillWidth: true
                            implicitHeight: 36
                            spacing: 10

                            Rectangle {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 36
                                implicitHeight: 36
                                radius: Config.m3PillRadius(width)
                                color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.14)

                                Text {
                                    anchors.centerIn: parent
                                    text: WifiService.getSignalIcon(WifiService.activeSignal, true)
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 19
                                    color: Colors.m3OnSecondaryContainer
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: WifiService.activeSsid
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Colors.m3OnSecondaryContainer
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: [
                                        WifiService.activeSignal + "%",
                                        WifiService.activeBand,
                                        WifiService.activeIp
                                    ].filter(function(x) { return x && x !== ""; }).join(" • ")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.78)
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }

                            Row {
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 6

                                // Disconnect compact icon button
                                Rectangle {
                                    id: discBtn
                                    width: 30
                                    height: 30
                                    radius: Config.m3PillRadius(width)
                                    color: discMa.pressed
                                        ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.28)
                                        : (discMa.containsMouse
                                            ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.22)
                                            : Qt.alpha(Colors.m3OnSecondaryContainer, 0.12))

                                    Accessible.role: Accessible.Button
                                    Accessible.name: qsTr("Disconnect")

                                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "link_off"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        color: Colors.m3OnSecondaryContainer
                                    }

                                    MouseArea {
                                        id: discMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.confirmForgetOpen = false;
                                            WifiService.disconnect();
                                        }
                                    }

                                    ToolTip {
                                        id: discTip
                                        visible: discMa.containsMouse
                                        delay: 350
                                        text: qsTr("Disconnect")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        topPadding: 5
                                        bottomPadding: 5
                                        leftPadding: 9
                                        rightPadding: 9
                                        contentItem: Text {
                                            text: discTip.text
                                            font: discTip.font
                                            color: Colors.cfg.textBright
                                        }
                                        background: Rectangle {
                                            radius: Config.scaledRadius(8)
                                            color: Colors.m3SurfaceContainerHigh
                                            border.width: 1
                                            border.color: Qt.alpha(Colors.cfg.outlineVariant, 0.35)
                                        }
                                    }
                                }

                                // Forget compact icon button (distinct destructive tint + toggles confirm row)
                                Rectangle {
                                    id: forgetBtn
                                    width: 30
                                    height: 30
                                    radius: Config.m3PillRadius(width)
                                    color: forgetMa.pressed
                                        ? Qt.alpha(Colors.cfg.error, 0.34)
                                        : (root.confirmForgetOpen
                                            ? Qt.alpha(Colors.cfg.error, 0.28)
                                            : (forgetMa.containsMouse
                                                ? Qt.alpha(Colors.cfg.error, 0.24)
                                                : Qt.alpha(Colors.cfg.error, 0.14)))

                                    Accessible.role: Accessible.Button
                                    Accessible.name: qsTr("Forget network")

                                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "delete"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        color: Colors.cfg.error
                                    }

                                    MouseArea {
                                        id: forgetMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.confirmForgetOpen = !root.confirmForgetOpen
                                    }

                                    ToolTip {
                                        id: forgetTip
                                        visible: forgetMa.containsMouse && !root.confirmForgetOpen
                                        delay: 350
                                        text: qsTr("Forget network")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        topPadding: 5
                                        bottomPadding: 5
                                        leftPadding: 9
                                        rightPadding: 9
                                        contentItem: Text {
                                            text: forgetTip.text
                                            font: forgetTip.font
                                            color: Colors.cfg.error
                                        }
                                        background: Rectangle {
                                            radius: Config.scaledRadius(8)
                                            color: Colors.m3SurfaceContainerHigh
                                            border.width: 1
                                            border.color: Qt.alpha(Colors.cfg.error, 0.35)
                                        }
                                    }
                                }
                            }
                        }

                        // Inline Forget confirmation strip (Cancel / Confirm)
                        Item {
                            Layout.fillWidth: true
                            Layout.topMargin: root.confirmForgetOpen ? 8 : 0
                            implicitHeight: root.confirmForgetOpen ? 30 : 0
                            opacity: root.confirmForgetOpen ? 1.0 : 0.0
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
                                spacing: 6

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: qsTr("Forget network?")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.85)
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    implicitWidth: cancelForgetLbl.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: Config.m3PillRadius(height)
                                    color: cancelForgetMa.containsMouse
                                        ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.22)
                                        : Qt.alpha(Colors.m3OnSecondaryContainer, 0.12)

                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    Text {
                                        id: cancelForgetLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Cancel")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: Colors.m3OnSecondaryContainer
                                    }

                                    MouseArea {
                                        id: cancelForgetMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.confirmForgetOpen = false
                                    }
                                }

                                Rectangle {
                                    implicitWidth: confirmForgetLbl.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: Config.m3PillRadius(height)
                                    color: confirmForgetMa.pressed
                                        ? Qt.darker(Colors.cfg.error, 1.15)
                                        : (confirmForgetMa.containsMouse ? Qt.lighter(Colors.cfg.error, 1.08) : Colors.cfg.error)

                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    Text {
                                        id: confirmForgetLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Confirm")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Colors.m3Surface
                                    }

                                    MouseArea {
                                        id: confirmForgetMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.confirmForgetOpen = false;
                                            WifiService.forget(WifiService.activeSsid);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Section Header: Available Networks
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    Layout.leftMargin: 4
                    Layout.rightMargin: 4

                    Text {
                        text: qsTr("Available Networks")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        font.bold: true
                        color: Colors.cfg.textSecondary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: WifiService.isScanning
                        text: qsTr("Scanning...")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: Colors.cfg.primary
                    }
                }

                // Available Networks List (capped for snappy Frame-0 instantiation)
                Repeater {
                    model: (WifiService.networks || []).filter(function(n) { return !n.active; }).slice(0, 18)

                    delegate: Rectangle {
                        id: netCard
                        required property var modelData
                        readonly property bool isExpanded: root.expandingSsid === modelData.ssid
                        readonly property bool isConnecting: WifiService.connectingSsid === modelData.ssid
                        readonly property bool isSecured: Boolean(modelData.security && modelData.security !== "" && modelData.security !== "--")

                        Layout.fillWidth: true
                        implicitHeight: netCardCol.implicitHeight + 16
                        radius: Config.m3ItemRadius
                        color: isExpanded
                            ? Colors.m3SecondaryContainer
                            : (netHover.hovered
                                ? Qt.alpha(Colors.m3SurfaceContainerHigh, Math.min(1.0, Config.effectiveGeneralOpacity + 0.08))
                                : Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity))

                        Behavior on color { ColorAnimation { duration: 140 } }

                        HoverHandler { id: netHover }

                        ColumnLayout {
                            id: netCardCol
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Rectangle {
                                    implicitWidth: 34
                                    implicitHeight: 34
                                    radius: Config.m3PillRadius(width)
                                    color: netCard.isExpanded
                                        ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.14)
                                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                    Text {
                                        anchors.centerIn: parent
                                        text: WifiService.getSignalIcon(netCard.modelData.signal, true)
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 18
                                        color: netCard.isExpanded ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: netCard.modelData.ssid
                                        font.family: "Google Sans"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: netCard.isExpanded ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: [
                                            netCard.modelData.signal + "%",
                                            netCard.isSecured ? netCard.modelData.security : qsTr("Open"),
                                            netCard.modelData.saved ? qsTr("Saved") : ""
                                        ].filter(function(x) { return x && x !== ""; }).join(" • ")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        color: netCard.isExpanded
                                            ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78)
                                            : Colors.cfg.textSecondary
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    visible: netCard.isSecured && !netCard.isConnecting
                                    text: "lock"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    color: netCard.isExpanded ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                }

                                Text {
                                    visible: netCard.isConnecting
                                    text: qsTr("Connecting...")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.primary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (netCard.modelData.saved || !netCard.isSecured) {
                                            WifiService.connect(netCard.modelData.ssid, "");
                                            root.expandingSsid = "";
                                        } else if (netCard.isExpanded) {
                                            root.expandingSsid = "";
                                            root.currentPassword = "";
                                        } else {
                                            root.expandingSsid = netCard.modelData.ssid;
                                            root.currentPassword = "";
                                            root.showPasswordText = false;
                                        }
                                    }
                                }
                            }

                            // Lazy-loaded Inline M3 Password Prompt (0 items allocated while collapsed!)
                            Loader {
                                Layout.fillWidth: true
                                active: netCard.isExpanded
                                visible: active
                                sourceComponent: Component {
                                    ColumnLayout {
                                        width: parent ? parent.width : 0
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 36
                                            radius: Config.m3PillRadius(height)
                                            color: Qt.alpha(Colors.m3SurfaceContainerLow, Math.max(0.85, Config.effectiveGeneralOpacity))

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 8
                                                spacing: 6

                                                TextInput {
                                                    id: pwInput
                                                    Layout.fillWidth: true
                                                    font.family: "Google Sans"
                                                    font.pixelSize: 12
                                                    color: Colors.cfg.textBright
                                                    echoMode: root.showPasswordText ? TextInput.Normal : TextInput.Password
                                                    clip: true
                                                    text: root.currentPassword
                                                    onTextChanged: root.currentPassword = text
                                                    Keys.onReturnPressed: {
                                                        WifiService.connect(netCard.modelData.ssid, root.currentPassword);
                                                        root.expandingSsid = "";
                                                        root.currentPassword = "";
                                                    }

                                                    Text {
                                                        anchors.fill: parent
                                                        verticalAlignment: Text.AlignVCenter
                                                        text: qsTr("Enter password...")
                                                        font.family: "Google Sans"
                                                        font.pixelSize: 12
                                                        color: Colors.cfg.textSecondary
                                                        visible: !pwInput.text
                                                    }
                                                }

                                                Text {
                                                    text: root.showPasswordText ? "visibility_off" : "visibility"
                                                    font.family: "Material Symbols Rounded"
                                                    font.pixelSize: 16
                                                    color: Colors.cfg.textSecondary

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.showPasswordText = !root.showPasswordText
                                                    }
                                                }
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Item { Layout.fillWidth: true }

                                            Rectangle {
                                                implicitWidth: cancelPwLbl.implicitWidth + 18
                                                implicitHeight: 28
                                                radius: Config.m3PillRadius(height)
                                                color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.14)

                                                Text {
                                                    id: cancelPwLbl
                                                    anchors.centerIn: parent
                                                    text: qsTr("Cancel")
                                                    font.family: "Google Sans"
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                    color: Colors.m3OnSecondaryContainer
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.expandingSsid = "";
                                                        root.currentPassword = "";
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                implicitWidth: connPwLbl.implicitWidth + 20
                                                implicitHeight: 28
                                                radius: Config.m3PillRadius(height)
                                                color: Colors.cfg.primary

                                                Text {
                                                    id: connPwLbl
                                                    anchors.centerIn: parent
                                                    text: qsTr("Connect")
                                                    font.family: "Google Sans"
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    color: Colors.cfg.on_primary
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        WifiService.connect(netCard.modelData.ssid, root.currentPassword);
                                                        root.expandingSsid = "";
                                                        root.currentPassword = "";
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Hidden Network Expandable M3 Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    implicitHeight: hiddenCol.implicitHeight + 16
                    radius: Config.m3ItemRadius
                    color: Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

                    ColumnLayout {
                        id: hiddenCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "wifi_find"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 17
                                color: Colors.cfg.textSecondary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: qsTr("Hidden Network")
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Colors.cfg.textBright
                            }

                            Text {
                                text: root.showHiddenConnect ? "expand_less" : "expand_more"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 18
                                color: Colors.cfg.textSecondary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showHiddenConnect = !root.showHiddenConnect
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: root.showHiddenConnect
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 34
                                radius: Config.m3PillRadius(height)
                                color: Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                TextInput {
                                    id: hiddenSsidInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    verticalAlignment: Text.AlignVCenter
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    color: Colors.cfg.textBright
                                    clip: true
                                    text: root.hiddenSsid
                                    onTextChanged: root.hiddenSsid = text

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: qsTr("Network SSID...")
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        color: Colors.cfg.textSecondary
                                        visible: !hiddenSsidInput.text
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 34
                                radius: Config.m3PillRadius(height)
                                color: Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                TextInput {
                                    id: hiddenPwInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    verticalAlignment: Text.AlignVCenter
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    color: Colors.cfg.textBright
                                    echoMode: TextInput.Password
                                    clip: true
                                    text: root.hiddenPassword
                                    onTextChanged: root.hiddenPassword = text

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: qsTr("Password (optional)...")
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        color: Colors.cfg.textSecondary
                                        visible: !hiddenPwInput.text
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    implicitWidth: hiddenConnLbl.implicitWidth + 20
                                    implicitHeight: 28
                                    radius: Config.m3PillRadius(height)
                                    color: Colors.cfg.primary
                                    opacity: root.hiddenSsid.trim() !== "" ? 1.0 : 0.45

                                    Text {
                                        id: hiddenConnLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Connect")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Colors.cfg.on_primary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: root.hiddenSsid.trim() !== ""
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            WifiService.connect(root.hiddenSsid.trim(), root.hiddenPassword);
                                            root.hiddenSsid = "";
                                            root.hiddenPassword = "";
                                            root.showHiddenConnect = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
