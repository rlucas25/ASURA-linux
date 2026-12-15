import QtQuick
import QtQuick.Layouts
import qs.Asura

Rectangle {
    id: buttonRoot

    property string text: ""
    property string icon: ""
    property string variant: "secondary"
    property bool disabled: false
    property bool compact: false

    signal clicked()

    implicitWidth: btnRow.implicitWidth + (compact ? 24 : 32)
    implicitHeight: compact ? 34 : 40
    radius: Config.m3PillRadius(implicitHeight)

    color: {
        if (disabled) return Qt.alpha(Colors.m3SurfaceContainerHigh, 0.5);
        if (variant === "primary") {
            return btnMa.pressed ? Qt.darker(Colors.cfg.primary, 1.08) : (btnMa.containsMouse ? Qt.lighter(Colors.cfg.primary, 1.06) : Colors.cfg.primary);
        } else if (variant === "danger") {
            return btnMa.pressed ? Qt.alpha(Colors.cfg.error, 0.30) : (btnMa.containsMouse ? Qt.alpha(Colors.cfg.error, 0.22) : Qt.alpha(Colors.cfg.error, 0.14));
        } else if (variant === "ghost") {
            return btnMa.containsMouse ? Colors.m3SurfaceContainerHigh : "transparent";
        } else {
            return btnMa.pressed ? Colors.m3SecondaryContainer : (btnMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh);
        }
    }

    scale: btnMa.pressed ? 0.96 : 1.0

    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    RowLayout {
        id: btnRow
        anchors.centerIn: parent
        spacing: 7

        Text {
            visible: buttonRoot.icon !== ""
            text: buttonRoot.icon
            font.pixelSize: buttonRoot.compact ? 15 : 18
            font.family: "Material Symbols Rounded"
            color: {
                if (buttonRoot.disabled) return Colors.cfg.textSecondary;
                if (buttonRoot.variant === "primary") return Colors.cfg.on_primary;
                if (buttonRoot.variant === "danger") return Colors.cfg.error;
                return btnMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.text;
            }
        }

        Text {
            visible: buttonRoot.text !== ""
            text: buttonRoot.text
            font.pixelSize: buttonRoot.compact ? 12 : 13
            font.bold: buttonRoot.variant === "primary" || buttonRoot.variant === "secondary"
            font.family: "Google Sans"
            color: {
                if (buttonRoot.disabled) return Colors.cfg.textSecondary;
                if (buttonRoot.variant === "primary") return Colors.cfg.on_primary;
                if (buttonRoot.variant === "danger") return Colors.cfg.error;
                return btnMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright;
            }
        }
    }

    MouseArea {
        id: btnMa
        anchors.fill: parent
        hoverEnabled: !buttonRoot.disabled
        cursorShape: buttonRoot.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: {
            if (!buttonRoot.disabled) {
                buttonRoot.clicked();
            }
        }
    }
}
