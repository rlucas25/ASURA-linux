import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Components
import qs.Services
import "../Components"

ColumnLayout {
    id: tabRoot

    required property var settingsRoot
    readonly property var root: settingsRoot
    readonly property color errorContainer: Qt.alpha(Colors.cfg.error, 0.22)
    readonly property color onErrorContainer: Colors.cfg.error
    property bool outputSelectorOpen: false
    property bool inputSelectorOpen: false

    Layout.fillWidth: true
    spacing: 16

    Component.onCompleted: AudioService.refresh()

    SettingSectionHeader {
        icon: "volume_up"
        title: qsTr("Sound & Notifications")
        description: qsTr("Manage audio devices, customized per-app volume profiles, and notification alerts")
    }

    // Audio Output & Input Card
    SettingCard {
        // Master Output
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: qsTr("Master Output")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Rectangle {
                    Layout.maximumWidth: 260
                    implicitWidth: Math.min(260, outDevPillRow.implicitWidth + 18)
                    implicitHeight: 26
                    radius: Config.m3PillRadius(height)
                    color: (tabRoot.outputSelectorOpen || outDevPillMa.containsMouse)
                        ? Colors.m3SecondaryContainer
                        : Colors.m3SurfaceContainerHigh

                    Behavior on color { ColorAnimation { duration: 130 } }

                    RowLayout {
                        id: outDevPillRow
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 4

                        Text {
                            Layout.fillWidth: true
                            text: AudioService.defaultOutputLabel
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: (tabRoot.outputSelectorOpen || outDevPillMa.containsMouse)
                                ? Colors.m3OnSecondaryContainer
                                : Colors.cfg.textSecondary
                            elide: Text.ElideRight
                        }

                        Text {
                            text: tabRoot.outputSelectorOpen ? "expand_less" : "expand_more"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            color: (tabRoot.outputSelectorOpen || outDevPillMa.containsMouse)
                                ? Colors.m3OnSecondaryContainer
                                : Colors.cfg.textSecondary
                        }
                    }

                    MouseArea {
                        id: outDevPillMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            tabRoot.outputSelectorOpen = !tabRoot.outputSelectorOpen;
                            if (tabRoot.outputSelectorOpen)
                                tabRoot.inputSelectorOpen = false;
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: AudioService.masterMuted ? qsTr("Muted") : (AudioService.masterVolume + "%")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: AudioService.masterMuted ? tabRoot.onErrorContainer : Colors.cfg.primary
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    implicitWidth: 34
                    implicitHeight: 34
                    radius: Config.m3PillRadius(width)
                    color: AudioService.masterMuted
                        ? tabRoot.errorContainer
                        : (stMasterMuteMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh)

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: AudioService.masterMuted ? "volume_off" : "volume_up"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                        color: AudioService.masterMuted
                            ? tabRoot.onErrorContainer
                            : (stMasterMuteMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                    }

                    MouseArea {
                        id: stMasterMuteMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AudioService.toggleMasterMute()
                    }
                }

                SettingSlider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    showEndMark: true
                    compact: true
                    from: 0
                    to: 100
                    stepSize: 1
                    value: AudioService.masterVolume
                    activeColor: AudioService.masterMuted
                        ? Qt.alpha(Colors.cfg.primary, 0.4)
                        : Colors.cfg.primary
                    trackColor: Colors.m3SurfaceContainerHigh
                    radius: 6
                    showFloatingTooltip: false
                    onMoved: (val) => AudioService.setMasterVolume(Math.round(val))
                    onValueCommitted: (val) => AudioService.setMasterVolume(Math.round(val))
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: tabRoot.outputSelectorOpen
                spacing: 4

                Repeater {
                    model: AudioService.outputDevices

                    delegate: Rectangle {
                        id: stOutItem
                        required property var modelData
                        readonly property bool isActive: modelData.name === AudioService.defaultOutputName

                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: Config.m3ItemRadius
                        color: isActive
                            ? Colors.m3SecondaryContainer
                            : (stOutItemMa.containsMouse ? Colors.m3SurfaceContainerHigh : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Text {
                                text: stOutItem.modelData.icon || "speaker"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 17
                                color: stOutItem.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: stOutItem.modelData.description || stOutItem.modelData.shortName
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: stOutItem.isActive ? Font.DemiBold : Font.Normal
                                color: stOutItem.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: stOutItem.isActive
                                text: "check"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 16
                                color: Colors.m3OnSecondaryContainer
                            }
                        }

                        MouseArea {
                            id: stOutItemMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                AudioService.setDefaultOutput(stOutItem.modelData.name);
                                tabRoot.outputSelectorOpen = false;
                            }
                        }
                    }
                }
            }
        }

        SettingDivider {}

        // Input (Microphone)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: qsTr("Input")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Rectangle {
                    Layout.maximumWidth: 260
                    implicitWidth: Math.min(260, inDevPillRow.implicitWidth + 18)
                    implicitHeight: 26
                    radius: Config.m3PillRadius(height)
                    color: (tabRoot.inputSelectorOpen || inDevPillMa.containsMouse)
                        ? Colors.m3SecondaryContainer
                        : Colors.m3SurfaceContainerHigh

                    Behavior on color { ColorAnimation { duration: 130 } }

                    RowLayout {
                        id: inDevPillRow
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 4

                        Text {
                            Layout.fillWidth: true
                            text: AudioService.defaultInputLabel
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: (tabRoot.inputSelectorOpen || inDevPillMa.containsMouse)
                                ? Colors.m3OnSecondaryContainer
                                : Colors.cfg.textSecondary
                            elide: Text.ElideRight
                        }

                        Text {
                            text: tabRoot.inputSelectorOpen ? "expand_less" : "expand_more"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            color: (tabRoot.inputSelectorOpen || inDevPillMa.containsMouse)
                                ? Colors.m3OnSecondaryContainer
                                : Colors.cfg.textSecondary
                        }
                    }

                    MouseArea {
                        id: inDevPillMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            tabRoot.inputSelectorOpen = !tabRoot.inputSelectorOpen;
                            if (tabRoot.inputSelectorOpen)
                                tabRoot.outputSelectorOpen = false;
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: AudioService.micMuted ? qsTr("Muted") : (AudioService.micVolume + "%")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: AudioService.micMuted ? tabRoot.onErrorContainer : Colors.cfg.primary
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    implicitWidth: 34
                    implicitHeight: 34
                    radius: Config.m3PillRadius(width)
                    color: AudioService.micMuted
                        ? tabRoot.errorContainer
                        : (stMicMuteMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh)

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: AudioService.micMuted ? "mic_off" : "mic"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                        color: AudioService.micMuted
                            ? tabRoot.onErrorContainer
                            : (stMicMuteMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                    }

                    MouseArea {
                        id: stMicMuteMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AudioService.toggleMicMute()
                    }
                }

                SettingSlider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    showEndMark: true
                    compact: true
                    from: 0
                    to: 100
                    stepSize: 1
                    value: AudioService.micVolume
                    activeColor: AudioService.micMuted
                        ? Qt.alpha(Colors.cfg.primary, 0.4)
                        : Colors.cfg.primary
                    trackColor: Colors.m3SurfaceContainerHigh
                    radius: 6
                    showFloatingTooltip: false
                    onMoved: (val) => AudioService.setMicVolume(Math.round(val))
                    onValueCommitted: (val) => AudioService.setMicVolume(Math.round(val))
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: tabRoot.inputSelectorOpen
                spacing: 4

                Repeater {
                    model: AudioService.inputDevices

                    delegate: Rectangle {
                        id: stInItem
                        required property var modelData
                        readonly property bool isActive: modelData.name === AudioService.defaultInputName

                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: Config.m3ItemRadius
                        color: isActive
                            ? Colors.m3SecondaryContainer
                            : (stInItemMa.containsMouse ? Colors.m3SurfaceContainerHigh : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10

                            Text {
                                text: stInItem.modelData.icon || "mic"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 17
                                color: stInItem.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: stInItem.modelData.description || stInItem.modelData.shortName
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: stInItem.isActive ? Font.DemiBold : Font.Normal
                                color: stInItem.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: stInItem.isActive
                                text: "check"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 16
                                color: Colors.m3OnSecondaryContainer
                            }
                        }

                        MouseArea {
                            id: stInItemMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                AudioService.setDefaultInput(stInItem.modelData.name);
                                tabRoot.inputSelectorOpen = false;
                            }
                        }
                    }
                }
            }
        }
    }

    // Customized Application Volumes Card (only apps whose sound has been edited, active or offline)
    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Application Volumes")
                font.family: "Google Sans"
                font.pixelSize: 14
                font.bold: true
                color: Colors.cfg.textBright
            }

            Rectangle {
                implicitWidth: Math.max(22, savedAppCountLbl.implicitWidth + 14)
                implicitHeight: 20
                radius: Config.m3PillRadius(height)
                color: Colors.m3SecondaryContainer

                Text {
                    id: savedAppCountLbl
                    anchors.centerIn: parent
                    text: AudioService.savedAppVolumes.length.toString()
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.bold: true
                    color: Colors.m3OnSecondaryContainer
                }
            }

            Item { Layout.fillWidth: true }
        }

        Text {
            visible: AudioService.savedAppVolumes.length === 0
            Layout.fillWidth: true
            text: qsTr("No applications with custom volume yet. Adjust an app's volume in the Bar Audio Control to save and manage it here.")
            font.family: "Google Sans"
            font.pixelSize: 12
            color: Colors.cfg.textSecondary
            wrapMode: Text.WordWrap
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: AudioService.savedAppVolumes.length > 0
            spacing: 8

            Repeater {
                model: AudioService.savedAppVolumes

                delegate: Rectangle {
                    id: savedAppCard
                    required property var modelData
                    property int currentVol: modelData && modelData.volume !== undefined ? modelData.volume : 100
                    property bool currentMute: modelData && modelData.muted !== undefined ? modelData.muted : false

                    Layout.fillWidth: true
                    implicitHeight: savedAppCol.implicitHeight + 20
                    radius: Config.m3ItemRadius
                    color: Colors.m3SurfaceContainerHigh

                    Binding {
                        target: savedAppCard
                        property: "currentVol"
                        value: savedAppCard.modelData ? savedAppCard.modelData.volume : 100
                        when: !savedAppSlider.pressed
                    }

                    Binding {
                        target: savedAppCard
                        property: "currentMute"
                        value: savedAppCard.modelData ? savedAppCard.modelData.muted : false
                    }

                    ColumnLayout {
                        id: savedAppCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ThemedIcon {
                                size: 20
                                source: savedAppCard.modelData.icon || "audio-x-generic"
                                color: Colors.cfg.primary
                                fallbackGlyph: "music_note"
                            }

                            Text {
                                text: savedAppCard.modelData.name
                                font.family: "Google Sans"
                                font.pixelSize: 13
                                font.bold: true
                                color: Colors.cfg.textBright
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                visible: savedAppCard.modelData.active === true
                                implicitWidth: playingBadgeLbl.implicitWidth + 14
                                implicitHeight: 20
                                radius: Config.m3PillRadius(height)
                                color: Colors.m3SecondaryContainer

                                Text {
                                    id: playingBadgeLbl
                                    anchors.centerIn: parent
                                    text: qsTr("Playing")
                                    font.family: "Google Sans"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Colors.m3OnSecondaryContainer
                                }
                            }

                            Text {
                                text: savedAppCard.currentMute ? qsTr("Muted") : (savedAppCard.currentVol + "%")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.bold: true
                                color: savedAppCard.currentMute ? tabRoot.onErrorContainer : Colors.cfg.primary
                            }

                            Rectangle {
                                implicitWidth: 26
                                implicitHeight: 26
                                radius: Config.m3PillRadius(width)
                                color: forgetAppMa.containsMouse ? tabRoot.errorContainer : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "close"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    color: forgetAppMa.containsMouse ? tabRoot.onErrorContainer : Colors.cfg.textSecondary
                                }

                                MouseArea {
                                    id: forgetAppMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: AudioService.forgetSavedApp(savedAppCard.modelData.key)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                implicitWidth: 30
                                implicitHeight: 30
                                radius: Config.m3PillRadius(width)
                                color: savedAppCard.currentMute
                                    ? tabRoot.errorContainer
                                    : (savedAppMuteMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer)

                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: savedAppCard.currentMute ? "volume_off" : "volume_up"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 16
                                    color: savedAppCard.currentMute
                                        ? tabRoot.onErrorContainer
                                        : (savedAppMuteMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                                }

                                MouseArea {
                                    id: savedAppMuteMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        savedAppCard.currentMute = !savedAppCard.currentMute;
                                        AudioService.toggleSavedAppMute(
                                            savedAppCard.modelData.key,
                                            savedAppCard.currentMute,
                                            savedAppCard.modelData.name,
                                            savedAppCard.modelData.id
                                        );
                                    }
                                }
                            }

                            SettingSlider {
                                id: savedAppSlider
                                Layout.fillWidth: true
                                Layout.preferredHeight: 18
                                showEndMark: true
                                compact: true
                                animated: false
                                from: 0
                                to: 100
                                stepSize: 1
                                value: savedAppCard.currentVol
                                activeColor: savedAppCard.currentMute
                                    ? Qt.alpha(Colors.cfg.primary, 0.4)
                                    : Colors.cfg.primary
                                trackColor: Colors.m3SurfaceContainer
                                radius: 5
                                showFloatingTooltip: false
                                onMoved: (val) => {
                                    var r = Math.round(val);
                                    savedAppCard.currentVol = r;
                                    AudioService.setSavedAppVolume(
                                        savedAppCard.modelData.key,
                                        r,
                                        savedAppCard.modelData.name,
                                        savedAppCard.modelData.id
                                    );
                                }
                                onValueCommitted: (val) => {
                                    var r = Math.round(val);
                                    savedAppCard.currentVol = r;
                                    AudioService.setSavedAppVolume(
                                        savedAppCard.modelData.key,
                                        r,
                                        savedAppCard.modelData.name,
                                        savedAppCard.modelData.id
                                    );
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    SettingCard {
        SettingToggle {
            title: qsTr("Sound Effect (Enabled by Default)")
            description: qsTr("Plays an audio alert when receiving system notifications and timer events")
            checked: Config.cfg.soundEffects
            onToggled: (newState) => {
                Config.cfg.soundEffects = newState;
                Config.save();
            }
        }
    }

    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: qsTr("Select Notification Sound")
                    font.pixelSize: 12
                    font.bold: true
                    font.family: "Google Sans"
                    color: Colors.cfg.text
                }

                Text {
                    text: qsTr("Choose the audio chime for incoming messages and alerts")
                    font.pixelSize: 10
                    font.family: "Google Sans"
                    color: Colors.cfg.textSecondary
                }
            }

            SettingButton {
                icon: "restart_alt"
                text: qsTr("Default")
                compact: true
                onClicked: {
                    Config.cfg.notificationSound = "message.oga";
                    Config.save();
                }
            }
        }

        SettingPills {
            Layout.fillWidth: true
            fillWidth: true
            currentValue: Config.cfg.notificationSound || "message.oga"
            model: [
                { "id": "message.oga", "label": qsTr("Message (Default)") },
                { "id": "complete.oga", "label": qsTr("Chime") },
                { "id": "bell.oga", "label": qsTr("Bell") },
                { "id": "dialog-information.oga", "label": qsTr("Information") },
                { "id": "dialog-warning.oga", "label": qsTr("Warning") }
            ]
            onSelected: (val) => {
                Config.cfg.notificationSound = val;
                Config.save();
                root.playTestSound();
            }
        }

        SettingDivider {}

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            SettingButton {
                icon: "volume_up"
                text: qsTr("Test Current Sound")
                onClicked: root.playTestSound()
            }

            Text {
                text: qsTr("Active sound: ") + (Config.cfg.notificationSound || "message.oga")
                font.pixelSize: 10
                font.family: "Google Sans"
                color: Colors.cfg.textSecondary
            }
        }
    }

    SettingCard {
        SettingToggle {
            title: qsTr("Alerts Popups (Enabled by Default)")
            description: qsTr("Display floating toast popups on the desktop when a notification is triggered")
            checked: Config.cfg.alertsPopups
            onToggled: (newState) => {
                Config.cfg.alertsPopups = newState;
                Config.save();
            }
        }

        SettingDivider {
            visible: Config.cfg.alertsPopups
        }

        SettingSlider {
            visible: Config.cfg.alertsPopups
            title: qsTr("Popup Duration (Timeout)")
            hint: qsTr("Controls how long notification popups stay visible before automatically fading out")
            from: 1500
            to: 12000
            stepSize: 500
            value: (Config.cfg && Config.cfg.notificationTimeout !== undefined) ? Config.cfg.notificationTimeout : 4500
            customValueText: (((Config.cfg && Config.cfg.notificationTimeout !== undefined) ? Config.cfg.notificationTimeout : 4500) / 1000).toFixed(1) + "s"
            showReset: true
            resetValue: 4500
            onValueModified: (val) => {
                Config.cfg.notificationTimeout = Math.round(val);
                Config.saveDebounced(100);
            }
            onValueCommitted: (val) => {
                Config.cfg.notificationTimeout = Math.round(val);
                Config.save();
            }
        }

        SettingDivider {
            visible: Config.cfg.alertsPopups
        }

        SettingPills {
            visible: Config.cfg.alertsPopups
            icon: "aspect_ratio"
            title: qsTr("Popup Screen Position")
            hint: qsTr("Anchor position on screen where toast notification banners appear")
            currentValue: (Config.cfg && Config.cfg.notificationPosition) ? Config.cfg.notificationPosition : "top_right"
            model: [
                { id: "top_right", label: qsTr("Top Right (Default)") },
                { id: "top_center", label: qsTr("Top Center") },
                { id: "top_left", label: qsTr("Top Left") },
                { id: "bottom_right", label: qsTr("Bottom Right") },
                { id: "bottom_center", label: qsTr("Bottom Center") },
                { id: "bottom_left", label: qsTr("Bottom Left") }
            ]
            onSelected: (val) => {
                Config.cfg.notificationPosition = val;
                Config.save();
            }
        }

        SettingDivider {}

        SettingToggle {
            icon: "visibility_off"
            title: qsTr("Privacy Mode")
            hint: qsTr("Hides sensitive message body text from toast popups")
            description: qsTr("Conceal notification preview body text for privacy when sharing screen or recording")
            checked: (Config.cfg && Config.cfg.notificationPrivacy !== undefined) ? Config.cfg.notificationPrivacy : false
            onToggled: (newState) => {
                Config.cfg.notificationPrivacy = newState;
                Config.save();
            }
        }
    }

    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: qsTr("Notification History") + " (" + NotificationService.notifications.length + ")"
                    font.pixelSize: 12
                    font.bold: true
                    font.family: "Google Sans"
                    color: Colors.cfg.text
                }

                Text {
                    text: qsTr("Trigger a test desktop notification banner or clear active history")
                    font.pixelSize: 10
                    font.family: "Google Sans"
                    color: Colors.cfg.textSecondary
                }
            }

            SettingButton {
                variant: "primary"
                icon: "notifications"
                text: qsTr("Send Test")
                onClicked: NotificationService.addNotification("Quickshell", "Notification Center & Sound Alert", "Popups and audio are working seamlessly!", "notifications")
            }

            SettingButton {
                variant: "danger"
                icon: "close"
                text: qsTr("Clear")
                onClicked: NotificationService.clearAll()
            }
        }
    }
}
