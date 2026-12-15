import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Components
import qs.Services

ColumnLayout {
    id: tabRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    readonly property color batteryAccent: {
        if (PowerProfileService.isCharging || PowerProfileService.isFullyCharged)
            return Colors.cfg.success ? Colors.cfg.success : Colors.cfg.primary;
        if (PowerProfileService.batteryPercent <= 20)
            return Colors.cfg.error ? Colors.cfg.error : Colors.cfg.warning;
        return Colors.cfg.primary;
    }

    readonly property var powerModeOptions: {
        var list = [];
        if (PowerProfileService.hasPerformanceProfile) {
            list.push({
                "id": "performance",
                "title": qsTr("Performance"),
                "desc": qsTr("Maximum speed and responsiveness"),
                "icon": "bolt"
            });
        }
        list.push({
            "id": "balanced",
            "title": qsTr("Balanced"),
            "desc": qsTr("Adaptive performance and power efficiency"),
            "icon": "balance"
        });
        list.push({
            "id": "power-saver",
            "title": qsTr("Power Saver"),
            "desc": qsTr("Extend battery life by reducing power draw"),
            "icon": "battery_saver"
        });
        return list;
    }

    Layout.fillWidth: true
    spacing: 22

    SettingSectionHeader {
        icon: "battery_charging_full"
        title: qsTr("Power")
        description: qsTr("Battery status, power profiles, and automatic battery saving rules")
    }

    // Inline Battery Percentage + Charge/Discharge Time Estimate Card
    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            Rectangle {
                implicitWidth: 52
                implicitHeight: 52
                radius: Config.m3PillRadius(width)
                color: Qt.alpha(tabRoot.batteryAccent, 0.16)

                Text {
                    anchors.centerIn: parent
                    text: PowerProfileService.hasBattery
                        ? (PowerProfileService.isCharging ? "battery_charging_full" : (PowerProfileService.batteryPercent <= 20 ? "battery_alert" : "battery_full"))
                        : "power"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 26
                    color: tabRoot.batteryAccent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: PowerProfileService.hasBattery ? (PowerProfileService.batteryPercent + "%") : qsTr("AC Power")
                        font.family: "Google Sans"
                        font.pixelSize: 26
                        font.bold: true
                        color: Colors.cfg.textBright
                    }

                    Rectangle {
                        implicitWidth: stateBadgeTxt.implicitWidth + 16
                        implicitHeight: 24
                        radius: 12
                        color: Qt.alpha(tabRoot.batteryAccent, 0.16)

                        Text {
                            id: stateBadgeTxt
                            anchors.centerIn: parent
                            text: !PowerProfileService.hasBattery
                                ? qsTr("Plugged in")
                                : (PowerProfileService.isFullyCharged ? qsTr("Full") : (PowerProfileService.isCharging ? qsTr("Charging") : qsTr("Discharging")))
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.bold: true
                            color: tabRoot.batteryAccent
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                Text {
                    text: PowerProfileService.formattedTimeEstimate
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: Colors.cfg.textSecondary
                }
            }
        }

        // Visual progress bar for battery percentage
        Rectangle {
            visible: PowerProfileService.hasBattery
            Layout.fillWidth: true
            implicitHeight: 12
            radius: 6
            color: Colors.m3SurfaceContainerHigh
            clip: true

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(10, parent.width * (PowerProfileService.batteryPercent / 100.0))
                radius: 6
                color: tabRoot.batteryAccent

                Behavior on width {
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    // Inline Power Mode selector — M3 Expressive Segmented Cards
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            text: qsTr("Power Mode")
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
                model: tabRoot.powerModeOptions

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: PowerProfileService.currentProfile === modelData.id
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === (tabRoot.powerModeOptions.length - 1)

                    Layout.fillWidth: true
                    implicitHeight: 68
                    topLeftRadius: isFirst ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
                    topRightRadius: isFirst ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
                    bottomLeftRadius: isLast ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
                    bottomRightRadius: isLast ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
                    color: isSelected
                        ? Colors.m3SecondaryContainer
                        : (pmHover.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        spacing: 14

                        Rectangle {
                            implicitWidth: 38
                            implicitHeight: 38
                            radius: Config.m3PillRadius(width)
                            color: isSelected
                                ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16)
                                : Colors.m3SurfaceContainerHigh

                            Behavior on color { ColorAnimation { duration: 160 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 19
                                color: isSelected ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary

                                Behavior on color { ColorAnimation { duration: 160 } }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: modelData.title
                                font.family: "Google Sans"
                                font.pixelSize: 14
                                font.bold: true
                                color: isSelected ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                            }

                            Text {
                                text: modelData.desc
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                color: isSelected ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Text {
                            text: isSelected ? "radio_button_checked" : "radio_button_unchecked"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 22
                            color: isSelected ? Colors.cfg.primary : Colors.cfg.textSecondary

                            Behavior on color { ColorAnimation { duration: 160 } }
                        }
                    }

                    HoverHandler { id: pmHover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            PowerProfileService.setProfile(modelData.id);
                            root.showToast(qsTr("Power mode set to %1").arg(modelData.title), modelData.icon);
                        }
                    }
                }
            }
        }
    }

    // Inline Automatic Power Saver + Eco Mode
    SettingCard {
        SettingToggle {
            icon: "battery_saver"
            title: qsTr("Automatic Power Saver")
            description: qsTr("Automatically switch to Power Saver when discharging reaches %1%").arg(PowerProfileService.autoPowerSaverThreshold)
            checked: PowerProfileService.autoPowerSaverEnabled
            onToggled: (newState) => {
                Config.cfg.autoPowerSaverEnabled = newState;
                Config.save();
                root.showToast(
                    newState ? qsTr("Automatic Power Saver enabled (%1%)").arg(PowerProfileService.autoPowerSaverThreshold) : qsTr("Automatic Power Saver disabled"),
                    "battery_saver"
                );
            }
        }

        SettingDivider {
            visible: PowerProfileService.autoPowerSaverEnabled
        }

        SettingSlider {
            visible: PowerProfileService.autoPowerSaverEnabled
            title: qsTr("Activation Threshold")
            description: qsTr("Battery percentage at which Power Saver automatically turns on")
            from: 5
            to: 50
            stepSize: 5
            unit: "%"
            value: PowerProfileService.autoPowerSaverThreshold
            customValueText: PowerProfileService.autoPowerSaverThreshold + "%"
            showReset: true
            resetValue: 20
            onValueModified: (val) => {
                Config.cfg.autoPowerSaverThreshold = Math.round(val);
                Config.saveDebounced(80);
            }
            onValueCommitted: (val) => {
                Config.cfg.autoPowerSaverThreshold = Math.round(val);
                Config.save();
            }
        }

        SettingDivider {}

        SettingToggle {
            icon: "energy_savings_leaf"
            title: qsTr("Eco Mode (Disable Visual Blur)")
            description: qsTr("Reduces visual effects and background blur to save battery and boost performance")
            checked: (Config.cfg && Config.cfg.ecoMode !== undefined) ? Config.cfg.ecoMode : false
            onToggled: (newState) => {
                Config.cfg.ecoMode = newState;
                Config.cfg.blurEnabled = !newState;
                Config.save();
                Config.applyEcoMode(newState);
            }
        }
    }
}
