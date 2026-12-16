import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Asura
import qs.Services

PanelWindow {
    id: ctxWin

    readonly property string screenName: screen ? screen.name : ""
    readonly property bool isActiveForScreen: DesktopWidgetService.contextMenuOpen
        && (DesktopWidgetService.contextMenuScreen === "" || DesktopWidgetService.contextMenuScreen === screenName)

    property bool windowMapped: false

    // Keep layer surface mapped with a 0x0 input mask when closed so Hyprland's
    // layersIn/layersOut popin animation NEVER fires from screen center.
    visible: true
    color: "transparent"
    WlrLayershell.namespace: "asura-desktop-menu-" + screenName
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isActiveForScreen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        item: activeInputRegion
    }

    function _playOpen() {
        closeAnim.stop();
        openAnim.stop();
        ctxWin.windowMapped = true;
        menuCard.scale = 0.88;
        menuCard.opacity = 0.0;
        menuColHost.yOffset = menuCard.flipY ? 4 : -4;
        openAnim.start();
    }

    function _playClose() {
        openAnim.stop();
        if (!ctxWin.windowMapped)
            return;
        closeAnim.restart();
    }

    onIsActiveForScreenChanged: {
        if (isActiveForScreen)
            _playOpen();
        else
            _playClose();
    }

    Connections {
        target: DesktopWidgetService
        function onContextMenuRevisionChanged() {
            if (ctxWin.isActiveForScreen)
                ctxWin._playOpen();
        }
    }

    ParallelAnimation {
        id: openAnim

        NumberAnimation {
            target: menuCard
            property: "scale"
            from: 0.88
            to: 1.0
            duration: 160
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: menuCard
            property: "opacity"
            from: 0.0
            to: 1.0
            duration: 160
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: menuColHost
            property: "yOffset"
            from: menuCard.flipY ? 4 : -4
            to: 0
            duration: 160
            easing.type: Easing.OutQuint
        }
    }

    ParallelAnimation {
        id: closeAnim

        NumberAnimation {
            target: menuCard
            property: "opacity"
            to: 0.0
            duration: 110
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: menuCard
            property: "scale"
            to: 0.94
            duration: 110
            easing.type: Easing.InCubic
        }
        onFinished: {
            if (!ctxWin.isActiveForScreen)
                ctxWin.windowMapped = false;
        }
    }

    Item {
        id: activeInputRegion
        x: 0
        y: 0
        width: ctxWin.windowMapped ? parent.width : 0
        height: ctxWin.windowMapped ? parent.height : 0
        visible: ctxWin.windowMapped
        focus: ctxWin.isActiveForScreen
        Keys.onEscapePressed: DesktopWidgetService.closeContextMenu()

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    // Immediately re-anchor and replay open animation at the new cursor position
                    DesktopWidgetService.openContextMenu(ctxWin.screenName, mouse.x, mouse.y);
                } else {
                    DesktopWidgetService.closeContextMenu();
                }
            }
        }

        Rectangle {
            id: menuCard

            readonly property int cardW: 256
            readonly property int cardH: menuCol.implicitHeight + 16
            readonly property int pad: 12
            readonly property real vw: ctxWin.width > 0 ? ctxWin.width : (ctxWin.screen ? ctxWin.screen.width : 1920)
            readonly property real vh: ctxWin.height > 0 ? ctxWin.height : (ctxWin.screen ? ctxWin.screen.height : 1080)
            readonly property bool flipX: (DesktopWidgetService.contextMenuX + 2 + cardW + pad) > vw
            readonly property bool flipY: (DesktopWidgetService.contextMenuY + 2 + cardH + pad) > vh

            width: cardW
            height: cardH
            radius: Config.m3ClampedCardRadius(Math.min(cardW, cardH))
            color: Qt.alpha(Colors.m3SurfaceContainerHigh, Math.max(0.96, Config.effectiveGeneralOpacity))

            // Instant cursor-anchored positioning (NO Behavior on x / y)
            x: {
                var tx = flipX
                    ? (DesktopWidgetService.contextMenuX - cardW - 2)
                    : (DesktopWidgetService.contextMenuX + 2);
                return Math.round(Math.max(pad, Math.min(vw - cardW - pad, tx)));
            }
            y: {
                var ty = flipY
                    ? (DesktopWidgetService.contextMenuY - cardH - 2)
                    : (DesktopWidgetService.contextMenuY + 2);
                return Math.round(Math.max(pad, Math.min(vh - cardH - pad, ty)));
            }

            // Dynamic corner origin anchored right at the mouse pointer tip
            transformOrigin: flipY
                ? (flipX ? Item.BottomRight : Item.BottomLeft)
                : (flipX ? Item.TopRight : Item.TopLeft)

            opacity: 0.0
            scale: 0.88

            // Subtle M3 elevation shadow
            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                anchors.topMargin: -1
                anchors.bottomMargin: -6
                radius: parent.radius + 3
                color: Qt.rgba(0, 0, 0, 0.30)
                z: -1
            }

            // Absorb clicks inside the menu surface
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }

            Item {
                id: menuColHost
                property real yOffset: 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                anchors.topMargin: 8 + yOffset
                height: menuCol.implicitHeight

                ColumnLayout {
                    id: menuCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 3

                    // 1. Edit Widgets (DIY Mode) — primary highlight action
                    DesktopMenuAction {
                        icon: "dashboard_customize"
                        label: qsTr("Edit Widgets (DIY Mode)")
                        accent: true
                        onTriggered: {
                            DesktopWidgetService.enterDiyMode(ctxWin.screenName);
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                        Layout.rightMargin: 8
                        Layout.topMargin: 2
                        Layout.bottomMargin: 2
                        height: 1
                        color: Qt.alpha(Colors.cfg.textBright, 0.08)
                    }

                    // 2. Change Wallpaper
                    DesktopMenuAction {
                        icon: "wallpaper"
                        label: qsTr("Change Wallpaper")
                        onTriggered: {
                            DesktopWidgetService.closeContextMenu();
                            MenuService.toggleWallpaperRequested(ctxWin.screenName);
                        }
                    }

                    // 3. Appearance Settings
                    DesktopMenuAction {
                        icon: "palette"
                        label: qsTr("Appearance Settings")
                        onTriggered: {
                            DesktopWidgetService.closeContextMenu();
                            SettingsService.open("appearance");
                        }
                    }

                    // 4. Open Terminal
                    DesktopMenuAction {
                        icon: "terminal"
                        label: qsTr("Open Terminal")
                        onTriggered: {
                            DesktopWidgetService.closeContextMenu();
                            DesktopWidgetService.openDefaultTerminal();
                        }
                    }
                }
            }
        }
    }

    component DesktopMenuAction: Rectangle {
        id: actBtn

        property string icon: ""
        property string label: ""
        property bool accent: false

        signal triggered()

        Layout.fillWidth: true
        implicitHeight: 38
        radius: Math.min(Math.round(implicitHeight / 2), Config.m3ItemRadius)
        color: actMa.containsMouse
            ? (accent ? Colors.m3SecondaryContainer : Qt.alpha(Colors.cfg.textBright, 0.08))
            : (accent ? Qt.alpha(Colors.m3SecondaryContainer, 0.45) : "transparent")

        Behavior on color { ColorAnimation { duration: 110 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 12
            spacing: 10

            Rectangle {
                width: 26
                height: 26
                radius: 13
                color: actBtn.accent
                    ? Colors.m3SecondaryContainer
                    : Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: actBtn.icon
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: actBtn.accent ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                }
            }

            Text {
                Layout.fillWidth: true
                text: actBtn.label
                font.family: "Google Sans"
                font.pixelSize: 13
                font.weight: actBtn.accent ? Font.DemiBold : Font.Medium
                color: (actBtn.accent && actMa.containsMouse) ? Colors.m3OnSecondaryContainer : Colors.cfg.textBright
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: actMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: actBtn.triggered()
        }
    }
}
