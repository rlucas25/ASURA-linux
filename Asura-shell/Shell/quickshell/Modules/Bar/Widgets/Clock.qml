import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Asura
import qs.Modules.Bar.Widgets

Item {
    id: root

    property color textColor: Colors.cfg.textBright
    property alias color1: root.textColor
    property string formattedClock: ""
    property string verticalTimeText: ""
    property string verticalPeriodText: ""
    property string verticalDateText: ""
    readonly property bool isVertical: Config.isBarVertical
    readonly property real iconScale: (typeof Config !== "undefined" && Config.barIconScale !== undefined) ? Config.barIconScale : 1
    readonly property string clockFormat: (Config.cfg && Config.cfg.clockFormat) ? Config.cfg.clockFormat : "time_calendar"
    readonly property bool clock24h: (Config.cfg && Config.cfg.clock24h !== undefined) ? Config.cfg.clock24h : false

    function updateTime() {
        var now = new Date();
        var timeStr = Qt.formatTime(now, root.clock24h ? "HH:mm" : "hh:mm AP");
        switch (root.clockFormat) {
        case "time_only":
            root.formattedClock = timeStr;
            break;
        case "time_day":
            root.formattedClock = timeStr + " • " + Qt.formatDate(now, "ddd");
            break;
        case "time_day_month":
            root.formattedClock = timeStr + " • " + Qt.formatDate(now, "dd MMM");
            break;
        case "time_full":
            root.formattedClock = timeStr + " • " + Qt.formatDate(now, "dddd, dd MMM");
            break;
        case "time_calendar":
        default:
            root.formattedClock = timeStr + " • " + Qt.formatDate(now, "ddd, dd/MM");
            break;
        }

        root.verticalTimeText = root.clock24h
            ? Qt.formatTime(now, "HH\nmm")
            : Qt.formatTime(now, "hh\nmm AP").split(" ")[0];
        root.verticalPeriodText = root.clock24h ? "" : Qt.formatTime(now, "AP");
        var shortDay = Qt.formatDate(now, "ddd").slice(0, 2);
        switch (root.clockFormat) {
        case "time_only":
            root.verticalDateText = "";
            break;
        case "time_day":
            root.verticalDateText = shortDay;
            break;
        case "time_day_month":
            root.verticalDateText = Qt.formatDate(now, "dd\nMMM");
            break;
        case "time_full":
            root.verticalDateText = shortDay + "\n" + Qt.formatDate(now, "dd\nMMM");
            break;
        case "time_calendar":
        default:
            root.verticalDateText = shortDay + "\n" + Qt.formatDate(now, "dd\nMM");
            break;
        }
    }

    implicitWidth: root.isVertical ? verticalColumn.implicitWidth : horizontalText.implicitWidth
    implicitHeight: root.isVertical ? verticalColumn.implicitHeight : horizontalText.implicitHeight
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    Layout.alignment: root.isVertical ? Qt.AlignHCenter : Qt.AlignVCenter
    onIsVerticalChanged: root.updateTime()

    Text {
        id: horizontalText

        visible: !root.isVertical
        anchors.centerIn: parent
        font.family: "Google Sans"
        font.pixelSize: Math.round(15 * root.iconScale)
        font.weight: 500
        lineHeight: 1
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        text: "    " + root.formattedClock + "  "
        color: root.textColor
    }

    ColumnLayout {
        id: verticalColumn

        visible: root.isVertical
        anchors.centerIn: parent
        spacing: Math.round(2 * root.iconScale)

        Text {
            text: root.verticalTimeText
            font.family: "Google Sans"
            font.pixelSize: Math.round(15 * root.iconScale)
            font.weight: 700
            lineHeight: 0.9
            horizontalAlignment: Text.AlignHCenter
            color: root.textColor
            Layout.alignment: Qt.AlignHCenter
        }

        Text {
            visible: !root.clock24h && root.verticalPeriodText.length > 0
            text: root.verticalPeriodText
            font.family: "Google Sans"
            font.pixelSize: Math.round(15 * root.iconScale)
            font.weight: 700
            lineHeight: 0.9
            horizontalAlignment: Text.AlignHCenter
            color: root.textColor
            Layout.alignment: Qt.AlignHCenter
        }

        Rectangle {
            visible: root.verticalDateText.length > 0
            implicitWidth: Math.round(16 * root.iconScale)
            implicitHeight: Math.max(1, Math.round(1.5 * root.iconScale))
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight
            Layout.topMargin: Math.round(2 * root.iconScale)
            Layout.bottomMargin: Math.round(2 * root.iconScale)
            Layout.alignment: Qt.AlignHCenter
            radius: implicitHeight / 2
            color: Qt.alpha(root.textColor, 0.5)
        }

        Text {
            visible: root.verticalDateText.length > 0
            text: root.verticalDateText
            font.family: "Google Sans"
            font.pixelSize: Math.round(15 * root.iconScale)
            font.weight: 700
            lineHeight: 0.9
            horizontalAlignment: Text.AlignHCenter
            color: root.textColor
            Layout.alignment: Qt.AlignHCenter
        }
    }

    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateTime()
    }

    Connections {
        function onClockFormatChanged() {
            root.updateTime();
        }

        function onClock24hChanged() {
            root.updateTime();
        }

        target: Config.cfg
    }

}
