import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Animations
import qs.Asura
import qs.Components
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

    readonly property color errorContainer: Qt.alpha(Colors.cfg.error, 0.22)
    readonly property color onErrorContainer: Colors.cfg.error
    readonly property int cardRadius: Math.min(18, Config.m3CardRadius)
    readonly property int maxPopoverHeight: 520
    readonly property int maxAppsViewportHeight: 220

    property bool outputSelectorOpen: false
    property bool inputSelectorOpen: false

    implicitWidth: 360
    implicitHeight: Math.min(maxPopoverHeight, Math.max(210, Math.ceil(mainCol.implicitHeight + 28)))
    clip: true

    onImplicitHeightChanged: {
        if (implicitHeight > 0)
            AudioService.menuPreferredHeight = implicitHeight;
    }

    onVisibleChanged: {
        if (visible) {
            AudioService.refresh();
            AudioService.menuPreferredHeight = implicitHeight;
        } else {
            root.outputSelectorOpen = false;
            root.inputSelectorOpen = false;
        }
    }

    Component.onCompleted: {
        AudioService.menuPreferredHeight = implicitHeight;
    }

    MenuEntrance {
        id: soundEntrance
        active: root.visible
        duration: 320
        startOffsetY: 14
    }

    // Transparent root so Bar.qml / VerticalBar.qml's blurred translucent backgroundSurface shows through
    Rectangle {
        anchors.fill: parent
        radius: Config.m3ContainerRadius
        color: "transparent"

        ColumnLayout {
            id: mainCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 14
            spacing: 12
            opacity: soundEntrance.opacity
            transform: Translate {
                y: soundEntrance.offsetY
            }

            // Header: High-contrast title + circular tonal settings button
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: qsTr("Audio Control")
                    font.family: "Google Sans"
                    font.pixelSize: 16
                    font.bold: true
                    color: Colors.cfg.textBright
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: Config.m3PillRadius(width)
                    color: audioSettingsMa.containsMouse
                        ? Colors.m3SecondaryContainer
                        : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: "tune"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 17
                        color: audioSettingsMa.containsMouse
                            ? Colors.m3OnSecondaryContainer
                            : Colors.cfg.textBright
                    }

                    MouseArea {
                        id: audioSettingsMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            MenuService.closeAll();
                            MenuService.openSettingsTab("notifications");
                        }
                    }
                }
            }

            // Master Output & Input Tonal Card (borderless surfaceContainer)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: masterCol.implicitHeight + 28
                radius: root.cardRadius
                color: Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

                ColumnLayout {
                    id: masterCol
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 14

                    // --- Master Output ---
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: qsTr("Master Output")
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.bold: true
                                color: Colors.cfg.textBright
                            }

                            // Compact tonal device selector pill
                            Rectangle {
                                Layout.maximumWidth: 160
                                implicitWidth: Math.min(160, outDevRow.implicitWidth + 16)
                                implicitHeight: 24
                                radius: Config.m3PillRadius(height)
                                color: (root.outputSelectorOpen || outPillMa.containsMouse)
                                    ? Colors.m3SecondaryContainer
                                    : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                Behavior on color { ColorAnimation { duration: 130 } }

                                RowLayout {
                                    id: outDevRow
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 6
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true
                                        text: AudioService.defaultOutputLabel
                                        font.family: "Google Sans"
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        color: (root.outputSelectorOpen || outPillMa.containsMouse)
                                            ? Colors.m3OnSecondaryContainer
                                            : Colors.cfg.textSecondary
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: root.outputSelectorOpen ? "expand_less" : "expand_more"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 14
                                        color: (root.outputSelectorOpen || outPillMa.containsMouse)
                                            ? Colors.m3OnSecondaryContainer
                                            : Colors.cfg.textSecondary
                                    }
                                }

                                MouseArea {
                                    id: outPillMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.outputSelectorOpen = !root.outputSelectorOpen;
                                        if (root.outputSelectorOpen)
                                            root.inputSelectorOpen = false;
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: AudioService.masterMuted ? qsTr("Muted") : (AudioService.masterVolume + "%")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.bold: true
                                color: AudioService.masterMuted ? root.onErrorContainer : Colors.cfg.primary
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                implicitWidth: 30
                                implicitHeight: 30
                                radius: Config.m3PillRadius(width)
                                color: AudioService.masterMuted
                                    ? root.errorContainer
                                    : (masterMuteMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity))

                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: AudioService.masterMuted ? "volume_off" : "volume_up"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 17
                                    color: AudioService.masterMuted
                                        ? root.onErrorContainer
                                        : (masterMuteMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                                }

                                MouseArea {
                                    id: masterMuteMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: AudioService.toggleMasterMute()
                                }
                            }

                            SettingSlider {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 18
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
                                radius: 5
                                showFloatingTooltip: false
                                onMoved: (val) => AudioService.setMasterVolume(Math.round(val))
                                onValueCommitted: (val) => AudioService.setMasterVolume(Math.round(val))
                            }
                        }

                        // Inline Output Device List
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: root.outputSelectorOpen
                            spacing: 4

                            Repeater {
                                model: AudioService.outputDevices

                                delegate: Rectangle {
                                    id: outDevItem
                                    required property var modelData
                                    readonly property bool isActive: modelData.name === AudioService.defaultOutputName

                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: Config.m3ItemRadius
                                    color: isActive
                                        ? Colors.m3SecondaryContainer
                                        : (outDevItemMa.containsMouse ? Colors.m3SurfaceContainerHigh : "transparent")

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Text {
                                            text: outDevItem.modelData.icon || "speaker"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 16
                                            color: outDevItem.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: outDevItem.modelData.shortName || outDevItem.modelData.description
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.weight: outDevItem.isActive ? Font.DemiBold : Font.Normal
                                            color: outDevItem.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: outDevItem.isActive
                                            text: "check"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 15
                                            color: Colors.m3OnSecondaryContainer
                                        }
                                    }

                                    MouseArea {
                                        id: outDevItemMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            AudioService.setDefaultOutput(outDevItem.modelData.name);
                                            root.outputSelectorOpen = false;
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // --- Input (Microphone) ---
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: qsTr("Input")
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.bold: true
                                color: Colors.cfg.textBright
                            }

                            // Compact tonal input device selector pill
                            Rectangle {
                                Layout.maximumWidth: 185
                                implicitWidth: Math.min(185, inDevRow.implicitWidth + 16)
                                implicitHeight: 24
                                radius: Config.m3PillRadius(height)
                                color: (root.inputSelectorOpen || inPillMa.containsMouse)
                                    ? Colors.m3SecondaryContainer
                                    : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

                                Behavior on color { ColorAnimation { duration: 130 } }

                                RowLayout {
                                    id: inDevRow
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 6
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true
                                        text: AudioService.defaultInputLabel
                                        font.family: "Google Sans"
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        color: (root.inputSelectorOpen || inPillMa.containsMouse)
                                            ? Colors.m3OnSecondaryContainer
                                            : Colors.cfg.textSecondary
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: root.inputSelectorOpen ? "expand_less" : "expand_more"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 14
                                        color: (root.inputSelectorOpen || inPillMa.containsMouse)
                                            ? Colors.m3OnSecondaryContainer
                                            : Colors.cfg.textSecondary
                                    }
                                }

                                MouseArea {
                                    id: inPillMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.inputSelectorOpen = !root.inputSelectorOpen;
                                        if (root.inputSelectorOpen)
                                            root.outputSelectorOpen = false;
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: AudioService.micMuted ? qsTr("Muted") : (AudioService.micVolume + "%")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.bold: true
                                color: AudioService.micMuted ? root.onErrorContainer : Colors.cfg.primary
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                implicitWidth: 30
                                implicitHeight: 30
                                radius: Config.m3PillRadius(width)
                                color: AudioService.micMuted
                                    ? root.errorContainer
                                    : (micMuteMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity))

                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: AudioService.micMuted ? "mic_off" : "mic"
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 17
                                    color: AudioService.micMuted
                                        ? root.onErrorContainer
                                        : (micMuteMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                                }

                                MouseArea {
                                    id: micMuteMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: AudioService.toggleMicMute()
                                }
                            }

                            SettingSlider {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 18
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
                                radius: 5
                                showFloatingTooltip: false
                                onMoved: (val) => AudioService.setMicVolume(Math.round(val))
                                onValueCommitted: (val) => AudioService.setMicVolume(Math.round(val))
                            }
                        }

                        // Inline Input Device List
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: root.inputSelectorOpen
                            spacing: 4

                            Repeater {
                                model: AudioService.inputDevices

                                delegate: Rectangle {
                                    id: inDevItem
                                    required property var modelData
                                    readonly property bool isActive: modelData.name === AudioService.defaultInputName

                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: Config.m3ItemRadius
                                    color: isActive
                                        ? Colors.m3SecondaryContainer
                                        : (inDevItemMa.containsMouse ? Colors.m3SurfaceContainerHigh : "transparent")

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Text {
                                            text: inDevItem.modelData.icon || "mic"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 16
                                            color: inDevItem.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: inDevItem.modelData.shortName || inDevItem.modelData.description
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.weight: inDevItem.isActive ? Font.DemiBold : Font.Normal
                                            color: inDevItem.isActive ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: inDevItem.isActive
                                            text: "check"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 15
                                            color: Colors.m3OnSecondaryContainer
                                        }
                                    }

                                    MouseArea {
                                        id: inDevItemMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            AudioService.setDefaultInput(inDevItem.modelData.name);
                                            root.inputSelectorOpen = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Applications Section Header: "Applications" + tonal pill badge (matching Clipboard)
            RowLayout {
                Layout.fillWidth: true
                visible: AudioService.appStreams.length > 0
                spacing: 8

                Text {
                    text: qsTr("Applications")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: Colors.cfg.textBright
                }

                Rectangle {
                    implicitWidth: Math.max(22, appCountLbl.implicitWidth + 14)
                    implicitHeight: 20
                    radius: Config.m3PillRadius(height)
                    color: Colors.m3SecondaryContainer

                    Text {
                        id: appCountLbl
                        anchors.centerIn: parent
                        text: AudioService.appStreams.length.toString()
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.bold: true
                        color: Colors.m3OnSecondaryContainer
                    }
                }

                Item { Layout.fillWidth: true }
            }

            // Dynamic-height Applications List with internal scrolling beyond maxAppsViewportHeight
            Flickable {
                id: appsFlick
                visible: AudioService.appStreams.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(root.maxAppsViewportHeight, appsCol.implicitHeight)
                contentWidth: width
                contentHeight: appsCol.implicitHeight
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    width: 4
                }

                ColumnLayout {
                    id: appsCol
                    width: appsFlick.width
                    spacing: 8

                    Repeater {
                        model: AudioService.appStreams

                        delegate: Rectangle {
                            id: appCardRoot
                            required property var modelData
                            property int currentVol: appCardRoot.modelData ? (appCardRoot.modelData.volume !== undefined ? appCardRoot.modelData.volume : 100) : 100
                            property bool currentMute: appCardRoot.modelData ? (appCardRoot.modelData.muted !== undefined ? appCardRoot.modelData.muted : false) : false

                            Layout.fillWidth: true
                            implicitHeight: appCardCol.implicitHeight + 20
                            radius: root.cardRadius
                            color: Qt.alpha(Colors.m3SurfaceContainer, Config.effectiveGeneralOpacity)

                            Binding {
                                target: appCardRoot
                                property: "currentVol"
                                value: appCardRoot.modelData ? appCardRoot.modelData.volume : 0
                                when: !appSlider.pressed
                            }

                            Binding {
                                target: appCardRoot
                                property: "currentMute"
                                value: appCardRoot.modelData ? appCardRoot.modelData.muted : false
                            }

                            ColumnLayout {
                                id: appCardCol
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    ThemedIcon {
                                        size: 18
                                        source: appCardRoot.modelData.icon || "audio-x-generic"
                                        color: Colors.cfg.primary
                                        fallbackGlyph: "music_note"
                                    }

                                    Text {
                                        text: appCardRoot.modelData.name
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Colors.cfg.textBright
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: appCardRoot.currentMute ? qsTr("Muted") : (appCardRoot.currentVol + "%")
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: appCardRoot.currentMute ? root.onErrorContainer : Colors.cfg.primary
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        implicitWidth: 28
                                        implicitHeight: 28
                                        radius: Config.m3PillRadius(width)
                                        color: appCardRoot.currentMute
                                            ? root.errorContainer
                                            : (appMuteMa.containsMouse ? Colors.m3SecondaryContainer : Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity))

                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: appCardRoot.currentMute ? "volume_off" : "volume_up"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 16
                                            color: appCardRoot.currentMute
                                                ? root.onErrorContainer
                                                : (appMuteMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright)
                                        }

                                        MouseArea {
                                            id: appMuteMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                appCardRoot.currentMute = !appCardRoot.currentMute;
                                                AudioService.toggleAppMute(appCardRoot.modelData.id, appCardRoot.modelData.name);
                                            }
                                        }
                                    }

                                    SettingSlider {
                                        id: appSlider
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 18
                                        showEndMark: true
                                        compact: true
                                        animated: false
                                        from: 0
                                        to: 100
                                        stepSize: 1
                                        value: appCardRoot.currentVol
                                        activeColor: appCardRoot.currentMute
                                            ? Qt.alpha(Colors.cfg.primary, 0.4)
                                            : Colors.cfg.primary
                                        trackColor: Colors.m3SurfaceContainerHigh
                                        radius: 5
                                        showFloatingTooltip: false
                                        onMoved: (val) => {
                                            var r = Math.round(val);
                                            appCardRoot.currentVol = r;
                                            AudioService.setAppVolume(appCardRoot.modelData.id, r, appCardRoot.modelData.name);
                                        }
                                        onValueCommitted: (val) => {
                                            var r = Math.round(val);
                                            appCardRoot.currentVol = r;
                                            AudioService.setAppVolume(appCardRoot.modelData.id, r, appCardRoot.modelData.name);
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
