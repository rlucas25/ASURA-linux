import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Components
import qs.Services
import "../Components"

ColumnLayout {
    id: keyboardTabCol

    required property var settingsRoot
    readonly property var root: settingsRoot
    Layout.fillWidth: true
    spacing: 18

    property string activeSubSection: "mouse"

    property bool showAddLayoutPopup: false
    property string searchQuery: ""
    property string testInputText: ""

    readonly property var switchShortcuts: [
        { "id": "grp:win_space_toggle", "name": "Super + Space" },
        { "id": "grp:alt_shift_toggle", "name": "Alt + Shift" },
        { "id": "grp:ctrl_shift_toggle", "name": "Ctrl + Shift" },
        { "id": "grp:caps_toggle", "name": "Caps Lock" },
        { "id": "grp:alt_space_toggle", "name": "Alt + Space" },
        { "id": "grp:shift_caps_toggle", "name": "Shift + Caps Lock" }
    ]

    SettingSectionHeader {
        icon: "keyboard"
        title: qsTr("Mouse & Keyboard")
        description: qsTr("Pointer speed, acceleration, touchpad gestures, keyboard layouts & typing behavior")
    }

    // Compact left-aligned M3 Segmented Control (3 focused tabs, no 1px borders)
    Rectangle {
        Layout.alignment: Qt.AlignLeft
        implicitWidth: tabSegmentedRow.implicitWidth + 8
        implicitHeight: 40
        radius: Config.m3PillRadius(implicitHeight)
        color: Colors.m3SurfaceContainer

        RowLayout {
            id: tabSegmentedRow
            anchors.fill: parent
            anchors.margins: 4
            spacing: 4

            Repeater {
                model: [
                    { "id": "mouse", "label": qsTr("Mouse & Pointer"), "icon": "mouse" },
                    { "id": "touchpad", "label": qsTr("Touchpad"), "icon": "touch_app" },
                    { "id": "keyboard", "label": qsTr("Keyboard & Layouts"), "icon": "keyboard" }
                ]

                Rectangle {
                    id: subPillItem
                    required property var modelData
                    readonly property bool isSelected: keyboardTabCol.activeSubSection === modelData.id

                    implicitWidth: subPillRow.implicitWidth + 24
                    Layout.fillHeight: true
                    radius: Config.m3PillRadius(height)
                    color: isSelected
                        ? Colors.m3SecondaryContainer
                        : (subPillH.hovered ? Colors.m3SurfaceContainerHigh : "transparent")

                    Behavior on color {
                        ColorAnimation {
                            duration: 140
                            easing.type: Easing.OutCubic
                        }
                    }

                    RowLayout {
                        id: subPillRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: subPillItem.modelData.icon
                            font.pixelSize: 15
                            font.family: "Material Symbols Rounded"
                            color: subPillItem.isSelected ? Colors.m3OnSecondaryContainer : root.textMuted
                        }

                        Text {
                            text: subPillItem.modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: subPillItem.isSelected ? Font.DemiBold : Font.Medium
                            color: subPillItem.isSelected ? Colors.m3OnSecondaryContainer : root.textColor
                        }
                    }

                    HoverHandler { id: subPillH }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keyboardTabCol.activeSubSection = subPillItem.modelData.id
                    }
                }
            }
        }
    }

    // =========================================================================
    // TAB 1: MOUSE & POINTER
    // =========================================================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 16
        visible: keyboardTabCol.activeSubSection === "mouse"

        // Group 1: Speed & Scroll
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Speed & Scroll")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.textMuted
                Layout.leftMargin: 4
            }

            SettingCard {
                SettingSlider {
                    title: qsTr("Pointer Speed (Sensitivity)")
                    description: qsTr("Controls pointer movement speed across all screens (-1.0 to +1.0, default: 0.0)")
                    from: -1.0
                    to: 1.0
                    stepSize: 0.05
                    value: KeyboardService.mouseSensitivity
                    showReset: true
                    resetValue: 0.0
                    customValueText: (KeyboardService.mouseSensitivity > 0 ? "+" : "") + KeyboardService.mouseSensitivity.toFixed(2)
                    onValueModified: (val) => KeyboardService.setMouseSensitivity(val)
                    onValueCommitted: (val) => KeyboardService.setMouseSensitivity(val)
                }

                SettingDivider {}

                SettingSlider {
                    title: qsTr("Mouse Scroll Multiplier")
                    description: qsTr("Speed multiplier for vertical mouse scroll wheel ticks (recommended: 1.0x)")
                    from: 0.2
                    to: 3.0
                    stepSize: 0.1
                    value: KeyboardService.mouseScrollFactor
                    showReset: true
                    resetValue: 1.0
                    customValueText: KeyboardService.mouseScrollFactor.toFixed(1) + "x"
                    onValueModified: (val) => KeyboardService.setMouseScrollFactor(val)
                    onValueCommitted: (val) => KeyboardService.setMouseScrollFactor(val)
                }
            }
        }

        // Group 2: Behavior (Acceleration Profile & Window Focus)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Behavior")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.textMuted
                Layout.leftMargin: 4
            }

            SettingCard {
                // Acceleration Profile
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: qsTr("Acceleration Profile")
                            font.family: "Google Sans"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: root.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: qsTr("Determines if pointer tracking speed dynamically adapts to physical mouse motion speed")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            color: root.textMuted
                            wrapMode: Text.WordWrap
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: [
                                { "id": "", "title": qsTr("Default"), "desc": qsTr("Standard system curve"), "icon": "tune" },
                                { "id": "flat", "title": qsTr("Flat (Raw 1:1)"), "desc": qsTr("Linear input, gaming precision"), "icon": "straighten" },
                                { "id": "adaptive", "title": qsTr("Adaptive"), "desc": qsTr("Scales up on rapid flicks"), "icon": "speed" }
                            ]

                            Rectangle {
                                id: accelChipItem
                                required property var modelData
                                readonly property bool isSelected: KeyboardService.mouseAccelProfile === modelData.id

                                Layout.fillWidth: true
                                implicitHeight: 56
                                radius: 14
                                color: isSelected
                                    ? Colors.m3SecondaryContainer
                                    : (accelHover.hovered ? Qt.alpha(Colors.m3SecondaryContainer, 0.45) : Colors.m3SurfaceContainerHigh)

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 140
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                HoverHandler { id: accelHover }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Text {
                                        text: accelChipItem.modelData.icon
                                        font.pixelSize: 18
                                        font.family: "Material Symbols Rounded"
                                        color: accelChipItem.isSelected ? Colors.m3OnSecondaryContainer : root.textMuted
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: accelChipItem.modelData.title
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            color: accelChipItem.isSelected ? Colors.m3OnSecondaryContainer : root.textBright
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: accelChipItem.modelData.desc
                                            font.family: "Google Sans"
                                            font.pixelSize: 10
                                            color: accelChipItem.isSelected ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : root.textMuted
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        visible: accelChipItem.isSelected
                                        text: "check"
                                        font.pixelSize: 16
                                        font.family: "Material Symbols Rounded"
                                        color: Colors.m3OnSecondaryContainer
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: KeyboardService.setMouseAccelProfile(accelChipItem.modelData.id)
                                }
                            }
                        }
                    }
                }

                SettingDivider {}

                // Window Focus on Mouse Hover
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: qsTr("Window Focus on Mouse Hover")
                            font.family: "Google Sans"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: root.textBright
                        }

                        Text {
                            Layout.fillWidth: true
                            text: qsTr("Determines if hovering over a window transfers active focus immediately or requires a click")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            color: root.textMuted
                            wrapMode: Text.WordWrap
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: [
                                { "id": 1, "title": qsTr("Follow Cursor"), "desc": qsTr("Focus switches upon hovering"), "icon": "mouse" },
                                { "id": 0, "title": qsTr("Click to Focus"), "desc": qsTr("Requires mouse click to focus"), "icon": "touch_app" },
                                { "id": 2, "title": qsTr("Detached"), "desc": qsTr("Hover focus with floating cursor"), "icon": "pan_tool" }
                            ]

                            Rectangle {
                                id: focusChipItem
                                required property var modelData
                                readonly property bool isSelected: KeyboardService.mouseFollowFocus === modelData.id

                                Layout.fillWidth: true
                                implicitHeight: 56
                                radius: 14
                                color: isSelected
                                    ? Colors.m3SecondaryContainer
                                    : (focusHover.hovered ? Qt.alpha(Colors.m3SecondaryContainer, 0.45) : Colors.m3SurfaceContainerHigh)

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 140
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                HoverHandler { id: focusHover }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Text {
                                        text: focusChipItem.modelData.icon
                                        font.pixelSize: 18
                                        font.family: "Material Symbols Rounded"
                                        color: focusChipItem.isSelected ? Colors.m3OnSecondaryContainer : root.textMuted
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: focusChipItem.modelData.title
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            color: focusChipItem.isSelected ? Colors.m3OnSecondaryContainer : root.textBright
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: focusChipItem.modelData.desc
                                            font.family: "Google Sans"
                                            font.pixelSize: 10
                                            color: focusChipItem.isSelected ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : root.textMuted
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        visible: focusChipItem.isSelected
                                        text: "check"
                                        font.pixelSize: 16
                                        font.family: "Material Symbols Rounded"
                                        color: Colors.m3OnSecondaryContainer
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: KeyboardService.setMouseFollowFocus(focusChipItem.modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Group 3: Options (Stacked 1-per-row toggles, perfectly left-aligned)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Options")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.textMuted
                Layout.leftMargin: 4
            }

            SettingCard {
                SettingToggle {
                    title: qsTr("Natural Scrolling")
                    description: qsTr("Invert mouse scroll wheel direction")
                    checked: KeyboardService.mouseNaturalScroll
                    onToggled: (newState) => KeyboardService.setMouseNaturalScroll(newState)
                }

                SettingDivider {}

                SettingToggle {
                    title: qsTr("Left-Handed Mode")
                    description: qsTr("Swap primary left and right buttons")
                    checked: KeyboardService.mouseLeftHanded
                    onToggled: (newState) => KeyboardService.setMouseLeftHanded(newState)
                }

                SettingDivider {}

                SettingToggle {
                    title: qsTr("Disable Cursor Warping")
                    description: qsTr("Prevents mouse cursor from snapping to newly focused windows on workspace switch")
                    checked: KeyboardService.cursorNoWarps
                    onToggled: (newState) => KeyboardService.setCursorNoWarps(newState)
                }
            }
        }
    }

    // =========================================================================
    // TAB 2: TOUCHPAD
    // =========================================================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 16
        visible: keyboardTabCol.activeSubSection === "touchpad"

        // Group 1: Gestures & Clicks
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Gestures & Clicks")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.textMuted
                Layout.leftMargin: 4
            }

            SettingCard {
                SettingToggle {
                    title: qsTr("Touchpad Natural Scrolling")
                    description: qsTr("Invert two-finger swipe direction to track content motion")
                    checked: KeyboardService.touchpadNaturalScroll
                    onToggled: (newState) => KeyboardService.setTouchpadNaturalScroll(newState)
                }

                SettingDivider {}

                SettingToggle {
                    title: qsTr("Disable While Typing")
                    description: qsTr("Temporarily ignore touchpad movements and taps during active keyboard typing")
                    checked: KeyboardService.touchpadDisableWhileTyping
                    onToggled: (newState) => KeyboardService.setTouchpadDisableWhileTyping(newState)
                }

                SettingDivider {}

                SettingToggle {
                    title: qsTr("Tap to Click")
                    description: qsTr("Tap surface with 1 finger for left click, 2 fingers for right click")
                    checked: KeyboardService.touchpadTapToClick
                    onToggled: (newState) => KeyboardService.setTouchpadTapToClick(newState)
                }
            }
        }

        // Group 2: Scroll Speed
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Scroll Speed")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.textMuted
                Layout.leftMargin: 4
            }

            SettingCard {
                SettingSlider {
                    title: qsTr("Touchpad Scroll Speed")
                    description: qsTr("Velocity multiplier for two-finger gesture scrolling (recommended: 0.5x)")
                    from: 0.1
                    to: 2.0
                    stepSize: 0.1
                    value: KeyboardService.touchpadScrollFactor
                    showReset: true
                    resetValue: 0.5
                    customValueText: KeyboardService.touchpadScrollFactor.toFixed(1) + "x"
                    onValueModified: (val) => KeyboardService.setTouchpadScrollFactor(val)
                    onValueCommitted: (val) => KeyboardService.setTouchpadScrollFactor(val)
                }
            }
        }
    }

    // =========================================================================
    // TAB 3: KEYBOARD & LAYOUTS
    // =========================================================================
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 16
        visible: keyboardTabCol.activeSubSection === "keyboard"

        // Group 1: Active Layouts
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.leftMargin: 4
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: qsTr("Active Layouts")
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: root.textMuted
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: qsTr("Ordered by priority. The first layout (#1) is used as your default.")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: Qt.alpha(root.textMuted, 0.8)
                        elide: Text.ElideRight
                    }
                }

                SettingButton {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    compact: true
                    icon: keyboardTabCol.showAddLayoutPopup ? "close" : "add"
                    text: keyboardTabCol.showAddLayoutPopup ? qsTr("Close") : qsTr("Add Layout")
                    variant: keyboardTabCol.showAddLayoutPopup ? "secondary" : "primary"
                    onClicked: {
                        keyboardTabCol.showAddLayoutPopup = !keyboardTabCol.showAddLayoutPopup;
                        if (keyboardTabCol.showAddLayoutPopup) {
                            keyboardTabCol.searchQuery = "";
                        }
                    }
                }
            }

            // Add Layout Picker Card
            Rectangle {
                id: addLayoutPopupCard
                visible: keyboardTabCol.showAddLayoutPopup
                Layout.fillWidth: true
                radius: Config.m3CardRadius
                color: Colors.m3SurfaceContainer
                implicitHeight: keyboardTabCol.showAddLayoutPopup ? (popupContentCol.implicitHeight + 32) : 0
                opacity: keyboardTabCol.showAddLayoutPopup ? 1.0 : 0.0
                clip: true

                Behavior on implicitHeight {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                ColumnLayout {
                    id: popupContentCol
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 16
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: Config.m3PillRadius(implicitHeight)
                        color: Colors.m3SurfaceContainerHigh

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: "search"
                                font.pixelSize: 16
                                font.family: "Material Symbols Rounded"
                                color: root.textMuted
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                text: keyboardTabCol.searchQuery
                                color: root.textBright
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                selectByMouse: true
                                verticalAlignment: TextInput.AlignVCenter
                                onTextChanged: keyboardTabCol.searchQuery = text

                                Text {
                                    visible: !searchInput.text && !searchInput.activeFocus
                                    text: qsTr("Search layouts by language, code, or country (e.g. Portuguese, br, us, French)...")
                                    color: root.textMuted
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Rectangle {
                                visible: searchInput.text !== ""
                                implicitWidth: 22
                                implicitHeight: 22
                                radius: 11
                                color: Colors.m3SurfaceContainer

                                Text {
                                    anchors.centerIn: parent
                                    text: "close"
                                    font.pixelSize: 12
                                    font.family: "Material Symbols Rounded"
                                    color: root.textMuted
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchInput.text = "";
                                        keyboardTabCol.searchQuery = "";
                                    }
                                }
                            }
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        implicitHeight: Math.min(260, popupListCol.implicitHeight)
                        contentWidth: width
                        contentHeight: popupListCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: popupListCol
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: {
                                    var q = keyboardTabCol.searchQuery.toLowerCase().trim();
                                    var list = KeyboardService.allAvailableLayouts || [];
                                    if (!q) return list;
                                    return list.filter(function(item) {
                                        return (item.name && item.name.toLowerCase().indexOf(q) !== -1) ||
                                               (item.code && item.code.toLowerCase().indexOf(q) !== -1);
                                    });
                                }

                                Rectangle {
                                    id: popupRowDelegate
                                    required property var modelData
                                    required property int index
                                    readonly property bool isAdded: KeyboardService.isLayoutActive(modelData.code)

                                    Layout.fillWidth: true
                                    implicitHeight: 44
                                    radius: 12
                                    color: popupRowH.hovered
                                        ? (isAdded ? Colors.m3SurfaceContainerHigh : Colors.m3SecondaryContainer)
                                        : (isAdded ? "transparent" : Colors.m3SurfaceContainerHigh)

                                    Behavior on color {
                                        ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                                    }

                                    HoverHandler { id: popupRowH }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 10

                                        Text {
                                            text: popupRowDelegate.modelData.flag || "🌐"
                                            font.pixelSize: 16
                                        }

                                        Rectangle {
                                            implicitWidth: 34
                                            implicitHeight: 22
                                            radius: Config.m3PillRadius(implicitHeight)
                                            color: Colors.m3SecondaryContainer

                                            Text {
                                                anchors.centerIn: parent
                                                text: popupRowDelegate.modelData.code.toUpperCase()
                                                font.pixelSize: 10
                                                font.bold: true
                                                font.family: "Google Sans"
                                                color: Colors.m3OnSecondaryContainer
                                            }
                                        }

                                        Text {
                                            text: popupRowDelegate.modelData.name || popupRowDelegate.modelData.code
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            color: popupRowDelegate.isAdded ? root.textMuted : root.textBright
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            implicitWidth: 76
                                            implicitHeight: 26
                                            radius: Config.m3PillRadius(implicitHeight)
                                            color: popupRowDelegate.isAdded
                                                ? "transparent"
                                                : (addBtnH.hovered ? root.color1 : Colors.m3SecondaryContainer)

                                            HoverHandler { id: addBtnH }

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: 4

                                                Text {
                                                    text: popupRowDelegate.isAdded ? "check" : "add"
                                                    font.pixelSize: 12
                                                    font.family: "Material Symbols Rounded"
                                                    color: popupRowDelegate.isAdded
                                                        ? root.textMuted
                                                        : (addBtnH.hovered ? root.foreground : Colors.m3OnSecondaryContainer)
                                                }

                                                Text {
                                                    text: popupRowDelegate.isAdded ? qsTr("Added") : qsTr("Add")
                                                    font.family: "Google Sans"
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                    color: popupRowDelegate.isAdded
                                                        ? root.textMuted
                                                        : (addBtnH.hovered ? root.foreground : Colors.m3OnSecondaryContainer)
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: popupRowDelegate.isAdded ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                enabled: !popupRowDelegate.isAdded
                                                onClicked: KeyboardService.addLayout(popupRowDelegate.modelData.code)
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        z: -1
                                        cursorShape: popupRowDelegate.isAdded ? Qt.ArrowCursor : Qt.PointingHandCursor
                                        enabled: !popupRowDelegate.isAdded
                                        onClicked: KeyboardService.addLayout(popupRowDelegate.modelData.code)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Active Layouts List inside unified SettingCard (exact same width & right margin as cards below)
            SettingCard {
                spacing: 8

                Repeater {
                    model: KeyboardService.activeLayouts

                    Rectangle {
                        id: layoutCard
                        required property var modelData
                        required property int index
                        readonly property bool isPrimary: index === 0
                        readonly property int totalCount: KeyboardService.activeLayouts.length
                        readonly property string layoutName: KeyboardService.getLayoutName(modelData)
                        readonly property string layoutFlag: KeyboardService.getLayoutFlag(modelData)

                        Layout.fillWidth: true
                        implicitHeight: 58
                        radius: 14
                        color: isPrimary ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                        RowLayout {
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.right: actionBtnsRow.left
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Rectangle {
                                implicitWidth: 28
                                implicitHeight: 28
                                radius: 14
                                color: layoutCard.isPrimary
                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16)
                                    : Colors.m3SurfaceContainer

                                Text {
                                    anchors.centerIn: parent
                                    text: "#" + (layoutCard.index + 1)
                                    font.family: "Google Sans"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: layoutCard.isPrimary ? Colors.m3OnSecondaryContainer : root.textMuted
                                }
                            }

                            Text {
                                text: layoutCard.layoutFlag
                                font.pixelSize: 18
                            }

                            Rectangle {
                                implicitWidth: 38
                                implicitHeight: 22
                                radius: Config.m3PillRadius(implicitHeight)
                                color: layoutCard.isPrimary
                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.14)
                                    : Colors.m3SurfaceContainerHigh

                                Text {
                                    anchors.centerIn: parent
                                    text: layoutCard.modelData.toUpperCase()
                                    font.pixelSize: 10
                                    font.bold: true
                                    font.family: "Google Sans"
                                    color: layoutCard.isPrimary ? Colors.m3OnSecondaryContainer : root.textColor
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: layoutCard.layoutName
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: layoutCard.isPrimary ? Colors.m3OnSecondaryContainer : root.textBright
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: layoutCard.isPrimary
                                        ? qsTr("Primary default layout")
                                        : qsTr("Alternative layout — switchable with shortcut")
                                    font.family: "Google Sans"
                                    font.pixelSize: 10
                                    color: layoutCard.isPrimary ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : root.textMuted
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        RowLayout {
                            id: actionBtnsRow
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                id: moveUpBtn
                                readonly property bool canMoveUp: layoutCard.index > 0
                                implicitWidth: 28
                                implicitHeight: 28
                                radius: 14
                                opacity: canMoveUp ? 1.0 : 0.25
                                color: (canMoveUp && moveUpH.hovered)
                                    ? Colors.m3SurfaceContainerHigh
                                    : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.5)

                                HoverHandler {
                                    id: moveUpH
                                    enabled: moveUpBtn.canMoveUp
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "arrow_upward"
                                    font.pixelSize: 14
                                    font.family: "Material Symbols Rounded"
                                    color: layoutCard.isPrimary ? Colors.m3OnSecondaryContainer : root.textColor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: moveUpBtn.canMoveUp
                                    cursorShape: moveUpBtn.canMoveUp ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: KeyboardService.moveUp(layoutCard.index)
                                }
                            }

                            Rectangle {
                                id: moveDownBtn
                                readonly property bool canMoveDown: layoutCard.index < layoutCard.totalCount - 1
                                implicitWidth: 28
                                implicitHeight: 28
                                radius: 14
                                opacity: canMoveDown ? 1.0 : 0.25
                                color: (canMoveDown && moveDownH.hovered)
                                    ? Colors.m3SurfaceContainerHigh
                                    : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.5)

                                HoverHandler {
                                    id: moveDownH
                                    enabled: moveDownBtn.canMoveDown
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "arrow_downward"
                                    font.pixelSize: 14
                                    font.family: "Material Symbols Rounded"
                                    color: layoutCard.isPrimary ? Colors.m3OnSecondaryContainer : root.textColor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: moveDownBtn.canMoveDown
                                    cursorShape: moveDownBtn.canMoveDown ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: KeyboardService.moveDown(layoutCard.index)
                                }
                            }

                            Rectangle {
                                id: removeBtn
                                readonly property bool canRemove: layoutCard.totalCount > 1
                                implicitWidth: 28
                                implicitHeight: 28
                                radius: 14
                                opacity: canRemove ? 1.0 : 0.25
                                color: (canRemove && removeH.hovered)
                                    ? Qt.alpha(Colors.cfg.error || "#ff5555", 0.2)
                                    : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.5)

                                HoverHandler {
                                    id: removeH
                                    enabled: removeBtn.canRemove
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "delete"
                                    font.pixelSize: 14
                                    font.family: "Material Symbols Rounded"
                                    color: (removeBtn.canRemove && removeH.hovered)
                                        ? (Colors.cfg.error || "#ff5555")
                                        : (layoutCard.isPrimary ? Colors.m3OnSecondaryContainer : root.textMuted)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: removeBtn.canRemove
                                    cursorShape: removeBtn.canRemove ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: KeyboardService.removeLayout(layoutCard.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Group 2: Layout Switching Shortcut
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Layout Switching Shortcut")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.textMuted
                Layout.leftMargin: 4
            }

            SettingCard {
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: keyboardTabCol.switchShortcuts

                        Rectangle {
                            id: shortcutCard
                            required property var modelData
                            readonly property bool isSelected: KeyboardService.kbOptions === modelData.id

                            Layout.fillWidth: true
                            implicitHeight: 44
                            radius: 14
                            color: isSelected
                                ? Colors.m3SecondaryContainer
                                : (shortcutH.hovered ? Qt.alpha(Colors.m3SecondaryContainer, 0.45) : Colors.m3SurfaceContainerHigh)

                            Behavior on color {
                                ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
                            }

                            HoverHandler { id: shortcutH }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                Text {
                                    Layout.fillWidth: true
                                    text: shortcutCard.modelData.name
                                    font.family: "Google Sans"
                                    font.pixelSize: 12
                                    font.weight: shortcutCard.isSelected ? Font.DemiBold : Font.Medium
                                    color: shortcutCard.isSelected ? Colors.m3OnSecondaryContainer : root.textBright
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: shortcutCard.isSelected
                                    text: "check"
                                    font.pixelSize: 16
                                    font.family: "Material Symbols Rounded"
                                    color: Colors.m3OnSecondaryContainer
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: KeyboardService.setKbOption(shortcutCard.modelData.id)
                            }
                        }
                    }
                }
            }
        }

        // Group 3: Typing & Repeat Parameters
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Typing & Repeat")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.textMuted
                Layout.leftMargin: 4
            }

            SettingCard {
                SettingToggle {
                    title: qsTr("NumLock by Default")
                    description: qsTr("Automatically turn on NumLock when you sign in")
                    checked: KeyboardService.numlockByDefault
                    onToggled: (newState) => KeyboardService.setNumlock(newState)
                }

                SettingDivider {}

                SettingSlider {
                    title: qsTr("Key Repeat Delay")
                    description: qsTr("Time before a held key begins repeating (lower is faster, recommended: 250ms)")
                    from: 150
                    to: 600
                    stepSize: 10
                    value: KeyboardService.repeatDelay
                    showReset: true
                    resetValue: 250
                    unit: " ms"
                    onValueModified: (val) => KeyboardService.setRepeat(KeyboardService.repeatRate, Math.round(val))
                    onValueCommitted: (val) => KeyboardService.setRepeat(KeyboardService.repeatRate, Math.round(val))
                }

                SettingDivider {}

                SettingSlider {
                    title: qsTr("Key Repeat Rate")
                    description: qsTr("Speed of repeated key events per second while held down (recommended: 35 Hz)")
                    from: 15
                    to: 60
                    stepSize: 1
                    value: KeyboardService.repeatRate
                    showReset: true
                    resetValue: 35
                    unit: " Hz"
                    onValueModified: (val) => KeyboardService.setRepeat(Math.round(val), KeyboardService.repeatDelay)
                    onValueCommitted: (val) => KeyboardService.setRepeat(Math.round(val), KeyboardService.repeatDelay)
                }
            }
        }

        // Group 4: Live Layout Tester
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Test Area")
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.textMuted
                Layout.leftMargin: 4
            }

            SettingCard {
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        implicitWidth: liveIndicatorRow.implicitWidth + 18
                        implicitHeight: 28
                        radius: Config.m3PillRadius(implicitHeight)
                        color: Colors.m3SecondaryContainer

                        RowLayout {
                            id: liveIndicatorRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: KeyboardLayoutService.shortLayout || "EN"
                                font.pixelSize: 11
                                font.bold: true
                                font.family: "Google Sans"
                                color: Colors.m3OnSecondaryContainer
                            }

                            Text {
                                text: "•"
                                color: Qt.alpha(Colors.m3OnSecondaryContainer, 0.65)
                            }

                            Text {
                                text: KeyboardLayoutService.currentLayout || "Standard"
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                color: Colors.m3OnSecondaryContainer
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: cycleRow.implicitWidth + 20
                        implicitHeight: 28
                        radius: Config.m3PillRadius(implicitHeight)
                        color: switchBtnH.hovered ? root.color1 : Colors.m3SurfaceContainerHigh

                        Behavior on color {
                            ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
                        }

                        HoverHandler { id: switchBtnH }

                        RowLayout {
                            id: cycleRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: "sync"
                                font.pixelSize: 13
                                font.family: "Material Symbols Rounded"
                                color: switchBtnH.hovered ? root.foreground : root.textColor
                            }

                            Text {
                                text: qsTr("Cycle Layout")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: switchBtnH.hovered ? root.foreground : root.textColor
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: KeyboardLayoutService.nextLayout()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 44
                    radius: 14
                    color: Colors.m3SurfaceContainerHigh

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 8

                        TextInput {
                            id: testInput
                            Layout.fillWidth: true
                            color: root.textBright
                            font.pixelSize: 13
                            font.family: "Google Sans"
                            selectByMouse: true
                            verticalAlignment: TextInput.AlignVCenter

                            Text {
                                visible: !testInput.text && !testInput.activeFocus
                                text: qsTr("Click here and type to test layout accents (e.g. ç, ~, á, ñ, @, /)...")
                                color: root.textMuted
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            visible: testInput.text !== ""
                            implicitWidth: 22
                            implicitHeight: 22
                            radius: 11
                            color: clearTestH.hovered ? Qt.alpha(Colors.cfg.error || "#ff5555", 0.2) : Colors.m3SurfaceContainer

                            HoverHandler { id: clearTestH }

                            Text {
                                anchors.centerIn: parent
                                text: "close"
                                font.pixelSize: 12
                                font.family: "Material Symbols Rounded"
                                color: clearTestH.hovered ? (Colors.cfg.error || "#ff5555") : root.textMuted
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: testInput.text = ""
                            }
                        }
                    }
                }
            }
        }
    }
}
