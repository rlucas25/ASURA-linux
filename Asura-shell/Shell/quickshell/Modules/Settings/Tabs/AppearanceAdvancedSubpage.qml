import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Components
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    Layout.fillWidth: true
    spacing: 22

    SettingSectionHeader {
        icon: "opacity"
        title: qsTr("Glassmorphism & Translucency")
        description: qsTr("Global interface transparency and GPU background blur depth across all shell surfaces")
    }

    SettingCard {
        SettingSlider {
            title: qsTr("General Interface Opacity")
            value: Config.effectiveGeneralOpacity
            from: 0.3
            to: 1
            stepSize: 0.01
            showReset: true
            resetValue: 0.85
            customValueText: Math.round(Config.effectiveGeneralOpacity * 100) + "%"
            onValueModified: (val) => {
                Config.cfg.generalOpacity = val;
                Config.saveDebounced(80);
            }
            onValueCommitted: (val) => {
                Config.cfg.generalOpacity = val;
                Config.save();
            }
        }

        SettingDivider {}

        SettingToggle {
            title: qsTr("Interface Blur (Glassmorphism)")
            checked: (Config.cfg && Config.cfg.blurEnabled !== undefined) ? Config.cfg.blurEnabled : true
            onToggled: (newState) => {
                Config.cfg.blurEnabled = newState;
                Config.save();
                BlurService.applyBlur(newState, Config.effectiveBlurStrength);
            }
        }

        SettingSlider {
            id: blurStrengthSlider

            readonly property int minBlur: 2
            readonly property int maxBlur: 24
            readonly property int currentBlurSize: {
                var st = Config.effectiveBlurStrength;
                if (st === "light") return 4;
                if (st === "balanced") return 10;
                if (st === "strong") return 16;
                if (st === "maximum") return 22;
                var num = parseInt(st);
                return (!isNaN(num) && num > 0) ? Math.max(minBlur, Math.min(maxBlur, num)) : 3;
            }

            visible: Config.cfg && (Config.cfg.blurEnabled === undefined || Config.cfg.blurEnabled)
            title: qsTr("Blur Intensity")
            value: currentBlurSize
            from: minBlur
            to: maxBlur
            stepSize: 1
            unit: "px"
            showReset: true
            resetValue: 3
            onValueModified: (val) => {
                Config.cfg.blurStrength = String(Math.round(val));
                Config.saveDebounced(80);
            }
            onValueCommitted: (val) => {
                Config.cfg.blurStrength = String(Math.round(val));
                Config.save();
                BlurService.applyBlur(true, String(Math.round(val)));
            }
        }
    }

    SettingSectionHeader {
        icon: "rounded_corner"
        title: qsTr("Shapes & Curvature Geometry")
        description: qsTr("Corner roundness for all shell menus, launchers, notifications, and floating windows")
    }

    SettingCard {
        SettingSlider {
            title: qsTr("General Corner Curvature")
            value: Config.effectiveGeneralRadius
            from: 0
            to: 36
            stepSize: 1
            unit: "px"
            showReset: true
            resetValue: 20
            onValueModified: (val) => {
                Config.cfg.generalRadius = Math.round(val);
                Config.saveDebounced(80);
            }
            onValueCommitted: (val) => {
                Config.cfg.generalRadius = Math.round(val);
                Config.save();
            }
        }

        SettingPills {
            currentValue: Config.effectiveGeneralRadius
            model: [
                { "label": qsTr("Sharp"), "val": 0 },
                { "label": qsTr("Subtle"), "val": 10 },
                { "label": qsTr("Modern"), "val": 20 },
                { "label": qsTr("Smooth"), "val": 28 },
                { "label": qsTr("Pill"), "val": 36 }
            ]
            onSelected: (val) => {
                Config.cfg.generalRadius = val;
                Config.save();
            }
        }
    }

    GtkTab {
        settingsRoot: subRoot.settingsRoot
        visible: true
    }
}

