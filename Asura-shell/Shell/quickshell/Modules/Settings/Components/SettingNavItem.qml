import QtQuick
import QtQuick.Layouts
import qs.Asura

Rectangle {
    id: navRoot

    property string icon: ""
    property string title: ""
    property string description: ""
    property string statusText: ""
    property bool statusAccent: false
    property bool showDivider: false
    property bool isInConstruction: false
    property bool isFirstInGroup: true
    property bool isLastInGroup: true

    signal clicked()

    Layout.fillWidth: true
    implicitHeight: description !== "" ? 70 : 58
    topLeftRadius: isFirstInGroup ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
    topRightRadius: isFirstInGroup ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
    bottomLeftRadius: isLastInGroup ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
    bottomRightRadius: isLastInGroup ? Config.m3ClampedCardRadius(height) : Config.m3SegmentInnerRadius
    color: navMa.pressed
        ? Colors.m3SecondaryContainer
        : (navMa.containsMouse
            ? Qt.alpha(Colors.m3SurfaceContainerHigh, Math.min(1.0, Config.effectiveGeneralOpacity + 0.08))
            : Qt.alpha(Colors.m3SurfaceContainer, Math.min(1.0, Config.effectiveGeneralOpacity + 0.05)))

    Behavior on color {
        ColorAnimation {
            duration: 150
            easing.type: Easing.OutCubic
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        spacing: 14

        Rectangle {
            visible: navRoot.icon !== ""
            implicitWidth: 38
            implicitHeight: 38
            radius: Config.m3PillRadius(width)
            color: navMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3IconContainer

            Behavior on color {
                ColorAnimation { duration: 150 }
            }

            Text {
                anchors.centerIn: parent
                text: navRoot.icon
                font.family: "Material Symbols Rounded"
                font.pixelSize: 19
                color: navMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.primary

                Behavior on color {
                    ColorAnimation { duration: 150 }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: navRoot.description !== "" ? 3 : 0

            Text {
                Layout.fillWidth: true
                text: navRoot.title
                font.family: "Google Sans"
                font.pixelSize: 14
                font.bold: true
                color: Colors.cfg.textBright
                elide: Text.ElideRight
            }

            Text {
                visible: navRoot.description !== ""
                Layout.fillWidth: true
                text: navRoot.description
                font.family: "Google Sans"
                font.pixelSize: 12
                color: Colors.cfg.textSecondary
                elide: Text.ElideRight
            }
        }

        Rectangle {
            visible: navRoot.isInConstruction
            implicitWidth: wipLbl.implicitWidth + 16
            implicitHeight: 24
            radius: Config.m3PillRadius(height)
            color: Qt.alpha(Colors.cfg.warning ? Colors.cfg.warning : Colors.cfg.secondary, 0.14)

            Text {
                id: wipLbl
                anchors.centerIn: parent
                text: qsTr("In construction")
                font.family: "Google Sans"
                font.pixelSize: 10
                font.bold: true
                color: Colors.cfg.warning ? Colors.cfg.warning : Colors.cfg.secondary
            }
        }

        Text {
            visible: !navRoot.isInConstruction && navRoot.statusText !== ""
            text: navRoot.statusText
            font.family: "Google Sans"
            font.pixelSize: 12
            font.bold: navRoot.statusAccent
            color: navRoot.statusAccent ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
            elide: Text.ElideRight
            Layout.maximumWidth: 160
        }

        Text {
            text: "chevron_right"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 20
            color: navMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary

            Behavior on color {
                ColorAnimation { duration: 150 }
            }
        }
    }

    MouseArea {
        id: navMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: navRoot.clicked()
    }
}
