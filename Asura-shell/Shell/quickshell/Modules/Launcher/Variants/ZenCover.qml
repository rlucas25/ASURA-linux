import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Asura
import qs.Modules.Launcher
import qs.Services

// Pluggable "Zen" cover ("capa" / resting view) for AppLauncher.
// Works automatically in all 5 launcher positions (Bottom, Top, Left, Right, Center)
// and all integration hosts (Dock morph, Bar capsule, Standalone edge, Center modal).
Item {
    id: coverRoot

    property var launcher: null
    property bool isOpen: false
    property real uiScale: launcher ? launcher.uiScale : 1.0
    property bool compact: false

    property var currentTime: new Date()
    readonly property bool clock24h: (Config.cfg && Config.cfg.clock24h !== undefined) ? Config.cfg.clock24h : false
    readonly property string displayUserName: {
        var raw = (typeof LockScreenService !== "undefined" && LockScreenService.username)
            ? String(LockScreenService.username).trim()
            : "";
        if (raw === "" && typeof Quickshell !== "undefined" && typeof Quickshell.env === "function") {
            raw = String(Quickshell.env("USER") || Quickshell.env("LOGNAME") || "").trim();
        }
        return raw;
    }
    readonly property string formattedHours: {
        var h = coverRoot.currentTime.getHours();
        if (coverRoot.clock24h)
            return (h < 10 ? "0" : "") + h;
        var h12 = h % 12;
        if (h12 === 0)
            h12 = 12;
        return (h12 < 10 ? "0" : "") + h12;
    }
    readonly property string amPmText: coverRoot.currentTime.getHours() >= 12 ? "PM" : "AM"

    readonly property var recentApps: {
        var ids = AppLauncherState.recentIds || [];
        var apps = (launcher && launcher.allApps) ? launcher.allApps : [];
        if (ids.length === 0 || apps.length === 0)
            return [];
        var byId = {};
        for (var i = 0; i < apps.length; i++) {
            if (apps[i] && apps[i].id)
                byId[apps[i].id] = apps[i];
        }
        var out = [];
        for (var j = 0; j < ids.length && out.length < 6; j++) {
            var entry = byId[ids[j]];
            if (entry)
                out.push(entry);
        }
        return out;
    }

    implicitHeight: mainCol.implicitHeight
    height: implicitHeight

    Timer {
        interval: 10000
        running: coverRoot.isOpen && coverRoot.visible
        repeat: true
        onTriggered: coverRoot.currentTime = new Date()
    }

    onIsOpenChanged: {
        if (isOpen)
            currentTime = new Date();
    }

    Column {
        id: mainCol
        width: parent.width
        spacing: Math.round(10 * coverRoot.uiScale)

        // Hero clock & living day/night wave card
        Rectangle {
            id: restCard
            width: parent.width
            implicitHeight: Math.round((coverRoot.compact ? 96 : 112) * coverRoot.uiScale)
            height: implicitHeight
            radius: Config.m3CardRadius
            color: Colors.m3SurfaceContainer
            clip: true

            Image {
                anchors.fill: parent
                visible: Config.wallpaperUrl !== ""
                source: Config.wallpaperUrl
                fillMode: Image.PreserveAspectCrop
                opacity: 0.22
                asynchronous: true
                smooth: true
                mipmap: true
            }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 12
                height: 1
                color: Qt.alpha("#ffffff", 0.12)
            }

            Canvas {
                id: zenWave
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.round(42 * coverRoot.uiScale)
                property real phase: 0
                property color waveColor: Colors.cfg.primary

                readonly property real dayFraction: {
                    var d = coverRoot.currentTime;
                    return (d.getHours() * 3600 + d.getMinutes() * 60 + d.getSeconds()) / 86400;
                }
                readonly property bool isDayTime: {
                    var h = coverRoot.currentTime.getHours();
                    return h >= 6 && h < 19;
                }

                onPhaseChanged: requestPaint()
                onWaveColorChanged: requestPaint()
                onWidthChanged: requestPaint()

                onPaint: {
                    var ctx = getContext("2d");
                    var w = width;
                    var h = height;
                    if (w <= 0 || h <= 0)
                        return;
                    ctx.clearRect(0, 0, w, h);

                    var base = h * 0.72;
                    var amp = 5.0;
                    var steps = 48;

                    function ridge(x) {
                        var t = x / w;
                        return base + amp * Math.sin(t * Math.PI * 3 + zenWave.phase)
                            + amp * 0.35 * Math.sin(t * Math.PI * 6 - zenWave.phase * 0.7);
                    }

                    var nodeX = Math.max(12, Math.min(w - 12, w * zenWave.dayFraction));
                    var r = Math.round(waveColor.r * 255);
                    var g = Math.round(waveColor.g * 255);
                    var b = Math.round(waveColor.b * 255);

                    ctx.beginPath();
                    ctx.moveTo(0, h);
                    for (var i = 0; i <= steps; i++) {
                        var x = (nodeX * i) / steps;
                        ctx.lineTo(x, ridge(x));
                    }
                    ctx.lineTo(nodeX, h);
                    ctx.closePath();

                    var gA = ctx.createLinearGradient(0, base - amp * 2, 0, h);
                    gA.addColorStop(0, "rgba(" + r + "," + g + "," + b + ",0.0)");
                    gA.addColorStop(0.5, "rgba(" + r + "," + g + "," + b + ",0.18)");
                    gA.addColorStop(1, "rgba(" + r + "," + g + "," + b + ",0.38)");
                    ctx.fillStyle = gA;
                    ctx.fill();

                    ctx.beginPath();
                    for (var k = 0; k <= steps; k++) {
                        var sx = (nodeX * k) / steps;
                        var sy = ridge(sx);
                        if (k === 0) ctx.moveTo(sx, sy);
                        else ctx.lineTo(sx, sy);
                    }
                    ctx.lineWidth = 2;
                    ctx.strokeStyle = "rgba(" + r + "," + g + "," + b + ",0.85)";
                    ctx.stroke();

                    ctx.beginPath();
                    for (var m = 0; m <= steps; m++) {
                        var ex = nodeX + ((w - nodeX) * m) / steps;
                        var ey = ridge(ex);
                        if (m === 0) ctx.moveTo(ex, ey);
                        else ctx.lineTo(ex, ey);
                    }
                    ctx.lineWidth = 1.5;
                    ctx.strokeStyle = "rgba(255,255,255,0.22)";
                    ctx.stroke();

                    var ny = ridge(nodeX);
                    var halo = ctx.createRadialGradient(nodeX, ny, 0, nodeX, ny, 14);
                    halo.addColorStop(0, "rgba(" + r + "," + g + "," + b + ",0.45)");
                    halo.addColorStop(1, "rgba(" + r + "," + g + "," + b + ",0.0)");
                    ctx.fillStyle = halo;
                    ctx.beginPath();
                    ctx.arc(nodeX, ny, 14, 0, 2 * Math.PI);
                    ctx.fill();

                    ctx.fillStyle = zenWave.isDayTime
                        ? "rgba(255, 218, 68, 0.95)"
                        : "rgba(" + r + "," + g + "," + b + ", 0.95)";
                    ctx.beginPath();
                    ctx.arc(nodeX, ny, 5.0, 0, 2 * Math.PI);
                    ctx.fill();
                }
            }

            Timer {
                interval: 45
                running: coverRoot.isOpen && coverRoot.visible && !Config.effectiveReduceMotion
                repeat: true
                onTriggered: zenWave.phase += 0.035
            }

            Column {
                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.top: parent.top
                anchors.topMargin: 14
                spacing: 2

                Text {
                    text: {
                        var h = coverRoot.currentTime.getHours();
                        var base = h < 5 ? qsTr("GOOD NIGHT")
                            : (h < 12 ? qsTr("GOOD MORNING")
                                : (h < 18 ? qsTr("GOOD AFTERNOON") : qsTr("GOOD EVENING")));
                        return coverRoot.displayUserName !== ""
                            ? (base + ", " + coverRoot.displayUserName.toUpperCase())
                            : base;
                    }
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    font.letterSpacing: 1.4
                    color: Qt.alpha(Colors.cfg.textSecondary, 0.85)
                }

                Row {
                    spacing: 1

                    Text {
                        text: coverRoot.formattedHours
                        font.family: "Google Sans"
                        font.pixelSize: Math.round(32 * coverRoot.uiScale)
                        font.weight: Font.Medium
                        color: Colors.cfg.text
                    }

                    Text {
                        text: ":"
                        font.family: "Google Sans"
                        font.pixelSize: Math.round(32 * coverRoot.uiScale)
                        font.weight: Font.Medium
                        color: Colors.cfg.primary

                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            running: coverRoot.isOpen && coverRoot.visible
                            NumberAnimation { from: 1.0; to: 0.25; duration: 650; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.25; to: 1.0; duration: 650; easing.type: Easing.InOutSine }
                        }
                    }

                    Text {
                        text: Qt.formatTime(coverRoot.currentTime, "mm")
                        font.family: "Google Sans"
                        font.pixelSize: Math.round(32 * coverRoot.uiScale)
                        font.weight: Font.Medium
                        color: Colors.cfg.text
                    }

                    Text {
                        visible: !coverRoot.clock24h
                        text: " " + coverRoot.amPmText
                        font.family: "Google Sans"
                        font.pixelSize: Math.round(14 * coverRoot.uiScale)
                        font.weight: Font.Bold
                        color: Colors.cfg.primary
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(4 * coverRoot.uiScale)
                    }
                }
            }

            Column {
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.top: parent.top
                anchors.topMargin: 16
                spacing: 5

                Text {
                    anchors.right: parent.right
                    text: Qt.formatDate(coverRoot.currentTime, "ddd, MMM d")
                    font.family: "Google Sans"
                    font.pixelSize: Math.round(13 * coverRoot.uiScale)
                    font.weight: Font.Medium
                    color: Colors.cfg.text
                }
            }
        }

        // Quick action chips row
        RowLayout {
            id: quickChipsRow
            width: parent.width
            spacing: 8

            Repeater {
                model: [
                    { "id": "settings",  "icon": "settings",  "label": qsTr("Settings") },
                    { "id": "wallpaper", "icon": "wallpaper", "label": qsTr("Wallpaper") },
                    { "id": "theme",     "icon": (Config.cfg && Config.cfg.isDarkMode) ? "light_mode" : "dark_mode", "label": (Config.cfg && Config.cfg.isDarkMode) ? qsTr("Light") : qsTr("Dark") },
                    { "id": "all_apps",  "icon": "apps",      "label": qsTr("All Apps") }
                ]

                delegate: Rectangle {
                    id: chipRect
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(32 * coverRoot.uiScale)
                    radius: Config.m3PillRadius(height)
                    color: chipMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                    Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: chipRect.modelData.icon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: chipMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: chipRect.modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: chipMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: chipMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var cid = chipRect.modelData.id;
                            if (cid === "settings") {
                                if (coverRoot.launcher)
                                    coverRoot.launcher.hideLauncher();
                                MenuService.closeAll();
                                MenuService.openSettingsTab("");
                            } else if (cid === "wallpaper" && coverRoot.launcher) {
                                coverRoot.launcher.requestWallpaper();
                            } else if (cid === "theme") {
                                if (Config.cfg) {
                                    Config.cfg.isDarkMode = !Config.cfg.isDarkMode;
                                    Config.save();
                                }
                            } else if (cid === "all_apps" && coverRoot.launcher) {
                                coverRoot.launcher.toggleGridMode();
                            }
                        }
                    }
                }
            }
        }

        // Recent apps strip (visible when user has launch history)
        Column {
            id: recentsContainer
            width: parent.width
            spacing: 6
            visible: coverRoot.recentApps.length > 0

            Text {
                text: qsTr("RECENT")
                font.family: "Google Sans"
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 1.2
                color: Qt.alpha(Colors.cfg.textSecondary, 0.72)
                leftPadding: 4
            }

            RowLayout {
                width: parent.width
                spacing: 6

                Repeater {
                    model: coverRoot.recentApps

                    delegate: Rectangle {
                        id: recTile
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(62 * coverRoot.uiScale)
                        radius: Config.m3ItemRadius
                        color: recMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainer

                        Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 8
                            spacing: 4

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.round(28 * coverRoot.uiScale)
                                height: Math.round(28 * coverRoot.uiScale)

                                Image {
                                    id: recAppIcon
                                    anchors.fill: parent
                                    source: (recTile.modelData.icon && recTile.modelData.icon !== "")
                                        ? IconService.resolveLauncherIcon(recTile.modelData.icon)
                                        : ""
                                    smooth: true
                                    mipmap: true
                                    visible: status === Image.Ready
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: recAppIcon.status !== Image.Ready
                                    text: (recTile.modelData.name && recTile.modelData.name.length > 0)
                                        ? recTile.modelData.name.charAt(0).toUpperCase()
                                        : "?"
                                    font.family: "Google Sans"
                                    font.pixelSize: Math.round(14 * coverRoot.uiScale)
                                    font.weight: Font.Bold
                                    color: recMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                                }
                            }

                            Text {
                                width: parent.width
                                text: recTile.modelData.name || ""
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: recMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.text
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: recMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (coverRoot.launcher)
                                    coverRoot.launcher.launchEntry(recTile.modelData);
                            }
                        }
                    }
                }
            }
        }
    }
}
