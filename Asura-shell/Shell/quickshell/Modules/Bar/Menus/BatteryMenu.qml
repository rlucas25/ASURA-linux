import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Animations
import qs.Asura
import qs.Services

Item {
    id: root

    property color primary: Colors.cfg.primary
    property color secondary: Colors.cfg.secondary
    property color background: Colors.m3Surface
    property color surfaceContainer: Colors.m3SurfaceContainer
    property color on_primary: Colors.cfg.on_primary
    property color text: Colors.cfg.text

    property alias color1: root.primary
    property alias color2: root.secondary
    property alias foreground: root.on_primary
    property alias textColor: root.text

    readonly property string currentEnergyMode: PowerProfileService.currentProfile

    readonly property bool hasBattery: !!(UPower.displayDevice && UPower.displayDevice.isPresent)
    readonly property bool isCharging: hasBattery && UPower.displayDevice.state === UPowerDeviceState.Charging
    readonly property bool isFullyCharged: hasBattery && UPower.displayDevice.state === UPowerDeviceState.FullyCharged
    readonly property bool isPendingCharge: hasBattery && UPower.displayDevice.state === UPowerDeviceState.PendingCharge
    readonly property int timeToFull: (hasBattery && UPower.displayDevice.timeToFull > 0) ? UPower.displayDevice.timeToFull : 0
    readonly property int timeToEmpty: (hasBattery && UPower.displayDevice.timeToEmpty > 0) ? UPower.displayDevice.timeToEmpty : 0
    readonly property bool chargingAnimActive: root.visible && root.isCharging && !Motion.reduce

    implicitWidth: 360
    implicitHeight: root.hasBattery ? 420 : 326

    function setEnergyMode(modeName) {
        PowerProfileService.setProfile(modeName);
    }

    function formatDuration(totalSeconds) {
        if (!totalSeconds || totalSeconds <= 0)
            return "";
        var mins = Math.round(totalSeconds / 60);
        if (mins < 1)
            return "< 1m";
        var hours = Math.floor(mins / 60);
        var rem = mins % 60;
        if (hours <= 0)
            return rem + "m";
        return rem > 0 ? (hours + "h " + rem + "m") : (hours + "h");
    }

    MenuEntrance {
        id: batteryEntrance

        active: root.visible
        duration: 0
        startOffsetY: 0
        startScale: 1.0
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12
        opacity: batteryEntrance.opacity

        transform: Translate {
            y: batteryEntrance.offsetY
        }

        RowLayout {
            id: header

            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "Energy Management"
                font.pixelSize: 16
                font.bold: true
                color: root.textColor
            }

            Item {
                Layout.fillWidth: true
            }
        }

        ColumnLayout {
            id: statusCard

            readonly property int batteryPercent: UPower.displayDevice ? Math.round(100 * UPower.displayDevice.percentage) : 100
            readonly property real batteryProgress: Math.max(0.0, Math.min(1.0, batteryPercent / 100.0))
            readonly property color barFillColor: (root.isCharging || root.isFullyCharged)
                ? Colors.cfg.success
                : (batteryPercent > 20 ? root.color1 : Colors.cfg.warning)
            readonly property string statusSubtitle: {
                if (root.isCharging) {
                    var ttf = root.formatDuration(root.timeToFull);
                    return ttf !== "" ? (qsTr("Charging") + " • " + ttf) : qsTr("Charging");
                }
                if (root.isFullyCharged)
                    return qsTr("Charged");
                if (root.isPendingCharge)
                    return qsTr("Plugged in");
                var tte = root.formatDuration(root.timeToEmpty);
                return tte !== "" ? (tte + " " + qsTr("left")) : "";
            }
            readonly property string statusIcon: root.isCharging
                ? "bolt"
                : (root.isFullyCharged ? "check_circle" : (root.isPendingCharge ? "power" : "schedule"))

            visible: root.hasBattery
            Layout.fillWidth: true
            spacing: 6

            Item {
                id: batteryBarContainer
                Layout.fillWidth: true
                Layout.preferredHeight: 78

                property real animatedProgress: statusCard.batteryProgress
                property color animatedFillColor: statusCard.barFillColor
                property real liquidActivity: root.chargingAnimActive ? 1.0 : 0.0
                property real shaderTime: 0.0

                Behavior on animatedProgress {
                    NumberAnimation {
                        duration: Motion.emphasized
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.emphasizedCurve
                    }
                }

                Behavior on animatedFillColor {
                    ColorAnimation {
                        duration: Motion.dur(280)
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on liquidActivity {
                    NumberAnimation {
                        duration: Motion.dur(450)
                        easing.type: Easing.OutCubic
                    }
                }

                FrameAnimation {
                    id: liquidClock
                    running: root.visible && (root.chargingAnimActive || batteryBarContainer.liquidActivity > 0.005)
                    onTriggered: {
                        var dt = isFinite(frameTime) ? Math.min(frameTime, 0.05) : 0.016;
                        var rate = Motion.speed > 0 ? (1.0 / Motion.speed) : 1.0;
                        batteryBarContainer.shaderTime = (batteryBarContainer.shaderTime + dt * rate) % 628.3185;
                    }
                }

                ShaderEffect {
                    id: liquidBatteryShader
                    anchors.fill: parent
                    blending: true
                    visible: status !== ShaderEffect.Error

                    readonly property color fillColor: batteryBarContainer.animatedFillColor
                    readonly property color trackColor: Qt.alpha(root.textColor, 0.11)
                    readonly property color highlightColor: Colors.cfg.textBright
                    readonly property vector4d params0: Qt.vector4d(
                        Math.max(1.0, width),
                        Math.max(1.0, height),
                        Config.m3ItemRadius,
                        batteryBarContainer.animatedProgress
                    )
                    readonly property vector4d params1: Qt.vector4d(
                        batteryBarContainer.shaderTime,
                        batteryBarContainer.liquidActivity,
                        0.0,
                        0.0
                    )

                    fragmentShader: Qt.resolvedUrl("../../../Shaders/liquid_battery.frag.qsb")
                }

                // Automatic vector fallback if the GPU driver rejects ShaderEffect
                Rectangle {
                    anchors.fill: parent
                    visible: liquidBatteryShader.status === ShaderEffect.Error
                    radius: Config.m3ItemRadius
                    color: Qt.alpha(root.textColor, 0.11)
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * Math.max(0.04, batteryBarContainer.animatedProgress)
                        radius: Config.m3ItemRadius
                        color: batteryBarContainer.animatedFillColor
                    }
                }

                // Base percentage text on unfilled track (high-contrast even at low %)
                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: statusCard.batteryPercent + "%"
                    color: Colors.cfg.textBright
                    font.pixelSize: 44
                    font.bold: true
                    font.family: "Google Sans"
                }

                // Inverted-contrast percentage text clipped to the filled liquid width
                Item {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * Math.max(0.04, batteryBarContainer.animatedProgress)
                    clip: true

                    Text {
                        x: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: statusCard.batteryPercent + "%"
                        color: root.background
                        font.pixelSize: 44
                        font.bold: true
                        font.family: "Google Sans"
                    }
                }
            }

            // Discrete status line below the battery bar
            RowLayout {
                visible: statusCard.statusSubtitle !== ""
                Layout.fillWidth: true
                Layout.leftMargin: 2
                Layout.rightMargin: 2
                spacing: 5

                Text {
                    text: statusCard.statusIcon
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 14
                    color: (root.isCharging || root.isFullyCharged) ? Colors.cfg.success : Colors.cfg.textSecondary
                    opacity: root.chargingAnimActive ? (0.72 + 0.28 * Math.sin(batteryBarContainer.shaderTime * 2.4)) : 1.0
                }

                Text {
                    Layout.fillWidth: true
                    text: statusCard.statusSubtitle
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.cfg.textSecondary
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }

        Text {
            text: "Power Profile"
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: Colors.cfg.textSecondary
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                topLeftRadius: Config.m3ClampedCardRadius(height)
                topRightRadius: Config.m3ClampedCardRadius(height)
                bottomLeftRadius: Config.m3SegmentInnerRadius
                bottomRightRadius: Config.m3SegmentInnerRadius
                color: root.currentEnergyMode === "performance"
                    ? Colors.m3SecondaryContainer
                    : (perfItemH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter
                        color: root.currentEnergyMode === "performance" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : Colors.m3SurfaceContainerHigh
                        radius: 20

                        Text {
                            anchors.centerIn: parent
                            text: "rocket_launch"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: root.currentEnergyMode === "performance" ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Performance Mode"
                            font.pixelSize: 13
                            font.family: "Google Sans"
                            font.bold: true
                            color: root.currentEnergyMode === "performance" ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Maximum performance of CPU/GPU"
                            font.family: "Google Sans"
                            font.pixelSize: 10
                            color: root.currentEnergyMode === "performance" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                        }
                    }

                    Text {
                        text: root.currentEnergyMode === "performance" ? "radio_button_checked" : "radio_button_unchecked"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: root.currentEnergyMode === "performance" ? Colors.cfg.primary : Colors.cfg.textSecondary
                    }
                }

                HoverHandler {
                    id: perfItemH
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setEnergyMode("performance")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                radius: Config.m3SegmentInnerRadius
                color: root.currentEnergyMode === "balanced"
                    ? Colors.m3SecondaryContainer
                    : (balItemH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter
                        color: root.currentEnergyMode === "balanced" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : Colors.m3SurfaceContainerHigh
                        radius: 20

                        Text {
                            anchors.centerIn: parent
                            text: "balance"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: root.currentEnergyMode === "balanced" ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Balanced Mode"
                            font.pixelSize: 13
                            font.family: "Google Sans"
                            font.bold: true
                            color: root.currentEnergyMode === "balanced" ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Dynamic and intelligent consumption"
                            font.pixelSize: 10
                            font.family: "Google Sans"
                            color: root.currentEnergyMode === "balanced" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                        }
                    }

                    Text {
                        text: root.currentEnergyMode === "balanced" ? "radio_button_checked" : "radio_button_unchecked"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: root.currentEnergyMode === "balanced" ? Colors.cfg.primary : Colors.cfg.textSecondary
                    }
                }

                HoverHandler {
                    id: balItemH
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setEnergyMode("balanced")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                topLeftRadius: Config.m3SegmentInnerRadius
                topRightRadius: Config.m3SegmentInnerRadius
                bottomLeftRadius: Config.m3ClampedCardRadius(height)
                bottomRightRadius: Config.m3ClampedCardRadius(height)
                color: root.currentEnergyMode === "power-saver"
                    ? Colors.m3SecondaryContainer
                    : (savItemH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter
                        color: root.currentEnergyMode === "power-saver" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : Colors.m3SurfaceContainerHigh
                        radius: 20

                        Text {
                            anchors.centerIn: parent
                            text: "energy_savings_leaf"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 20
                            color: root.currentEnergyMode === "power-saver" ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Power Saver Mode"
                            font.pixelSize: 13
                            font.family: "Google Sans"
                            font.bold: true
                            color: root.currentEnergyMode === "power-saver" ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Reduces consumption for maximum autonomy"
                            font.pixelSize: 10
                            font.family: "Google Sans"
                            color: root.currentEnergyMode === "power-saver" ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : Colors.cfg.textSecondary
                        }
                    }

                    Text {
                        text: root.currentEnergyMode === "power-saver" ? "radio_button_checked" : "radio_button_unchecked"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 20
                        color: root.currentEnergyMode === "power-saver" ? Colors.cfg.primary : Colors.cfg.textSecondary
                    }
                }

                HoverHandler {
                    id: savItemH
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setEnergyMode("power-saver")
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
