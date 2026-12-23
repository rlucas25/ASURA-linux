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
    property string confirmForgetAddress: ""

    implicitWidth: 360
    implicitHeight: 460
    clip: true

    Timer {
        id: scanDelayTimer
        interval: 420
        repeat: false
        onTriggered: {
            if (root.visible && BluetoothService.bluetoothEnabled)
                BluetoothService.startScan();
        }
    }

    onVisibleChanged: {
        if (visible && BluetoothService.bluetoothEnabled) {
            scanDelayTimer.restart();
        } else if (!visible) {
            scanDelayTimer.stop();
            root.confirmForgetAddress = "";
            if (BluetoothService.isScanning)
                BluetoothService.stopScan();
        }
    }

    Connections {
        target: BluetoothService
        function onBluetoothEnabledChanged() {
            if (!BluetoothService.bluetoothEnabled)
                root.confirmForgetAddress = "";
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // M3 Header Card (matches Settings > Connected Devices > Bluetooth)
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
                    color: BluetoothService.bluetoothEnabled
                        ? Colors.m3SecondaryContainer
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                    Text {
                        anchors.centerIn: parent
                        text: BluetoothService.bluetoothEnabled ? "bluetooth" : "bluetooth_disabled"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: BluetoothService.bluetoothEnabled ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: qsTr("Bluetooth")
                        font.family: "Google Sans"
                        font.pixelSize: 15
                        font.bold: true
                        color: Colors.cfg.textBright
                    }

                    Text {
                        Layout.fillWidth: true
                        text: !BluetoothService.bluetoothEnabled
                            ? qsTr("Turned off")
                            : (BluetoothService.hasConnectedDevice
                                ? qsTr("%1 device(s) connected").arg(BluetoothService.connectedDevices.length)
                                : (BluetoothService.isScanning ? qsTr("Scanning for devices...") : qsTr("Ready for connections")))
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: BluetoothService.hasConnectedDevice ? Colors.cfg.primary : Colors.cfg.textSecondary
                        elide: Text.ElideRight
                    }
                }

                // Scan toggle icon button
                Rectangle {
                    visible: BluetoothService.bluetoothEnabled
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: Config.m3PillRadius(width)
                    color: (scanMouse.containsMouse || BluetoothService.isScanning)
                        ? Colors.m3SecondaryContainer
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        id: scanIcon
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 17
                        color: (scanMouse.containsMouse || BluetoothService.isScanning)
                            ? Colors.m3OnSecondaryContainer
                            : Colors.cfg.textBright

                        RotationAnimator {
                            target: scanIcon
                            from: 0
                            to: 360
                            duration: 850
                            loops: Animation.Infinite
                            running: BluetoothService.isScanning
                        }
                    }

                    MouseArea {
                        id: scanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothService.toggleScan()
                    }
                }

                // M3 Switch
                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 24
                    radius: Config.m3PillRadius(height)
                    color: BluetoothService.bluetoothEnabled
                        ? Colors.cfg.primary
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Math.max(0.75, Config.effectiveGeneralOpacity))

                    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        x: BluetoothService.bluetoothEnabled ? parent.width - width - 3 : 3
                        color: BluetoothService.bluetoothEnabled ? Colors.cfg.on_primary : Colors.cfg.textSecondary

                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothService.togglePower()
                    }
                }
            }
        }

        // Status Banner
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 30
            radius: Config.m3ItemRadius
            visible: BluetoothService.statusMessage !== ""
            color: Qt.alpha(Colors.cfg.primary, 0.16)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Text {
                    text: "info"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: Colors.cfg.primary
                }

                Text {
                    Layout.fillWidth: true
                    text: BluetoothService.statusMessage
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.cfg.primary
                    elide: Text.ElideRight
                }
            }
        }

        // Disabled Empty State
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !BluetoothService.bluetoothEnabled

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
                        text: "bluetooth_disabled"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 26
                        color: Colors.cfg.textSecondary
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Bluetooth is turned off")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Enable Bluetooth above to connect devices")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: Colors.cfg.textSecondary
                }
            }
        }

        // Scrollable Devices Area
        Flickable {
            id: btFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: BluetoothService.bluetoothEnabled
            clip: true
            contentWidth: width
            contentHeight: btContentCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                width: 4
            }

            ColumnLayout {
                id: btContentCol
                width: btFlick.width
                spacing: 8

                // Connected Devices Section
                Text {
                    visible: BluetoothService.connectedDevices.length > 0
                    Layout.leftMargin: 4
                    text: qsTr("Connected")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: Colors.cfg.primary
                }

                Repeater {
                    model: BluetoothService.connectedDevices

                    delegate: Rectangle {
                        id: connCard
                        required property var modelData
                        readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)
                        readonly property bool confirmOpen: root.confirmForgetAddress !== "" && root.confirmForgetAddress === connCard.modelData.address

                        Layout.fillWidth: true
                        implicitHeight: connCardCol.implicitHeight + 20
                        radius: Config.m3ItemRadius
                        color: Colors.m3SecondaryContainer
                        clip: true

                        Behavior on implicitHeight {
                            NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
                        }

                        ColumnLayout {
                            id: connCardCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            spacing: 0

                            RowLayout {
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
                                        text: BluetoothService.getDeviceIcon(connCard.modelData.icon, connCard.devName)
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
                                        text: connCard.devName
                                        font.family: "Google Sans"
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Colors.m3OnSecondaryContainer
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        readonly property int btPct: BluetoothService.getDeviceBatteryPercent(connCard.modelData)
                                        text: btPct >= 0
                                            ? qsTr("Connected • %1%").arg(btPct)
                                            : (connCard.modelData.address || qsTr("Connected"))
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
                                        width: 30
                                        height: 30
                                        radius: Config.m3PillRadius(width)
                                        color: btDiscMa.pressed
                                            ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.28)
                                            : (btDiscMa.containsMouse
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
                                            id: btDiscMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (connCard.confirmOpen)
                                                    root.confirmForgetAddress = "";
                                                BluetoothService.disconnectDevice(connCard.modelData.address);
                                            }
                                        }

                                        ToolTip {
                                            id: btDiscTip
                                            visible: btDiscMa.containsMouse
                                            delay: 350
                                            text: qsTr("Disconnect")
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            topPadding: 5
                                            bottomPadding: 5
                                            leftPadding: 9
                                            rightPadding: 9
                                            contentItem: Text {
                                                text: btDiscTip.text
                                                font: btDiscTip.font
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
                                        width: 30
                                        height: 30
                                        radius: Config.m3PillRadius(width)
                                        color: btConnForgetMa.pressed
                                            ? Qt.alpha(Colors.cfg.error, 0.34)
                                            : (connCard.confirmOpen
                                                ? Qt.alpha(Colors.cfg.error, 0.28)
                                                : (btConnForgetMa.containsMouse
                                                    ? Qt.alpha(Colors.cfg.error, 0.24)
                                                    : Qt.alpha(Colors.cfg.error, 0.14)))

                                        Accessible.role: Accessible.Button
                                        Accessible.name: qsTr("Forget device")

                                        Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "delete"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 16
                                            color: Colors.cfg.error
                                        }

                                        MouseArea {
                                            id: btConnForgetMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.confirmForgetAddress = connCard.confirmOpen ? "" : connCard.modelData.address
                                        }

                                        ToolTip {
                                            id: btConnForgetTip
                                            visible: btConnForgetMa.containsMouse && !connCard.confirmOpen
                                            delay: 350
                                            text: qsTr("Forget device")
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            topPadding: 5
                                            bottomPadding: 5
                                            leftPadding: 9
                                            rightPadding: 9
                                            contentItem: Text {
                                                text: btConnForgetTip.text
                                                font: btConnForgetTip.font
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
                                Layout.topMargin: connCard.confirmOpen ? 8 : 0
                                implicitHeight: connCard.confirmOpen ? 30 : 0
                                opacity: connCard.confirmOpen ? 1.0 : 0.0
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
                                        text: qsTr("Forget device?")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.85)
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        implicitWidth: connCancelLbl.implicitWidth + 18
                                        implicitHeight: 26
                                        radius: Config.m3PillRadius(height)
                                        color: connCancelMa.containsMouse
                                            ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.22)
                                            : Qt.alpha(Colors.m3OnSecondaryContainer, 0.12)

                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        Text {
                                            id: connCancelLbl
                                            anchors.centerIn: parent
                                            text: qsTr("Cancel")
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: Colors.m3OnSecondaryContainer
                                        }

                                        MouseArea {
                                            id: connCancelMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.confirmForgetAddress = ""
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: connConfirmLbl.implicitWidth + 18
                                        implicitHeight: 26
                                        radius: Config.m3PillRadius(height)
                                        color: connConfirmMa.pressed
                                            ? Qt.darker(Colors.cfg.error, 1.15)
                                            : (connConfirmMa.containsMouse ? Qt.lighter(Colors.cfg.error, 1.08) : Colors.cfg.error)

                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        Text {
                                            id: connConfirmLbl
                                            anchors.centerIn: parent
                                            text: qsTr("Confirm")
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Colors.m3Surface
                                        }

                                        MouseArea {
                                            id: connConfirmMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.confirmForgetAddress = "";
                                                BluetoothService.removeDevice(connCard.modelData.address);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Paired Devices Section
                Text {
                    visible: BluetoothService.pairedDevices.length > 0
                    Layout.topMargin: BluetoothService.connectedDevices.length > 0 ? 4 : 0
                    Layout.leftMargin: 4
                    text: qsTr("Paired Devices")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: Colors.cfg.textSecondary
                }

                Repeater {
                    model: BluetoothService.pairedDevices

                    delegate: Rectangle {
                        id: pairedCard
                        required property var modelData
                        readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)
                        readonly property bool confirmOpen: root.confirmForgetAddress !== "" && root.confirmForgetAddress === pairedCard.modelData.address

                        Layout.fillWidth: true
                        implicitHeight: pairedCardCol.implicitHeight + 16
                        radius: Config.m3ItemRadius
                        color: pairedHover.hovered
                            ? Qt.alpha(Colors.m3SurfaceContainerHigh, Math.min(1.0, Config.effectiveGeneralOpacity + 0.08))
                            : Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)
                        clip: true

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on implicitHeight {
                            NumberAnimation { duration: Motion.dur(180); easing.type: Easing.OutCubic }
                        }

                        HoverHandler { id: pairedHover }

                        ColumnLayout {
                            id: pairedCardCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 0

                            RowLayout {
                                Layout.fillWidth: true
                                implicitHeight: 38
                                spacing: 10

                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitWidth: 34
                                    implicitHeight: 34
                                    radius: Config.m3PillRadius(width)
                                    color: Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                    Text {
                                        anchors.centerIn: parent
                                        text: BluetoothService.getDeviceIcon(pairedCard.modelData.icon, pairedCard.devName)
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 18
                                        color: Colors.cfg.textBright
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: pairedCard.devName
                                        font.family: "Google Sans"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: Colors.cfg.textBright
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: pairedCard.modelData.address || ""
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        color: Colors.cfg.textSecondary
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitWidth: btConnLbl.implicitWidth + 16
                                    implicitHeight: 28
                                    radius: Config.m3PillRadius(height)
                                    color: btConnMa.containsMouse
                                        ? Colors.m3SecondaryContainer
                                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                    Text {
                                        id: btConnLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Connect")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: btConnMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                    }

                                    MouseArea {
                                        id: btConnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (pairedCard.confirmOpen)
                                                root.confirmForgetAddress = "";
                                            BluetoothService.connectDevice(pairedCard.modelData.address);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    width: 30
                                    height: 30
                                    radius: Config.m3PillRadius(width)
                                    color: btRemMa.pressed
                                        ? Qt.alpha(Colors.cfg.error, 0.34)
                                        : (pairedCard.confirmOpen
                                            ? Qt.alpha(Colors.cfg.error, 0.28)
                                            : (btRemMa.containsMouse
                                                ? Qt.alpha(Colors.cfg.error, 0.22)
                                                : Qt.alpha(Colors.cfg.error, 0.12)))

                                    Accessible.role: Accessible.Button
                                    Accessible.name: qsTr("Forget device")

                                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "delete"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        color: Colors.cfg.error
                                    }

                                    MouseArea {
                                        id: btRemMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.confirmForgetAddress = pairedCard.confirmOpen ? "" : pairedCard.modelData.address
                                    }

                                    ToolTip {
                                        id: btRemTip
                                        visible: btRemMa.containsMouse && !pairedCard.confirmOpen
                                        delay: 350
                                        text: qsTr("Forget device")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        topPadding: 5
                                        bottomPadding: 5
                                        leftPadding: 9
                                        rightPadding: 9
                                        contentItem: Text {
                                            text: btRemTip.text
                                            font: btRemTip.font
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

                            // Inline Forget confirmation strip (Cancel / Confirm)
                            Item {
                                Layout.fillWidth: true
                                Layout.topMargin: pairedCard.confirmOpen ? 8 : 0
                                implicitHeight: pairedCard.confirmOpen ? 30 : 0
                                opacity: pairedCard.confirmOpen ? 1.0 : 0.0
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
                                        text: qsTr("Forget device?")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: Colors.cfg.textSecondary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        implicitWidth: pairedCancelLbl.implicitWidth + 18
                                        implicitHeight: 26
                                        radius: Config.m3PillRadius(height)
                                        color: pairedCancelMa.containsMouse
                                            ? Colors.m3SecondaryContainer
                                            : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        Text {
                                            id: pairedCancelLbl
                                            anchors.centerIn: parent
                                            text: qsTr("Cancel")
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: pairedCancelMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                        }

                                        MouseArea {
                                            id: pairedCancelMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.confirmForgetAddress = ""
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: pairedConfirmLbl.implicitWidth + 18
                                        implicitHeight: 26
                                        radius: Config.m3PillRadius(height)
                                        color: pairedConfirmMa.pressed
                                            ? Qt.darker(Colors.cfg.error, 1.15)
                                            : (pairedConfirmMa.containsMouse ? Qt.lighter(Colors.cfg.error, 1.08) : Colors.cfg.error)

                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        Text {
                                            id: pairedConfirmLbl
                                            anchors.centerIn: parent
                                            text: qsTr("Confirm")
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Colors.m3Surface
                                        }

                                        MouseArea {
                                            id: pairedConfirmMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.confirmForgetAddress = "";
                                                BluetoothService.removeDevice(pairedCard.modelData.address);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Available Devices Section
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: (BluetoothService.connectedDevices.length > 0 || BluetoothService.pairedDevices.length > 0) ? 4 : 0
                    Layout.leftMargin: 4
                    Layout.rightMargin: 4

                    Text {
                        text: qsTr("Available Devices")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        font.bold: true
                        color: Colors.cfg.textSecondary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: BluetoothService.isScanning
                        text: qsTr("Scanning...")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: Colors.cfg.primary
                    }
                }

                Repeater {
                    model: (BluetoothService.availableDevices || []).slice(0, 15)

                    delegate: Rectangle {
                        id: availCard
                        required property var modelData
                        readonly property string devName: BluetoothService.getDeviceDisplayName(modelData)

                        Layout.fillWidth: true
                        implicitHeight: 54
                        radius: Config.m3ItemRadius
                        color: availHover.hovered
                            ? Qt.alpha(Colors.m3SurfaceContainerHigh, Math.min(1.0, Config.effectiveGeneralOpacity + 0.08))
                            : Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

                        Behavior on color { ColorAnimation { duration: 140 } }

                        HoverHandler { id: availHover }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10

                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 34
                                radius: Config.m3PillRadius(width)
                                color: Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                Text {
                                    anchors.centerIn: parent
                                    text: BluetoothService.getDeviceIcon(availCard.modelData.icon, availCard.devName)
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    color: Colors.cfg.textBright
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: availCard.devName
                                    font.family: "Google Sans"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: Colors.cfg.textBright
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: availCard.modelData.address || ""
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    color: Colors.cfg.textSecondary
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                            }

                            Rectangle {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: pairLbl.implicitWidth + 16
                                implicitHeight: 28
                                radius: Config.m3PillRadius(height)
                                color: pairMa.containsMouse
                                    ? Colors.cfg.primary
                                    : Colors.m3SecondaryContainer

                                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                Text {
                                    id: pairLbl
                                    anchors.centerIn: parent
                                    text: qsTr("Pair")
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: pairMa.containsMouse ? Colors.cfg.on_primary : Colors.m3OnSecondaryContainer
                                }

                                MouseArea {
                                    id: pairMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BluetoothService.pairDevice(availCard.modelData.address)
                                }
                            }
                        }
                    }
                }

                // Empty Available State
                Text {
                    visible: BluetoothService.availableDevices.length === 0
                        && BluetoothService.pairedDevices.length === 0
                        && BluetoothService.connectedDevices.length === 0
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 24
                    text: BluetoothService.isScanning ? qsTr("Searching for nearby devices...") : qsTr("No Bluetooth devices found")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: Colors.cfg.textSecondary
                }
            }
        }
    }
}
