import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Asura
import qs.Modules.DesktopWidgets
import qs.Services
import "../DesktopWidgets/EditModeMath.js" as EditMath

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

    readonly property bool isEditMonitor: (DesktopWidgetService.diyMonitorName === "" && screenName !== "") || (DesktopWidgetService.diyMonitorName === screenName)
    readonly property real editProgress: isEditMonitor ? DesktopWidgetService.editProgress : 0.0
    readonly property bool isEditingHere: isEditMonitor && DesktopWidgetService.diyModeActive
    readonly property bool isDiyCanvas: isEditMonitor && (DesktopWidgetService.diyModeActive || editProgress > 0.001)
    readonly property real monW: screen ? screen.width : 1920
    readonly property real monH: screen ? screen.height : 1080
    readonly property var editViewport: DesktopWidgetService.viewportFor(screenName, monW, monH)
    readonly property var editTransform: EditMath.atProgress(editViewport, editProgress)
    readonly property matrix4x4 editMatrix: Qt.matrix4x4(
        editTransform.scale, 0, 0, editTransform.x,
        0, editTransform.scale, 0, editTransform.y,
        0, 0, 1, 0,
        0, 0, 0, 1
    )
    readonly property var editCardGeom: EditMath.cardRect(editViewport, editProgress, monW, monH)
    readonly property real editUiCompensation: 1.0 / Math.max(0.45, editTransform.scale)

    readonly property var _diyMaskRect: {
        if (dockWin.editProgress <= 0.001)
            return null;
        var tr = EditMath.transformRect(dockWin.editViewport, dockWin.editProgress, {
            "x": dockCapsule.x,
            "y": dockCapsule.y,
            "width": dockCapsule.width,
            "height": dockCapsule.height
        });
        return {
            "x": Math.max(0, tr.x - 6),
            "y": Math.max(0, tr.y - 6),
            "width": tr.width + 12,
            "height": tr.height + 12
        };
    }

    readonly property real diyOpacityFactor: DesktopWidgetService.isManipulatingWidget
        ? 0.35
        : (DesktopWidgetService.edgeDragTarget === "dock"
            ? 0.72
            : ((dockWin.isEditingHere && DesktopWidgetService.diyFocusTarget === "bar") ? 0.45 : 1.0))

    readonly property bool isDodged: DockService.isDodgedOnMonitor(screenName)
    property bool pointerRevealed: false
    property bool hoveredCapsule: false
    property real pointerRootAxis: -1
    property real magEnvelope: (Config.dockMagnification && hoveredCapsule && !DesktopWidgetService.diyModeActive) ? 1.0 : 0.0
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
        if (contextMenu.isOpen || windowPreviewMenu.isOpen || DesktopWidgetService.diyModeActive || editProgress > 0.001)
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

    exclusionMode: (visible && visibilityMode === "always" && !isDiyCanvas) ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: (visible && visibilityMode === "always" && !isDiyCanvas) ? (dockThickness + edgeMargin) : -1

    // Keep layer-shell anchors and geometry fixed across normal <-> DIY Mode so Hyprland
    // never performs an asynchronous surface re-anchor/resize flicker mid-animation.
    anchors {
        bottom: true
        top: true
        left: true
        right: true
    }

    implicitWidth: screen ? screen.width : 1920
    implicitHeight: screen ? screen.height : 1080

    Item {
        id: activeMaskTarget
        enabled: false
        x: dockWin.isDiyCanvas
            ? (dockWin._diyMaskRect ? dockWin._diyMaskRect.x : 0)
            : (dockWin.shouldBeVisible ? dockInteractiveRegion.x : edgeTriggerStrip.x)
        y: dockWin.isDiyCanvas
            ? (dockWin._diyMaskRect ? dockWin._diyMaskRect.y : 0)
            : (dockWin.shouldBeVisible ? dockInteractiveRegion.y : edgeTriggerStrip.y)
        width: dockWin.isDiyCanvas
            ? (dockWin._diyMaskRect ? dockWin._diyMaskRect.width : 0)
            : (dockWin.shouldBeVisible ? dockInteractiveRegion.width : edgeTriggerStrip.width)
        height: dockWin.isDiyCanvas
            ? (dockWin._diyMaskRect ? dockWin._diyMaskRect.height : 0)
            : (dockWin.shouldBeVisible ? dockInteractiveRegion.height : edgeTriggerStrip.height)
    }

    mask: Region {
        item: activeMaskTarget
    }

    Connections {
        target: DesktopWidgetService
        function onDiyModeActiveChanged() {
            if (!DesktopWidgetService.diyModeActive) {
                dockWin.pointerRevealed = false;
                dockWin.hoveredCapsule = false;
                dockWin.tooltipText = "";
                dockWin.tooltipSource = null;
            }
        }
    }

    Timer {
        id: hideGraceTimer
        interval: 340
        repeat: false
        onTriggered: {
            if (!windowHover.hovered && !dockWin.hoveredCapsule && !edgeTriggerMa.containsMouse && !contextMenu.isOpen && !windowPreviewMenu.isOpen) {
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
        if (visibilityMode !== "always" && !contextMenu.isOpen && !windowPreviewMenu.isOpen) {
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

    function _anchorForItem(src) {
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

        return { "x": sx, "y": sy };
    }

    function _openContextMenuFor(item, src) {
        if (!item || !src)
            return;
        windowPreviewMenu.close();
        var anchor = _anchorForItem(src);
        tooltipText = "";
        contextMenu.openFor(item, anchor.x, anchor.y, dockPosition);
    }

    function _openWindowPickerFor(item, src) {
        if (!item || !src)
            return;
        contextMenu.closeMenu();
        var anchor = _anchorForItem(src);
        tooltipText = "";
        windowPreviewMenu.openFor(item, anchor.x, anchor.y, dockPosition);
    }

    Item {
        id: screenSpaceRef
        anchors.fill: parent
        enabled: false
    }

    Item {
        id: dockEditStage
        anchors.fill: parent
        transform: Matrix4x4 { matrix: dockWin.editMatrix }

    Item {
        id: rootContainer
        anchors.fill: parent

        // Ancestor HoverHandler stays hovered=true across ALL child DockItemButton MouseAreas
        // and tracks pointer in static rootContainer coordinates (zero resize/layout feedback loop).
        // Enabled strictly while shouldBeVisible && !diyModeActive (mask: Region restricts input to dockInteractiveRegion).
        HoverHandler {
            id: windowHover
            enabled: dockWin.shouldBeVisible && !DesktopWidgetService.diyModeActive && dockWin.editProgress <= 0.001
            function _insideDockRegion(pt) {
                return pt.x >= dockInteractiveRegion.x
                    && pt.x <= (dockInteractiveRegion.x + dockInteractiveRegion.width)
                    && pt.y >= dockInteractiveRegion.y
                    && pt.y <= (dockInteractiveRegion.y + dockInteractiveRegion.height);
            }
            onPointChanged: {
                if (hovered && _insideDockRegion(point.position)) {
                    dockWin.hoveredCapsule = true;
                    dockWin.pointerRootAxis = dockWin.isVertical ? point.position.y : point.position.x;
                } else if (dockWin.hoveredCapsule) {
                    dockWin.hoveredCapsule = false;
                    dockWin._scheduleHide();
                }
            }
            onHoveredChanged: {
                if (hovered && _insideDockRegion(point.position)) {
                    dockWin.hoveredCapsule = true;
                    dockWin.pointerRootAxis = dockWin.isVertical ? point.position.y : point.position.x;
                    dockWin._revealNow();
                } else {
                    dockWin.hoveredCapsule = false;
                    dockWin._scheduleHide();
                }
            }
        }

        // Invisible 6px hot-edge trigger strip (active when hidden in autohide / dodge mode)
        Item {
            id: edgeTriggerStrip
            readonly property real stripSpan: Math.max(260, dockWin.isVertical ? dockCapsule.height : dockCapsule.width)
            x: dockWin.isVertical
                ? (dockWin.dockPosition === "left" ? 0 : (parent.width - 6))
                : Math.round((parent.width - stripSpan) / 2)
            y: dockWin.isVertical
                ? Math.round((parent.height - stripSpan) / 2)
                : (dockWin.dockPosition === "top" ? 0 : (parent.height - 6))
            width: dockWin.isVertical ? 6 : stripSpan
            height: dockWin.isVertical ? stripSpan : 6

            MouseArea {
                id: edgeTriggerMa
                anchors.fill: parent
                enabled: !dockWin.shouldBeVisible && !DesktopWidgetService.diyModeActive && dockWin.editProgress <= 0.001
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                onEntered: {
                    if (!dockWin.shouldBeVisible && !DesktopWidgetService.diyModeActive && dockWin.editProgress <= 0.001)
                        dockWin._revealNow();
                }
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
            enabled: dockWin.shouldBeVisible && !DesktopWidgetService.diyModeActive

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
            opacity: dockWin.shouldBeVisible ? dockWin.diyOpacityFactor : 0.0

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

        // DIY Mode Interactive Overlay directly over the shrunk real Dock capsule
        DockDiyOverlay {
            x: dockCapsule.x
            y: dockCapsule.y
            width: dockCapsule.width
            height: dockCapsule.height
            isVertical: dockWin.isVertical
            isEditingHere: dockWin.isEditingHere
            dockPosition: dockWin.dockPosition
            capsulePad: dockWin.capsulePad
            tileSize: dockWin.tileSize
            iconSpacing: dockWin.iconSpacing
            pinnedStartOffset: dockWin.pinnedStartOffset
            runningStartOffset: dockWin.runningStartOffset
            flickOffset: dockWin.isVertical ? dockFlick.contentY : dockFlick.contentX
            editCardGeom: dockWin.editCardGeom
            editViewport: dockWin.editViewport
            editProgress: dockWin.editProgress
            uiCompensation: dockWin.editUiCompensation
            screenRef: screenSpaceRef
            trayDropHovered: DesktopWidgetService.hoveredBarZone === "dock"
        }

        // M3 Floating Tooltip positioned on the inner side of the dock
        Rectangle {
            id: tooltipPill
            visible: !DesktopWidgetService.diyModeActive && dockWin.shouldBeVisible && dockWin.tooltipText !== "" && dockWin.tooltipSource !== null && !contextMenu.isOpen && !windowPreviewMenu.isOpen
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
                    onWindowPickerRequested: (it, src) => dockWin._openWindowPickerFor(it, src)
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
                    onWindowPickerRequested: (it, src) => dockWin._openWindowPickerFor(it, src)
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
                    onWindowPickerRequested: (it, src) => dockWin._openWindowPickerFor(it, src)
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
                    onWindowPickerRequested: (it, src) => dockWin._openWindowPickerFor(it, src)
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
        onMenuClosed: dockWin._scheduleHide()
    }

    DockWindowPreviewMenu {
        id: windowPreviewMenu
        screen: dockWin.screen
        onMenuClosed: dockWin._scheduleHide()
    }
}
