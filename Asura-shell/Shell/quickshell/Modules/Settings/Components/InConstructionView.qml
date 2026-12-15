import QtQuick
import QtQuick.Layouts
import qs.Asura

ColumnLayout {
    id: placeholderRoot

    property string icon: "construction"
    property string title: qsTr("In construction")
    property string subtitle: qsTr("This feature is currently under development and will be available in a future update.")

    Layout.fillWidth: true
    spacing: 20

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: innerCol.implicitHeight + 72
        radius: Config.m3CardRadius
        color: Colors.m3SurfaceContainer

        ColumnLayout {
            id: innerCol
            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 420)
            spacing: 14

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 64
                implicitHeight: 64
                radius: Config.m3PillRadius(width)
                color: Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: placeholderRoot.icon
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 30
                    color: Colors.cfg.primary
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: badgeText.implicitWidth + 20
                implicitHeight: 26
                radius: Config.m3PillRadius(height)
                color: Qt.alpha(Colors.cfg.warning ? Colors.cfg.warning : Colors.cfg.secondary, 0.14)

                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: qsTr("In construction")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.bold: true
                    color: Colors.cfg.warning ? Colors.cfg.warning : Colors.cfg.secondary
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: placeholderRoot.title
                font.family: "Google Sans"
                font.pixelSize: 18
                font.bold: true
                color: Colors.cfg.textBright
                wrapMode: Text.Wrap
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: placeholderRoot.subtitle
                font.family: "Google Sans"
                font.pixelSize: 13
                lineHeight: 1.45
                color: Colors.cfg.textSecondary
                wrapMode: Text.Wrap
            }
        }
    }
}
