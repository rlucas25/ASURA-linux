import QtQuick
import QtQuick.Layouts
import qs.Asura

Item {
    id: groupRoot

    default property alias content: groupCol.data

    function updateSegmentCorners() {
        var visibleItems = [];
        for (var i = 0; i < groupCol.children.length; i++) {
            var child = groupCol.children[i];
            if (child && child.visible && child.hasOwnProperty("isFirstInGroup")) {
                visibleItems.push(child);
            }
        }
        for (var j = 0; j < visibleItems.length; j++) {
            visibleItems[j].isFirstInGroup = (j === 0);
            visibleItems[j].isLastInGroup = (j === visibleItems.length - 1);
        }
    }

    Layout.fillWidth: true
    implicitHeight: groupCol.implicitHeight

    Component.onCompleted: updateSegmentCorners()

    ColumnLayout {
        id: groupCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 3
        onChildrenChanged: groupRoot.updateSegmentCorners()
    }
}
