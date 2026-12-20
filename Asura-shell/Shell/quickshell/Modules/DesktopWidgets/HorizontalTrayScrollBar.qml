import QtQuick
import qs.Asura

// Reusable M3 Draggable Horizontal Scrollbar for DIY Trays
Item {
    id: sbRoot

    required property var flickable

    readonly property real maxScroll: flickable ? Math.max(0, flickable.contentWidth - flickable.width) : 0
    readonly property bool scrollable: maxScroll > 2 && width > 20
    readonly property real thumbRatio: (flickable && flickable.contentWidth > 0)
        ? Math.max(0.08, Math.min(1.0, flickable.width / flickable.contentWidth))
        : 1.0
    readonly property real thumbW: Math.max(36, Math.round(width * thumbRatio))
    readonly property real travel: Math.max(1, width - thumbW)
    readonly property real scrollFrac: maxScroll > 0 ? Math.max(0, Math.min(1, flickable.contentX / maxScroll)) : 0

    visible: scrollable

    Rectangle {
        id: sbTrack
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: (sbTrackMa.containsMouse || sbThumbMa.containsMouse || sbThumbMa.pressed) ? 6 : 4
        radius: Math.round(height / 2)
        color: Qt.alpha(Colors.cfg.textBright, 0.10)

        Behavior on height { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

        MouseArea {
            id: sbTrackMa
            anchors.fill: parent
            anchors.topMargin: -4
            anchors.bottomMargin: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: (mouse) => {
                if (!sbRoot.flickable || sbRoot.maxScroll <= 0)
                    return;
                var targetThumbX = Math.max(0, Math.min(sbRoot.travel, mouse.x - sbRoot.thumbW * 0.5));
                sbRoot.flickable.contentX = (targetThumbX / sbRoot.travel) * sbRoot.maxScroll;
            }
        }

        Rectangle {
            id: sbThumb
            x: Math.round(sbRoot.scrollFrac * sbRoot.travel)
            anchors.verticalCenter: parent.verticalCenter
            width: sbRoot.thumbW
            height: parent.height
            radius: parent.radius
            color: sbThumbMa.pressed
                ? Colors.cfg.primary
                : (sbThumbMa.containsMouse ? Qt.alpha(Colors.cfg.primary, 0.82) : Qt.alpha(Colors.cfg.textSecondary, 0.55))

            Behavior on color { ColorAnimation { duration: 110 } }

            MouseArea {
                id: sbThumbMa
                anchors.fill: parent
                anchors.topMargin: -5
                anchors.bottomMargin: -5
                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                property real pressGlobalX: 0
                property real startContentX: 0

                onPressed: (mouse) => {
                    mouse.accepted = true;
                    var pt = sbThumbMa.mapToItem(sbRoot, mouse.x, mouse.y);
                    pressGlobalX = pt.x;
                    startContentX = sbRoot.flickable ? sbRoot.flickable.contentX : 0;
                }

                onPositionChanged: (mouse) => {
                    if (!pressed || !sbRoot.flickable || sbRoot.maxScroll <= 0)
                        return;
                    var pt = sbThumbMa.mapToItem(sbRoot, mouse.x, mouse.y);
                    var dx = pt.x - pressGlobalX;
                    var nextX = startContentX + (dx / sbRoot.travel) * sbRoot.maxScroll;
                    sbRoot.flickable.contentX = Math.max(0, Math.min(sbRoot.maxScroll, nextX));
                }
            }
        }
    }
}

