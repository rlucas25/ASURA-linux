import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Asura

RowLayout {
    id: toggleRoot

    property string icon: ""
    property string title: ""
    property string description: ""
    property string hint: ""
    property string hintIcon: "help"
    property bool checked: false
    signal toggled(bool newState)

    Layout.fillWidth: true
    spacing: 14

    Rectangle {
        visible: toggleRoot.icon !== ""
        implicitWidth: 38
        implicitHeight: 38
        radius: Config.m3PillRadius(width)
        color: toggleRoot.checked ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Text {
            anchors.centerIn: parent
            text: toggleRoot.icon
            font.pixelSize: 19
            font.family: "Material Symbols Rounded"
            color: toggleRoot.checked ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary

            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: toggleRoot.description !== "" ? 3 : 0

        RowLayout {
            spacing: 6
            Layout.fillWidth: true

            Text {
                text: toggleRoot.title
                font.pixelSize: 14
                font.bold: true
                font.family: "Google Sans"
                color: Colors.cfg.textBright
            }

            Rectangle {
                visible: toggleRoot.hint !== ""
                implicitWidth: 20
                implicitHeight: 20
                radius: 10
                color: hintMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: toggleRoot.hintIcon
                    font.pixelSize: 12
                    font.family: "Material Symbols Rounded"
                    color: hintMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                }

                MouseArea {
                    id: hintMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.WhatsThisCursor
                }

                ToolTip.visible: hintMa.containsMouse
                ToolTip.text: toggleRoot.hint
                ToolTip.delay: 200
            }

            Item { Layout.fillWidth: true }
        }

        Text {
            visible: toggleRoot.description !== ""
            text: toggleRoot.description
            font.pixelSize: 12
            font.family: "Google Sans"
            color: Colors.cfg.textSecondary
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }

    // Material Design 3 Switch
    Rectangle {
        id: switchTrack

        implicitWidth: 52
        implicitHeight: 32
        radius: Config.m3PillRadius(height)
        color: toggleRoot.checked
            ? Colors.cfg.primary
            : (toggleMa.containsMouse ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.08) : Colors.m3SurfaceContainerHigh)
        border.color: toggleRoot.checked
            ? "transparent"
            : (toggleMa.containsMouse ? Colors.cfg.text : Qt.alpha(Colors.cfg.textSecondary, 0.55))
        border.width: toggleRoot.checked ? 0 : 2
        scale: toggleMa.pressed ? 0.96 : 1.0

        Behavior on color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.centerIn: thumb
            width: 38
            height: 38
            radius: 19
            color: toggleRoot.checked ? Colors.cfg.primary : Colors.cfg.text
            opacity: toggleMa.pressed ? 0.16 : (toggleMa.containsMouse ? 0.08 : 0.0)
            scale: toggleMa.pressed ? 1.05 : (toggleMa.containsMouse ? 1.0 : 0.6)

            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }

        Rectangle {
            id: thumb

            readonly property real targetSize: toggleMa.pressed
                ? 26
                : (toggleRoot.checked ? 24 : (toggleMa.containsMouse ? 18 : 16))

            anchors.verticalCenter: parent.verticalCenter
            width: targetSize
            height: targetSize
            radius: Config.m3PillRadius(height)
            x: toggleRoot.checked
                ? (parent.width - targetSize - 4)
                : ((32 - targetSize) / 2)
            color: toggleRoot.checked
                ? Colors.cfg.on_primary
                : (toggleMa.containsMouse ? Colors.cfg.textBright : Colors.cfg.textSecondary)

            Behavior on x {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            id: toggleMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                toggleRoot.toggled(!toggleRoot.checked);
            }
        }
    }
}
