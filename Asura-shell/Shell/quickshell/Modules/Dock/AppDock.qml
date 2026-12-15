import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Asura
import qs.Services

PanelWindow {
    id: dockWin

    readonly property string screenName: screen ? screen.name : ""
    readonly property string dockPosition: Config.dockPosition
    readonly property bool isVertical: Config.isDockVertical
    readonly property string visibilityMode: Config.dockVisibilityMode
    readonly property bool showLauncher: Boolean(Config.cfg && Config.cfg.dockShowLauncher === true)
    readonly property string launcherPosition: (Config.cfg && Config.cfg.dockLauncherPosition) ? Config.cfg.dockLauncherPosition : "start"
    readonly property int iconSize: (Config.cfg && Config.cfg.dockIconSize) ? Config.cfg.dockIconSize : 44
    readonly property int iconSpacing: (Config.cfg && Config.cfg.dockSpacing !== undefined) ? Config.cfg.dockSpacing : 8
    readonly property int edgeMargin: (Config.cfg && Config.cfg.dockEdgeMargin !== undefined) ? Config.cfg.dockEdgeMargin : 10
    readonly property int tileSize: iconSize + 12
    readonly property int capsulePad: 8
    readonly property int dockThickness: tileSize + capsulePad * 2
    readonly property int barOffset: (dockPosition === Config.barPosition)
        ? ((Config.cfg && Config.cfg.barThickness ? Config.cfg.barThickness : 36) + 10)
        : 0
    readonly property int tooltipRoom: 62
    readonly property int totalWindowDepth: dockThickness + edgeMargin + barOffset + tooltipRoom

    readonly property int pinnedCount: DockService.pinnedItems.length
    readonly property int runningCount: DockService.runningUnpinnedItems.length
    readonly property bool hasApps: pinnedCount > 0 || runningCount > 0
    readonly property bool hasStartLauncher: showLauncher && launcherPosition === "start"
    readonly property bool hasEndLauncher: showLauncher && launcherPosition === "end"

    readonly property real pinnedStartOffset: {
        if (!hasStartLauncher)
            return 0;
        return tileSize + iconSpacing + (hasApps ? (2 + iconSpacing) : 0);
    }

    readonly property real runningStartOffset: {
        var off = pinnedStartOffset;
        if (pinnedCount > 0) {
            off += pinnedCount * tileSize + (pinnedCount - 1) * iconSpacing;
            if (runningCount > 0)
                off += iconSpacing + 2 + iconSpacing;
        }
        return off;
    }

    readonly property real baseContentSpan: {
        var span = 0;
        var parts = 0;
        function addPart(sz) {
            if (parts > 0) span += iconSpacing;
            span += sz;
            parts++;
        }
        if (hasStartLauncher) {
            addPart(tileSize);
            if (hasApps) addPart(2);
        }
        for (var i = 0; i < pinnedCount; i++)
            addPart(tileSize);
        if (pinnedCount > 0 && runningCount > 0)
            addPart(2);
        for (var j = 0; j < runningCount; j++)
            addPart(tileSize);
        if (hasEndLauncher) {
            if (hasApps) addPart(2);
            addPart(tileSize);
        }
        return Math.max(tileSize, span);
    }

    readonly property int magHeadroom: Config.dockMagnification ? Math.round(tileSize * 1.15) : 0
    readonly property int staticCapsuleSpan: Math.min(maxContentSpan, Math.ceil(baseContentSpan)) + capsulePad * 2 + magHeadroom
    readonly property int magCrossPad: Config.dockMagnification ? Math.round(iconSize * 0.30) : 0

    readonly property bool isDodged: DockService.isDodgedOnMonitor(screenName)
    property bool pointerRevealed: false
    property bool hoveredCapsule: false
    property real pointerRootAxis: -1
    property real magEnvelope: (Config.dockMagnification && hoveredCapsule) ? 1.0 : 0.0
    property var tooltipItem: null
    property var tooltipSource: null
    property string tooltipText: ""

    Behavior on magEnvelope {
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    function magnificationForSlot(isRunningSection, slotIndex) {
        if (!Config.dockMagnification || magEnvelope <= 0.001 || pointerRootAxis < 0)
            return 1.0;
        var rootSpan = isVertical ? rootContainer.height : rootContainer.width;
        var restOrigin = (rootSpan - Math.min(maxContentSpan, baseContentSpan)) * 0.5;
        var sectionStart = isRunningSection ? runningStartOffset : pinnedStartOffset;
        var restCenter = restOrigin + sectionStart + slotIndex * (tileSize + iconSpacing) + tileSize * 0.5;
        var dist = Math.abs(pointerRootAxis - restCenter);
        var radius = tileSize * 1.9;
        if (dist >= radius)
            return 1.0;
        var t = (Math.cos((dist / radius) * Math.PI) + 1.0) * 0.5;
        return 1.0 + (0.26 * t * magEnvelope);
    }

    readonly property bool shouldBeVisible: {
        if (contextMenu.isOpen)
            return true;
        if (visibilityMode === "always")
            return true;
        if (visibilityMode === "autohide")
            return pointerRevealed || hoveredCapsule;
        // "dodge" (Smart Dodge)
        return !isDodged || pointerRevealed || hoveredCapsule;
    }

    readonly property int maxContentSpan: {
        var screenSpan = isVertical
            ? (screen ? screen.height : 1080)
            : (screen ? screen.width : 1920);
        return Math.max(200, Math.round(screenSpan * 0.84) - capsulePad * 2);
    }

    readonly property real slideHiddenOffset: {
        var travel = dockThickness + edgeMargin + barOffset + 12;
        if (dockPosition === "bottom") return travel;
        if (dockPosition === "top") return -travel;
        if (dockPosition === "left") return -travel;
        return travel; // right
    }

    visible: DockService.shouldShowOnScreen(screenName)
    color: "transparent"
    WlrLayershell.namespace: "asura-dock-" + screenName
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    exclusionMode: (visible && visibilityMode === "always") ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: (visible && visibilityMode === "always") ? (dockThickness + edgeMargin) : 0

    anchors {
        bottom: dockPosition === "bottom"
        top: dockPosition === "top"
        left: dockPosition === "left"
        right: dockPosition === "right"
    }

    implicitWidth: isVertical
        ? totalWindowDepth
        : Math.min(screen ? screen.width : 1920, Math.max(360, staticCapsuleSpan + 120))
    implicitHeight: isVertical
        ? Math.min(screen ? screen.height : 1080, Math.max(360, staticCapsuleSpan + 120))
        : totalWindowDepth

    mask: Region {
        item: dockWin.shouldBeVisible ? dockInteractiveRegion : edgeTriggerStrip
    }

    Timer {
        id: hideGraceTimer
        interval: 340
        repeat: false
        onTriggered: {
            if (!windowHover.hovered && !dockWin.hoveredCapsule && !edgeTriggerMa.containsMouse && !contextMenu.isOpen) {
                dockWin.pointerRevealed = false;
                dockWin.tooltipText = "";
                dockWin.tooltipSource = null;
            }
        }
    }

    function _revealNow() {
        hideGraceTimer.stop();
        pointerRevealed = true;
    }

    function _scheduleHide() {
        if (visibilityMode !== "always" && !contextMenu.isOpen) {
            hideGraceTimer.restart();
        }
    }

    function _handleItemHover(item, src, hovered) {
        if (hovered) {
            _revealNow();
            tooltipItem = item;
            tooltipSource = src;
            if (item && item.name) {
                tooltipText = (item.windowCount > 1)
                    ? (item.name + " (" + item.windowCount + ")")
                    : item.name;
            } else {
                tooltipText = "";
            }
        } else if (tooltipSource === src) {
            tooltipText = "";
            tooltipSource = null;
        }
    }

    function _openContextMenuFor(item, src) {
        if (!item || !src)
            return;
        var pt = src.mapToItem(rootContainer, src.width / 2, src.height / 2);
        var winOriginX = 0;
        var winOriginY = 0;
        var sw = screen ? screen.width : 1920;
        var sh = screen ? screen.height : 1080;

        if (!isVertical) {
            winOriginX = Math.round((sw - dockWin.width) / 2);
            winOriginY = (dockPosition === "bottom") ? (sh - dockWin.height) : 0;
        } else {
            winOriginX = (dockPosition === "right") ? (sw - dockWin.width) : 0;
            winOriginY = Math.round((sh - dockWin.height) / 2);
        }

        var sx = winOriginX + pt.x;
        var sy = winOriginY + pt.y;
        if (dockPosition === "bottom")
            sy = winOriginY + dockCapsule.y;
        else if (dockPosition === "top")
            sy = winOriginY + dockCapsule.y + dockCapsule.height;
        else if (dockPosition === "left")
            sx = winOriginX + dockCapsule.x + dockCapsule.width;
        else
            sx = winOriginX + dockCapsule.x;

        tooltipText = "";
        contextMenu.openFor(item, sx, sy, dockPosition);
    }

    Item {
        id: rootContainer
        anchors.fill: parent

        // Ancestor HoverHandler stays hovered=true across ALL child DockItemButton MouseAreas
        // and tracks pointer in static rootContainer coordinates (zero resize/layout feedback loop)
        HoverHandler {
            id: windowHover
            onPointChanged: {
                if (hovered) {
                    dockWin.pointerRootAxis = dockWin.isVertical ? point.position.y : point.position.x;
                }
            }
            onHoveredChanged: {
                dockWin.hoveredCapsule = hovered;
                if (hovered) {
                    dockWin.pointerRootAxis = dockWin.isVertical ? point.position.y : point.position.x;
                    dockWin._revealNow();
                } else {
                    dockWin._scheduleHide();
                }
            }
        }

        // Invisible 6px hot-edge trigger strip (active when hidden in autohide / dodge mode)
        Item {
            id: edgeTriggerStrip
            anchors.bottom: dockWin.dockPosition === "bottom" ? parent.bottom : undefined
            anchors.top: dockWin.dockPosition === "top" ? parent.top : undefined
            anchors.left: dockWin.dockPosition === "left" ? parent.left : undefined
            anchors.right: dockWin.dockPosition === "right" ? parent.right : undefined
            anchors.horizontalCenter: !dockWin.isVertical ? parent.horizontalCenter : undefined
            anchors.verticalCenter: dockWin.isVertical ? parent.verticalCenter : undefined
            width: dockWin.isVertical ? 6 : Math.max(260, dockCapsule.width)
            height: dockWin.isVertical ? Math.max(260, dockCapsule.height) : 6

            MouseArea {
                id: edgeTriggerMa
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                onEntered: dockWin._revealNow()
                onExited: dockWin._scheduleHide()
            }
        }

        // Static interactive input region covering the capsule + magnification lift + edge gap
        Item {
            id: dockInteractiveRegion
            readonly property int crossDepth: dockWin.dockThickness + dockWin.edgeMargin + dockWin.barOffset + dockWin.magCrossPad
            x: dockWin.isVertical
                ? (dockWin.dockPosition === "left" ? 0 : (parent.width - crossDepth))
                : Math.max(0, Math.round((parent.width - dockWin.staticCapsuleSpan) / 2) - 4)
            y: dockWin.isVertical
                ? Math.max(0, Math.round((parent.height - dockWin.staticCapsuleSpan) / 2) - 4)
                : (dockWin.dockPosition === "top" ? 0 : (parent.height - crossDepth))
            width: dockWin.isVertical
                ? crossDepth
                : (dockWin.staticCapsuleSpan + 8)
            height: dockWin.isVertical
                ? (dockWin.staticCapsuleSpan + 8)
                : crossDepth
        }

        // Main M3 Floating Dock Capsule
        Rectangle {
            id: dockCapsule

            property real slideOffset: dockWin.shouldBeVisible ? 0 : dockWin.slideHiddenOffset

            Behavior on slideOffset {
                NumberAnimation { duration: 185; easing.type: Easing.OutCubic }
            }

            width: dockWin.isVertical
                ? dockWin.dockThickness
                : (Math.min(dockWin.maxContentSpan, contentLoader.implicitWidth) + dockWin.capsulePad * 2)
            height: dockWin.isVertical
                ? (Math.min(dockWin.maxContentSpan, contentLoader.implicitHeight) + dockWin.capsulePad * 2)
                : dockWin.dockThickness

            x: {
                var baseX = 0;
                if (dockWin.dockPosition === "left")
                    baseX = dockWin.edgeMargin + dockWin.barOffset;
                else if (dockWin.dockPosition === "right")
                    baseX = parent.width - width - dockWin.edgeMargin - dockWin.barOffset;
                else
                    baseX = (parent.width - width) * 0.5;
                return baseX + (dockWin.isVertical ? slideOffset : 0);
            }

            y: {
                var baseY = 0;
                if (dockWin.dockPosition === "bottom")
                    baseY = parent.height - height - dockWin.edgeMargin - dockWin.barOffset;
                else if (dockWin.dockPosition === "top")
                    baseY = dockWin.edgeMargin + dockWin.barOffset;
                else
                    baseY = (parent.height - height) * 0.5;
                return baseY + (dockWin.isVertical ? 0 : slideOffset);
            }

            radius: Math.min(Math.round(Math.min(width, height) / 2), Config.effectiveDockRadius)
            color: Qt.alpha(Colors.m3SurfaceContainerLow, Config.effectiveDockOpacity)
            opacity: dockWin.shouldBeVisible ? 1.0 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Flickable {
                id: dockFlick
                anchors.fill: parent
                anchors.margins: dockWin.capsulePad
                clip: interactive
                contentWidth: contentLoader.implicitWidth
                contentHeight: contentLoader.implicitHeight
                interactive: (!dockWin.isVertical && contentWidth > width) || (dockWin.isVertical && contentHeight > height)
                boundsBehavior: Flickable.StopAtBounds

                Loader {
                    id: contentLoader
                    sourceComponent: dockWin.isVertical ? verticalDockComp : horizontalDockComp
                }
            }
        }

        // M3 Floating Tooltip positioned on the inner side of the dock
        Rectangle {
            id: tooltipPill
            visible: dockWin.shouldBeVisible && dockWin.tooltipText !== "" && dockWin.tooltipSource !== null && !contextMenu.isOpen
            opacity: visible ? 1.0 : 0.0
            implicitWidth: tooltipLbl.implicitWidth + 20
            implicitHeight: 28
            width: implicitWidth
            height: implicitHeight
            radius: Config.m3PillRadius(height)
            color: Qt.alpha(Colors.m3SurfaceContainerHigh, 0.96)
            z: 20

            Behavior on opacity { NumberAnimation { duration: 110 } }

            readonly property point srcCenter: (dockWin.tooltipSource && dockWin.tooltipText !== "")
                ? dockWin.tooltipSource.mapToItem(rootContainer, dockWin.tooltipSource.width / 2, dockWin.tooltipSource.height / 2)
                : Qt.point(0, 0)

            x: {
                var extra = Config.dockMagnification ? Math.round(dockWin.iconSize * 0.20) : 0;
                if (dockWin.dockPosition === "left")
                    return dockCapsule.x + dockCapsule.width + 10 + extra;
                if (dockWin.dockPosition === "right")
                    return dockCapsule.x - width - 10 - extra;
                return Math.round(Math.max(8, Math.min(rootContainer.width - width - 8, srcCenter.x - width / 2)));
            }

            y: {
                var extra = Config.dockMagnification ? Math.round(dockWin.iconSize * 0.20) : 0;
                if (dockWin.dockPosition === "bottom")
                    return dockCapsule.y - height - 10 - extra;
                if (dockWin.dockPosition === "top")
                    return dockCapsule.y + dockCapsule.height + 10 + extra;
                return Math.round(Math.max(8, Math.min(rootContainer.height - height - 8, srcCenter.y - height / 2)));
            }

            Text {
                id: tooltipLbl
                anchors.centerIn: parent
                text: dockWin.tooltipText
                font.family: "Google Sans"
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Colors.cfg.textBright
            }
        }
    }

    // Horizontal dock content (Bottom / Top)
    Component {
        id: horizontalDockComp

        Row {
            spacing: dockWin.iconSpacing

            // Launcher Button (Start)
            Item {
                id: hLauncherStart
                visible: dockWin.showLauncher && dockWin.launcherPosition === "start"
                width: visible ? dockWin.tileSize : 0
                height: dockWin.tileSize

                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(Math.round(dockWin.tileSize / 2), Config.m3ItemRadius)
                    color: hLaunchStartMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                    Behavior on color { ColorAnimation { duration: 130 } }

                    Text {
                        anchors.centerIn: parent
                        text: "apps"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(20, Math.round(dockWin.iconSize * 0.56))
                        color: hLaunchStartMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                    }

                    MouseArea {
                        id: hLaunchStartMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: dockWin._handleItemHover({ "name": qsTr("Applications"), "windowCount": 0 }, hLauncherStart, containsMouse)
                        onClicked: MenuService.toggleLauncherRequested(dockWin.screenName)
                    }
                }
            }

            // Divider after start launcher
            Rectangle {
                visible: dockWin.showLauncher && dockWin.launcherPosition === "start" && (DockService.pinnedItems.length > 0 || DockService.runningUnpinnedItems.length > 0)
                width: 2
                height: Math.round(dockWin.tileSize * 0.52)
                anchors.verticalCenter: parent.verticalCenter
                radius: 1
                color: Qt.alpha(Colors.cfg.textBright, 0.14)
            }

            // Pinned Apps
            Repeater {
                model: DockService.pinnedItems

                delegate: DockItemButton {
                    required property var modelData
                    required property int index
                    itemData: modelData
                    dockPosition: dockWin.dockPosition
                    iconSize: dockWin.iconSize
                    magnificationScale: dockWin.magnificationForSlot(false, index)
                    onHoveredItemChanged: (it, src, hov) => dockWin._handleItemHover(it, src, hov)
                    onContextMenuRequested: (it, src) => dockWin._openContextMenuFor(it, src)
                }
            }

            // Separator between pinned and running-unpinned apps
            Rectangle {
                visible: DockService.pinnedItems.length > 0 && DockService.runningUnpinnedItems.length > 0
                width: 2
                height: Math.round(dockWin.tileSize * 0.52)
                anchors.verticalCenter: parent.verticalCenter
                radius: 1
                color: Qt.alpha(Colors.cfg.textBright, 0.18)
            }

            // Running Unpinned Apps
            Repeater {
                model: DockService.runningUnpinnedItems

                delegate: DockItemButton {
                    required property var modelData
                    required property int index
                    itemData: modelData
                    dockPosition: dockWin.dockPosition
                    iconSize: dockWin.iconSize
                    magnificationScale: dockWin.magnificationForSlot(true, index)
                    onHoveredItemChanged: (it, src, hov) => dockWin._handleItemHover(it, src, hov)
                    onContextMenuRequested: (it, src) => dockWin._openContextMenuFor(it, src)
                }
            }

            // Divider before end launcher
            Rectangle {
                visible: dockWin.showLauncher && dockWin.launcherPosition === "end" && (DockService.pinnedItems.length > 0 || DockService.runningUnpinnedItems.length > 0)
                width: 2
                height: Math.round(dockWin.tileSize * 0.52)
                anchors.verticalCenter: parent.verticalCenter
                radius: 1
                color: Qt.alpha(Colors.cfg.textBright, 0.14)
            }

            // Launcher Button (End)
            Item {
                id: hLauncherEnd
                visible: dockWin.showLauncher && dockWin.launcherPosition === "end"
                width: visible ? dockWin.tileSize : 0
                height: dockWin.tileSize

                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(Math.round(dockWin.tileSize / 2), Config.m3ItemRadius)
                    color: hLaunchEndMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                    Behavior on color { ColorAnimation { duration: 130 } }

                    Text {
                        anchors.centerIn: parent
                        text: "apps"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(20, Math.round(dockWin.iconSize * 0.56))
                        color: hLaunchEndMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                    }

                    MouseArea {
                        id: hLaunchEndMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: dockWin._handleItemHover({ "name": qsTr("Applications"), "windowCount": 0 }, hLauncherEnd, containsMouse)
                        onClicked: MenuService.toggleLauncherRequested(dockWin.screenName)
                    }
                }
            }
        }
    }

    // Vertical dock content (Left / Right)
    Component {
        id: verticalDockComp

        Column {
            spacing: dockWin.iconSpacing

            Item {
                id: vLauncherStart
                visible: dockWin.showLauncher && dockWin.launcherPosition === "start"
                width: dockWin.tileSize
                height: visible ? dockWin.tileSize : 0

                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(Math.round(dockWin.tileSize / 2), Config.m3ItemRadius)
                    color: vLaunchStartMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                    Behavior on color { ColorAnimation { duration: 130 } }

                    Text {
                        anchors.centerIn: parent
                        text: "apps"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(20, Math.round(dockWin.iconSize * 0.56))
                        color: vLaunchStartMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                    }

                    MouseArea {
                        id: vLaunchStartMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: dockWin._handleItemHover({ "name": qsTr("Applications"), "windowCount": 0 }, vLauncherStart, containsMouse)
                        onClicked: MenuService.toggleLauncherRequested(dockWin.screenName)
                    }
                }
            }

            Rectangle {
                visible: dockWin.showLauncher && dockWin.launcherPosition === "start" && (DockService.pinnedItems.length > 0 || DockService.runningUnpinnedItems.length > 0)
                width: Math.round(dockWin.tileSize * 0.52)
                height: 2
                anchors.horizontalCenter: parent.horizontalCenter
                radius: 1
                color: Qt.alpha(Colors.cfg.textBright, 0.14)
            }

            Repeater {
                model: DockService.pinnedItems

                delegate: DockItemButton {
                    required property var modelData
                    required property int index
                    itemData: modelData
                    dockPosition: dockWin.dockPosition
                    iconSize: dockWin.iconSize
                    magnificationScale: dockWin.magnificationForSlot(false, index)
                    onHoveredItemChanged: (it, src, hov) => dockWin._handleItemHover(it, src, hov)
                    onContextMenuRequested: (it, src) => dockWin._openContextMenuFor(it, src)
                }
            }

            Rectangle {
                visible: DockService.pinnedItems.length > 0 && DockService.runningUnpinnedItems.length > 0
                width: Math.round(dockWin.tileSize * 0.52)
                height: 2
                anchors.horizontalCenter: parent.horizontalCenter
                radius: 1
                color: Qt.alpha(Colors.cfg.textBright, 0.18)
            }

            Repeater {
                model: DockService.runningUnpinnedItems

                delegate: DockItemButton {
                    required property var modelData
                    required property int index
                    itemData: modelData
                    dockPosition: dockWin.dockPosition
                    iconSize: dockWin.iconSize
                    magnificationScale: dockWin.magnificationForSlot(true, index)
                    onHoveredItemChanged: (it, src, hov) => dockWin._handleItemHover(it, src, hov)
                    onContextMenuRequested: (it, src) => dockWin._openContextMenuFor(it, src)
                }
            }

            Rectangle {
                visible: dockWin.showLauncher && dockWin.launcherPosition === "end" && (DockService.pinnedItems.length > 0 || DockService.runningUnpinnedItems.length > 0)
                width: Math.round(dockWin.tileSize * 0.52)
                height: 2
                anchors.horizontalCenter: parent.horizontalCenter
                radius: 1
                color: Qt.alpha(Colors.cfg.textBright, 0.14)
            }

            Item {
                id: vLauncherEnd
                visible: dockWin.showLauncher && dockWin.launcherPosition === "end"
                width: dockWin.tileSize
                height: visible ? dockWin.tileSize : 0

                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(Math.round(dockWin.tileSize / 2), Config.m3ItemRadius)
                    color: vLaunchEndMa.containsMouse ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                    Behavior on color { ColorAnimation { duration: 130 } }

                    Text {
                        anchors.centerIn: parent
                        text: "apps"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(20, Math.round(dockWin.iconSize * 0.56))
                        color: vLaunchEndMa.containsMouse ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                    }

                    MouseArea {
                        id: vLaunchEndMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: dockWin._handleItemHover({ "name": qsTr("Applications"), "windowCount": 0 }, vLauncherEnd, containsMouse)
                        onClicked: MenuService.toggleLauncherRequested(dockWin.screenName)
                    }
                }
            }
        }
    }

    DockContextMenu {
        id: contextMenu
        screen: dockWin.screen
        onClosed: dockWin._scheduleHide()
    }
}
