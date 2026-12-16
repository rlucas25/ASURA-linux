import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services

// Compact M3 right-click menu for a desktop widget inside Edit Mode.
Rectangle {
    id: menuCard

    required property string widgetId
    required property real surfaceWidth
    required property real surfaceHeight
    required property real anchorX
    required property real anchorY

    signal dismissed()

    readonly property var widgetObj: {
        var _rev = DesktopWidgetService.dataRevision;
        return DesktopWidgetService.getWidgetById(widgetId);
    }
    readonly property var widgetMeta: widgetObj ? DesktopWidgetService.getWidgetMeta(widgetObj.type) : null
    readonly property int curAngle: widgetObj ? Math.round(Number(widgetObj.rotation || 0)) : 0
    readonly property int curScalePct: widgetObj ? Math.round(Number(widgetObj.scale || 1.0) * 100) : 100

    readonly property int cardW: 224
    readonly property int cardH: menuCol.implicitHeight + 16
    readonly property int pad: 12

    width: cardW
    height: cardH
    x: {
        var tx = anchorX + 4;
        if (tx + cardW + pad > surfaceWidth)
            tx = anchorX - cardW - 4;
        return Math.round(Math.max(pad, Math.min(surfaceWidth - cardW - pad, tx)));
    }
    y: {
        var ty = anchorY + 4;
        if (ty + cardH + pad > surfaceHeight)
            ty = anchorY - cardH - 4;
        return Math.round(Math.max(pad, Math.min(surfaceHeight - cardH - pad, ty)));
    }

    radius: Config.m3ClampedCardRadius(Math.min(cardW, cardH))
    color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.98)

    // Soft floating elevation shadow
    Rectangle {
        anchors.fill: parent
        anchors.margins: -4
        anchors.topMargin: -1
        anchors.bottomMargin: -7
        radius: parent.radius + 4
        color: Qt.rgba(0, 0, 0, 0.34)
        z: -1
    }

    // Absorb stray clicks inside menu
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    ColumnLayout {
        id: menuCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        spacing: 3

        // Header
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 2
            Layout.bottomMargin: 4
            spacing: 8

            Text {
                text: menuCard.widgetMeta ? menuCard.widgetMeta.icon : "widgets"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 16
                color: Colors.cfg.primary
            }

            Text {
                Layout.fillWidth: true
                text: menuCard.widgetMeta ? menuCard.widgetMeta.name : qsTr("Widget")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Colors.cfg.textSecondary
                elide: Text.ElideRight
            }
        }

        WidgetMenuRow {
            icon: "content_copy"
            label: qsTr("Duplicate")
            shortcut: "Ctrl+D"
            onTriggered: {
                DesktopWidgetService.duplicateWidget(menuCard.widgetId);
                menuCard.dismissed();
            }
        }

        WidgetMenuRow {
            visible: menuCard.curAngle !== 0
            icon: "rotate_left"
            label: qsTr("Reset Angle")
            shortcut: menuCard.curAngle + "°"
            onTriggered: {
                DesktopWidgetService.updateWidget(menuCard.widgetId, { "rotation": 0 }, true, true);
                menuCard.dismissed();
            }
        }

        WidgetMenuRow {
            visible: Math.abs(menuCard.curScalePct - 100) >= 2
            icon: "aspect_ratio"
            label: qsTr("Reset Size")
            shortcut: menuCard.curScalePct + "%"
            onTriggered: {
                DesktopWidgetService.updateWidget(menuCard.widgetId, { "scale": 1.0 }, true, true);
                menuCard.dismissed();
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 2
            Layout.bottomMargin: 2
            implicitHeight: 1
            color: Qt.alpha(Colors.cfg.textBright, 0.08)
        }

        WidgetMenuRow {
            icon: "delete"
            label: qsTr("Remove Widget")
            destructive: true
            onTriggered: {
                DesktopWidgetService.removeWidget(menuCard.widgetId);
                menuCard.dismissed();
            }
        }
    }

    component WidgetMenuRow: Rectangle {
        id: rowBtn

        property string icon: ""
        property string label: ""
        property string shortcut: ""
        property bool destructive: false

        signal triggered()

        Layout.fillWidth: true
        implicitHeight: 36
        radius: Math.min(Math.round(implicitHeight / 2), Config.m3ItemRadius)
        color: rowMa.containsMouse
            ? (destructive ? Qt.alpha(Colors.cfg.error, 0.18) : Qt.alpha(Colors.cfg.textBright, 0.08))
            : "transparent"

        Behavior on color { ColorAnimation { duration: 100 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 10
            spacing: 10

            Rectangle {
                implicitWidth: 24
                implicitHeight: 24
                radius: 12
                color: rowBtn.destructive ? Qt.alpha(Colors.cfg.error, 0.15) : Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: rowBtn.icon
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: rowBtn.destructive ? Colors.cfg.error : Colors.cfg.primary
                }
            }

            Text {
                Layout.fillWidth: true
                text: rowBtn.label
                font.family: "Google Sans"
                font.pixelSize: 13
                font.weight: Font.Medium
                color: rowBtn.destructive ? Colors.cfg.error : Colors.cfg.textBright
                elide: Text.ElideRight
            }

            Text {
                visible: rowBtn.shortcut !== ""
                text: rowBtn.shortcut
                font.family: "Google Sans"
                font.pixelSize: 11
                color: Colors.cfg.textSecondary
            }
        }

        MouseArea {
            id: rowMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rowBtn.triggered()
        }
    }
}

