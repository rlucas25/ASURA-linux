import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Asura
import qs.Components
import qs.Services

PanelWindow {
    id: previewWin

    property bool isOpen: false
    property var targetItem: null
    property var windowEntries: []
    property int toplevelRev: 0
    property real anchorX: 0
    property real anchorY: 0
    property string dockPos: "bottom"

    Timer {
        id: toplevelRefreshTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (previewWin.isOpen) {
                Hyprland.refreshToplevels();
                previewWin.toplevelRev++;
            }
        }
    }

    Connections {
        target: Hyprland.toplevels
        function onValuesChanged() {
            if (previewWin.isOpen)
                previewWin.toplevelRev++;
        }
    }

    signal menuClosed()

    visible: isOpen
    color: "transparent"
    WlrLayershell.namespace: "asura-dock-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: -1

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function openFor(item, sx, sy, position) {
        if (!item || !item.windows || item.windows.length === 0)
            return;
        Hyprland.refreshToplevels();

        var entries = [];
        for (var j = 0; j < item.windows.length; j++) {
            var w = item.windows[j];
            if (!w || !w.address)
                continue;
            var norm = DockService._normAddr(w.address);
            entries.push({
                "address": w.address,
                "cleanAddr": norm,
                "title": w.title || item.name || qsTr("Window"),
                "workspaceId": w.workspaceId || 0,
                "workspaceName": w.workspaceName || "",
                "isSpecial": Boolean(w.isSpecial),
                "focused": Boolean(w.focused),
                "size": w.size || [16, 9]
            });
        }

        targetItem = item;
        windowEntries = entries;
        anchorX = sx;
        anchorY = sy;
        dockPos = position || "bottom";
        isOpen = true;
        toplevelRev++;
        toplevelRefreshTimer.restart();
    }

    function close() {
        if (isOpen) {
            isOpen = false;
            windowEntries = [];
            menuClosed();
        }
    }

    Item {
        anchors.fill: parent
        focus: previewWin.isOpen
        Keys.onEscapePressed: previewWin.close()

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: previewWin.close()
        }

        Rectangle {
            id: pickerCard

            readonly property int cardPad: 12
            readonly property int tileW: 224
            readonly property int tileH: 158
            readonly property int maxVisibleW: Math.max(300, (previewWin.width > 0 ? previewWin.width : 1920) - 48)
            readonly property int contentRowW: Math.max(tileW, previewWin.windowEntries.length * tileW + Math.max(0, previewWin.windowEntries.length - 1) * 10)

            width: Math.min(maxVisibleW, contentRowW + cardPad * 2)
            height: headerRow.implicitHeight + 10 + tileH + cardPad * 2
            radius: Config.m3ClampedCardRadius(Math.min(width, height))
            color: Qt.alpha(Colors.m3SurfaceContainerHigh, Config.effectiveGeneralOpacity)

            x: {
                var sw = previewWin.width > 0 ? previewWin.width : (previewWin.screen ? previewWin.screen.width : 1920);
                var rawX = previewWin.anchorX - width / 2;
                if (previewWin.dockPos === "left")
                    rawX = previewWin.anchorX + 12;
                else if (previewWin.dockPos === "right")
                    rawX = previewWin.anchorX - width - 12;
                return Math.round(Math.max(12, Math.min(sw - width - 12, rawX)));
            }

            y: {
                var sh = previewWin.height > 0 ? previewWin.height : (previewWin.screen ? previewWin.screen.height : 1080);
                var rawY = previewWin.anchorY - height - 12;
                if (previewWin.dockPos === "top")
                    rawY = previewWin.anchorY + 12;
                else if (previewWin.dockPos === "left" || previewWin.dockPos === "right")
                    rawY = previewWin.anchorY - height / 2;
                return Math.round(Math.max(12, Math.min(sh - height - 12, rawY)));
            }

            opacity: previewWin.isOpen ? 1.0 : 0.0
            scale: previewWin.isOpen ? 1.0 : 0.94

            Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                onClicked: (e) => { e.accepted = true; }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: pickerCard.cardPad
                spacing: 10

                // Header
                RowLayout {
                    id: headerRow
                    Layout.fillWidth: true
                    spacing: 8

                    Image {
                        visible: Boolean(previewWin.targetItem && previewWin.targetItem.icon)
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        source: (previewWin.targetItem && previewWin.targetItem.icon)
                            ? IconService.resolveLauncherIcon(previewWin.targetItem.icon)
                            : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }

                    Text {
                        Layout.fillWidth: true
                        text: previewWin.targetItem ? (previewWin.targetItem.name || "") : ""
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.bold: true
                        color: Colors.cfg.textBright
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        implicitWidth: countBadgeLbl.implicitWidth + 14
                        implicitHeight: 20
                        radius: Config.m3PillRadius(height)
                        color: Colors.m3SecondaryContainer

                        Text {
                            id: countBadgeLbl
                            anchors.centerIn: parent
                            text: qsTr("%1 windows").arg(previewWin.windowEntries.length)
                            font.family: "Google Sans"
                            font.pixelSize: 10
                            font.bold: true
                            color: Colors.m3OnSecondaryContainer
                        }
                    }
                }

                // Horizontal scrollable live window previews
                Flickable {
                    id: previewFlick
                    Layout.fillWidth: true
                    Layout.preferredHeight: pickerCard.tileH
                    contentWidth: previewRow.implicitWidth
                    contentHeight: pickerCard.tileH
                    clip: true
                    interactive: contentWidth > width
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: previewRow
                        spacing: 10
                        height: pickerCard.tileH

                        Repeater {
                            model: previewWin.windowEntries

                            delegate: Rectangle {
                                id: winCard
                                required property var modelData
                                readonly property var tlObj: {
                                    var _rev = previewWin.toplevelRev;
                                    return (modelData && modelData.address)
                                        ? DockService.findToplevelByAddress(modelData.address)
                                        : null;
                                }
                                readonly property bool isFocused: Boolean(modelData && modelData.focused)

                                width: pickerCard.tileW
                                height: pickerCard.tileH
                                radius: Config.m3ItemRadius
                                color: (cardHover.hovered || isFocused)
                                    ? Colors.m3SecondaryContainer
                                    : Qt.alpha(Colors.m3SurfaceContainer, Math.max(0.85, Config.effectiveGeneralOpacity))

                                Behavior on color { ColorAnimation { duration: 130 } }

                                HoverHandler { id: cardHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (winCard.modelData && winCard.modelData.address)
                                            DockService.focusWindow(winCard.modelData.address);
                                        previewWin.close();
                                    }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 6

                                    // Live Window Thumbnail Box
                                    Rectangle {
                                        id: thumbBox
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: Math.max(6, Config.m3ItemRadius - 4)
                                        color: Colors.m3SurfaceContainerLow
                                        clip: true

                                        readonly property bool hasLiveCopy: scLoader.item
                                            && scLoader.item.children.length > 0
                                            && scLoader.item.children[0].hasContent

                                        Loader {
                                            id: scLoader
                                            anchors.fill: parent
                                            active: previewWin.isOpen && winCard.tlObj && winCard.tlObj.wayland !== null
                                            sourceComponent: Component {
                                                Item {
                                                    anchors.fill: parent

                                                    ScreencopyView {
                                                        id: scView
                                                        anchors.centerIn: parent
                                                        captureSource: (winCard.tlObj && winCard.tlObj.wayland) ? winCard.tlObj.wayland : null
                                                        live: previewWin.isOpen
                                                        paintCursor: false
                                                        onCaptureSourceChanged: {
                                                            if (captureSource)
                                                                captureFrame();
                                                        }
                                                        Component.onCompleted: {
                                                            if (captureSource)
                                                                captureFrame();
                                                        }

                                                        readonly property real srcW: (scView.sourceSize && scView.sourceSize.width > 0)
                                                            ? scView.sourceSize.width
                                                            : ((winCard.modelData && winCard.modelData.size && winCard.modelData.size[0] > 0) ? winCard.modelData.size[0] : 16)
                                                        readonly property real srcH: (scView.sourceSize && scView.sourceSize.height > 0)
                                                            ? scView.sourceSize.height
                                                            : ((winCard.modelData && winCard.modelData.size && winCard.modelData.size[1] > 0) ? winCard.modelData.size[1] : 9)
                                                        readonly property real coverScale: Math.max(thumbBox.width / Math.max(1, srcW), thumbBox.height / Math.max(1, srcH))

                                                        width: Math.ceil(srcW * coverScale)
                                                        height: Math.ceil(srcH * coverScale)
                                                        visible: hasContent
                                                    }
                                                }
                                            }
                                        }

                                        // Fallback cached preview if live screencopy is unavailable
                                        Image {
                                            id: fallbackThumb
                                            anchors.fill: parent
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            smooth: true
                                            mipmap: true
                                            source: (!thumbBox.hasLiveCopy && winCard.modelData && winCard.modelData.cleanAddr)
                                                ? ("file:///tmp/qs_preview_" + winCard.modelData.cleanAddr + ".png")
                                                : ""
                                            visible: !thumbBox.hasLiveCopy && status === Image.Ready
                                        }

                                        // Fallback App Icon
                                        Image {
                                            anchors.centerIn: parent
                                            width: 40
                                            height: 40
                                            visible: !thumbBox.hasLiveCopy && !fallbackThumb.visible
                                            source: (previewWin.targetItem && previewWin.targetItem.icon)
                                                ? IconService.resolveLauncherIcon(previewWin.targetItem.icon)
                                                : ""
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                        }

                                        // Workspace pill badge (top-left)
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.margins: 6
                                            visible: Boolean(winCard.modelData && (winCard.modelData.isSpecial || winCard.modelData.workspaceId > 0))
                                            implicitWidth: wsBadgeLbl.implicitWidth + 12
                                            implicitHeight: 18
                                            radius: Config.m3PillRadius(height)
                                            color: Qt.alpha("#111318", 0.78)

                                            Text {
                                                id: wsBadgeLbl
                                                anchors.centerIn: parent
                                                text: (winCard.modelData && winCard.modelData.isSpecial)
                                                    ? "S"
                                                    : (winCard.modelData ? ("WS " + winCard.modelData.workspaceId) : "")
                                                font.family: "Google Sans"
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: "#ffffff"
                                            }
                                        }

                                        // Hover close button (top-right)
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 6
                                            width: 22
                                            height: 22
                                            radius: 11
                                            visible: cardHover.hovered || closeWinMa.containsMouse
                                            color: closeWinMa.containsMouse ? Colors.cfg.error : Qt.alpha("#111318", 0.78)

                                            Text {
                                                anchors.centerIn: parent
                                                text: "close"
                                                font.family: "Material Symbols Rounded"
                                                font.pixelSize: 13
                                                color: "#ffffff"
                                            }

                                            MouseArea {
                                                id: closeWinMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: (e) => {
                                                    e.accepted = true;
                                                    if (winCard.modelData && winCard.modelData.address)
                                                        DockService.closeWindow(winCard.modelData.address);
                                                    previewWin.close();
                                                }
                                            }
                                        }
                                    }

                                    // Window Title
                                    Text {
                                        Layout.fillWidth: true
                                        text: (winCard.modelData && winCard.modelData.title) ? winCard.modelData.title : ""
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        font.weight: winCard.isFocused ? Font.DemiBold : Font.Medium
                                        color: (cardHover.hovered || winCard.isFocused)
                                            ? Colors.m3OnSecondaryContainer
                                            : Colors.cfg.textBright
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

