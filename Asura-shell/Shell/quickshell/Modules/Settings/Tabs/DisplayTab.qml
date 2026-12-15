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

    Layout.fillWidth: true
    spacing: 22

    Component.onCompleted: {
        BrightnessService.refresh();
        MonitorService.refresh();
    }

    SettingSectionHeader {
        icon: "desktop_windows"
        title: qsTr("Display")
        description: qsTr("Screen brightness, Night Light color temperature, and multi-monitor layout")
    }

    SettingCard {
        SettingSlider {
            title: qsTr("Brightness")
            description: BrightnessService.available
                ? qsTr("Adjust built-in display backlight brightness")
                : qsTr("No hardware backlight detected (external desktop monitor)")
            from: 1
            to: 100
            stepSize: 1
            unit: "%"
            value: BrightnessService.brightness
            customValueText: BrightnessService.brightness + "%"
            showReset: true
            resetValue: 75
            onValueModified: (val) => {
                if (BrightnessService.available)
                    BrightnessService.setBrightness(Math.round(val));
            }
            onValueCommitted: (val) => {
                if (BrightnessService.available)
                    BrightnessService.setBrightness(Math.round(val));
            }
        }

        SettingDivider {}

        SettingToggle {
            icon: "bedtime"
            title: qsTr("Night Light Mode")
            description: qsTr("Warm screen color temperature to reduce eye strain at night (wlsunset)")
            checked: NightLightService.active
            onToggled: (newState) => {
                NightLightService.setEnabled(newState);
                root.showToast(newState ? qsTr("Night Light enabled") : qsTr("Night Light disabled"), "bedtime");
            }
        }

        ColumnLayout {
            visible: NightLightService.active
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: qsTr("Warmth Temperature")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.bold: true
                color: Colors.cfg.textSecondary
            }

            SettingPills {
                currentValue: NightLightService.temperature
                fillWidth: true
                model: [
                    { "label": "2800K (Warm)", "val": 2800 },
                    { "label": "3500K (Default)", "val": 3500 },
                    { "label": "4000K (Mild)", "val": 4000 },
                    { "label": "4500K (Subtle)", "val": 4500 }
                ]
                onSelected: (val) => {
                    NightLightService.setTemperature(val);
                }
            }
        }
    }

    SettingNavGroup {
        SettingNavItem {
            icon: "monitor"
            title: qsTr("Monitors")
            description: qsTr("Resolution, refresh rate, scaling, mirroring, and arrangement canvas")
            statusText: (MonitorService.monitors && MonitorService.monitors.length > 0)
                ? qsTr("%1 display(s)").arg(MonitorService.monitors.length)
                : ""
            showDivider: false
            onClicked: root.pushSubpage("monitors", qsTr("Monitors"), "monitor")
        }
    }
}

