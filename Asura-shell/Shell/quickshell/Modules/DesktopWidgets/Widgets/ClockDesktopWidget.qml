import QtQuick
import QtQuick.Layouts
import qs.Asura

Item {
    id: clockRoot

    property string widgetMode: "minimal"
    property var widgetOptions: ({})
    property real widgetScale: 1.0
    property bool previewMode: false

    readonly property bool use24h: (widgetOptions && widgetOptions.use24h !== undefined)
        ? Boolean(widgetOptions.use24h)
        : Boolean(Config.cfg && Config.cfg.clock24h)

    property string hoursText: "12"
    property string minutesText: "00"
    property string ampmText: ""
    property string dateText: ""
    property string weekdayText: ""

    readonly property color inkPrimary: Colors.cfg.textBright
    readonly property color inkAccent: Colors.cfg.primary
    readonly property color inkMuted: Colors.m3OnSecondaryContainer
    readonly property color shadowTint: Qt.rgba(0, 0, 0, 0.42)

    function _refreshClock() {
        var now = new Date();
        var h = now.getHours();
        var m = now.getMinutes();
        var suffix = "";
        if (!use24h) {
            suffix = h >= 12 ? "PM" : "AM";
            h = h % 12;
            if (h === 0)
                h = 12;
        }
        hoursText = (h < 10 ? "0" : "") + h;
        minutesText = (m < 10 ? "0" : "") + m;
        ampmText = suffix;
        weekdayText = Qt.formatDateTime(now, "dddd");
        dateText = Qt.formatDateTime(now, "MMM d");
    }

    onUse24hChanged: _refreshClock()
    Component.onCompleted: _refreshClock()

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: clockRoot._refreshClock()
    }

    // 1. Minimal Digital Mode — crisp single-line editorial time
    Item {
        visible: clockRoot.widgetMode === "minimal"
        anchors.fill: parent

        Row {
            anchors.centerIn: parent
            spacing: Math.round(4 * clockRoot.widgetScale)

            Item {
                width: minShadow.implicitWidth
                height: minShadow.implicitHeight
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: minShadow
                    x: Math.max(1, Math.round(2 * clockRoot.widgetScale))
                    y: Math.max(2, Math.round(3 * clockRoot.widgetScale))
                    text: clockRoot.hoursText + ":" + clockRoot.minutesText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(10, Math.round(74 * clockRoot.widgetScale))
                    font.weight: Font.DemiBold
                    font.letterSpacing: -1.5 * clockRoot.widgetScale
                    color: clockRoot.shadowTint
                }

                Text {
                    text: minShadow.text
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(10, Math.round(74 * clockRoot.widgetScale))
                    font.weight: Font.DemiBold
                    font.letterSpacing: -1.5 * clockRoot.widgetScale
                    color: clockRoot.inkPrimary
                }
            }

            Rectangle {
                visible: !clockRoot.use24h && clockRoot.ampmText !== ""
                anchors.top: parent.top
                anchors.topMargin: Math.round(14 * clockRoot.widgetScale)
                width: ampmMinLbl.implicitWidth + Math.round(12 * clockRoot.widgetScale)
                height: ampmMinLbl.implicitHeight + Math.round(6 * clockRoot.widgetScale)
                radius: Config.m3PillRadius(height)
                color: Qt.alpha(Colors.m3SecondaryContainer, 0.88)

                Text {
                    id: ampmMinLbl
                    anchors.centerIn: parent
                    text: clockRoot.ampmText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(6, Math.round(12 * clockRoot.widgetScale))
                    font.weight: Font.Bold
                    color: clockRoot.inkMuted
                }
            }
        }
    }

    // 2. Stacked / Editorial Mode — expressive hours over tonal minutes
    Item {
        visible: clockRoot.widgetMode === "stacked"
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            spacing: Math.round(-18 * clockRoot.widgetScale)

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: stackHrShadow.implicitWidth
                height: stackHrShadow.implicitHeight

                Text {
                    id: stackHrShadow
                    x: Math.max(1, Math.round(2 * clockRoot.widgetScale))
                    y: Math.max(2, Math.round(4 * clockRoot.widgetScale))
                    text: clockRoot.hoursText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(92 * clockRoot.widgetScale))
                    font.weight: Font.Bold
                    font.letterSpacing: -3 * clockRoot.widgetScale
                    color: clockRoot.shadowTint
                }

                Text {
                    text: clockRoot.hoursText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(92 * clockRoot.widgetScale))
                    font.weight: Font.Bold
                    font.letterSpacing: -3 * clockRoot.widgetScale
                    color: clockRoot.inkPrimary
                }
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: stackMinShadow.implicitWidth
                height: stackMinShadow.implicitHeight

                Text {
                    id: stackMinShadow
                    x: Math.max(1, Math.round(2 * clockRoot.widgetScale))
                    y: Math.max(2, Math.round(4 * clockRoot.widgetScale))
                    text: clockRoot.minutesText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(92 * clockRoot.widgetScale))
                    font.weight: Font.Bold
                    font.letterSpacing: -3 * clockRoot.widgetScale
                    color: clockRoot.shadowTint
                }

                Text {
                    text: clockRoot.minutesText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(12, Math.round(92 * clockRoot.widgetScale))
                    font.weight: Font.Bold
                    font.letterSpacing: -3 * clockRoot.widgetScale
                    color: clockRoot.inkAccent
                }
            }

            Rectangle {
                visible: !clockRoot.use24h && clockRoot.ampmText !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                width: ampmStackLbl.implicitWidth + Math.round(14 * clockRoot.widgetScale)
                height: ampmStackLbl.implicitHeight + Math.round(4 * clockRoot.widgetScale)
                radius: Config.m3PillRadius(height)
                color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.84)

                Text {
                    id: ampmStackLbl
                    anchors.centerIn: parent
                    text: clockRoot.ampmText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(6, Math.round(11 * clockRoot.widgetScale))
                    font.weight: Font.Bold
                    color: clockRoot.inkPrimary
                }
            }
        }
    }

    // 3. Clock + Date Mode — M3 tonal pill card with weekday, date, and digital time
    Rectangle {
        visible: clockRoot.widgetMode === "clock_date"
        anchors.fill: parent
        radius: Math.min(Math.round(height / 2), Math.max(0, Math.round(Config.m3ContainerRadius * 1.15 * clockRoot.widgetScale)))
        color: Qt.alpha(Colors.m3SurfaceContainer, Math.max(0.58, Config.effectiveGeneralOpacity * 0.78))

        Column {
            anchors.centerIn: parent
            spacing: Math.round(2 * clockRoot.widgetScale)

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(6 * clockRoot.widgetScale)

                Text {
                    text: clockRoot.weekdayText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(6, Math.round(14 * clockRoot.widgetScale))
                    font.weight: Font.Medium
                    color: clockRoot.inkAccent
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    width: Math.max(3, Math.round(4 * clockRoot.widgetScale))
                    height: width
                    radius: width / 2
                    color: Qt.alpha(clockRoot.inkPrimary, 0.45)
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: clockRoot.dateText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(6, Math.round(14 * clockRoot.widgetScale))
                    font.weight: Font.Medium
                    color: Qt.alpha(clockRoot.inkPrimary, 0.86)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(6 * clockRoot.widgetScale)

                Text {
                    text: clockRoot.hoursText + ":" + clockRoot.minutesText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(10, Math.round(62 * clockRoot.widgetScale))
                    font.weight: Font.DemiBold
                    font.letterSpacing: -1.2 * clockRoot.widgetScale
                    color: clockRoot.inkPrimary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible: !clockRoot.use24h && clockRoot.ampmText !== ""
                    text: clockRoot.ampmText
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(6, Math.round(15 * clockRoot.widgetScale))
                    font.weight: Font.Bold
                    color: clockRoot.inkAccent
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
