import "../Components"
import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Components
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property string searchQuery: ""

    readonly property var filteredThemes: {
        var list = GtkThemeService.availableGtkThemes || [];
        var q = searchQuery.trim().toLowerCase();
        if (!q)
            return list;
        return list.filter(function(item) {
            return (item.name || "").toLowerCase().indexOf(q) !== -1;
        });
    }

    readonly property var activeThemeObj: {
        var list = GtkThemeService.availableGtkThemes || [];
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === GtkThemeService.gtkTheme)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property var pal: (activeThemeObj && activeThemeObj.palette) ? activeThemeObj.palette : ({
        "bg": "#1e2028",
        "surface": "#282b36",
        "headerBg": "#16181f",
        "fg": "#e4e6f0",
        "accent": "#89b4fa",
        "accentFg": "#111318",
        "border": "#3a3e4d"
    })

    readonly property int tbIconPx: GtkThemeService.toolbarIconSize === "small" ? 14 : 18

    Layout.fillWidth: true
    Layout.rightMargin: 12
    spacing: 20

    Component.onCompleted: {
        GtkThemeService.refresh();
        GtkThemeService.loadCatalog(false);
    }

    // Live GTK Widget & Toolbar Preview Card
    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: qsTr("Live Style Preview")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.bold: true
                color: root.textBright
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                implicitHeight: 22
                implicitWidth: activeThemeBadgeLbl.implicitWidth + 14
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SecondaryContainer

                Text {
                    id: activeThemeBadgeLbl
                    anchors.centerIn: parent
                    text: GtkThemeService.gtkTheme
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    font.bold: true
                    color: Colors.m3OnSecondaryContainer
                }
            }
        }

        // Miniature Mock GTK Window
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: mockWinCol.implicitHeight
            radius: Config.m3ItemRadius
            color: subRoot.pal.bg
            clip: true

            ColumnLayout {
                id: mockWinCol
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 0

                // Headerbar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    color: subRoot.pal.headerBg

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            text: qsTr("Sample Application")
                            font.family: GtkThemeService.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: subRoot.pal.fg
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            implicitWidth: 20
                            implicitHeight: 20
                            radius: 10
                            color: Qt.alpha(subRoot.pal.fg, 0.12)

                            Text {
                                anchors.centerIn: parent
                                text: "remove"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 12
                                color: subRoot.pal.fg
                            }
                        }

                        Rectangle {
                            implicitWidth: 20
                            implicitHeight: 20
                            radius: 10
                            color: Qt.alpha(subRoot.pal.fg, 0.12)

                            Text {
                                anchors.centerIn: parent
                                text: "close"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 12
                                color: subRoot.pal.fg
                            }
                        }
                    }
                }

                // Classic Toolbar reflecting Toolbar Style + Toolbar Icon Size
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: mockToolbarRow.implicitHeight + 12
                    color: Qt.alpha(subRoot.pal.surface, 0.72)

                    RowLayout {
                        id: mockToolbarRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Repeater {
                            model: [
                                { "icon": "folder_open", "label": qsTr("Open") },
                                { "icon": "save", "label": qsTr("Save") },
                                { "icon": "content_copy", "label": qsTr("Copy") },
                                { "icon": "settings", "label": qsTr("Prefs") }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool showIcon: GtkThemeService.toolbarStyle !== "text"
                                readonly property bool showText: GtkThemeService.toolbarStyle !== "icons"
                                readonly property bool isStacked: GtkThemeService.toolbarStyle === "both"

                                implicitWidth: (isStacked ? tbStackCol.implicitWidth : tbInlineRow.implicitWidth) + 14
                                implicitHeight: (isStacked ? tbStackCol.implicitHeight : tbInlineRow.implicitHeight) + 8
                                radius: 6
                                color: Qt.alpha(subRoot.pal.fg, 0.08)

                                RowLayout {
                                    id: tbInlineRow
                                    visible: !parent.isStacked
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        visible: parent.parent.showIcon
                                        text: modelData.icon
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: subRoot.tbIconPx
                                        color: subRoot.pal.fg
                                    }

                                    Text {
                                        visible: parent.parent.showText
                                        text: modelData.label
                                        font.family: GtkThemeService.fontFamily
                                        font.pixelSize: 11
                                        color: subRoot.pal.fg
                                    }
                                }

                                ColumnLayout {
                                    id: tbStackCol
                                    visible: parent.isStacked
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData.icon
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: subRoot.tbIconPx
                                        color: subRoot.pal.fg
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData.label
                                        font.family: GtkThemeService.fontFamily
                                        font.pixelSize: 10
                                        color: subRoot.pal.fg
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }
                }

                // Window Body: Widgets + Buttons + Mini Context Menu
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 14
                    spacing: 14

                    // Left: Entry, Checkbox, Radio, Switch, Progress, Buttons
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        // Mock Text Entry
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 30
                            radius: 6
                            color: subRoot.pal.surface
                            border.width: 1
                            border.color: Qt.alpha(subRoot.pal.fg, 0.16)

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                text: qsTr("Text input field...")
                                font.family: GtkThemeService.fontFamily
                                font.pixelSize: 11
                                color: Qt.alpha(subRoot.pal.fg, 0.55)
                            }
                        }

                        // Checkbox + Radio + Switch
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            RowLayout {
                                spacing: 6

                                Rectangle {
                                    implicitWidth: 16
                                    implicitHeight: 16
                                    radius: 4
                                    color: subRoot.pal.accent

                                    Text {
                                        anchors.centerIn: parent
                                        text: "check"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 12
                                        color: subRoot.pal.accentFg
                                    }
                                }

                                Text {
                                    text: qsTr("Enabled")
                                    font.family: GtkThemeService.fontFamily
                                    font.pixelSize: 11
                                    color: subRoot.pal.fg
                                }
                            }

                            RowLayout {
                                spacing: 6

                                Rectangle {
                                    implicitWidth: 16
                                    implicitHeight: 16
                                    radius: 8
                                    color: subRoot.pal.accent

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 6
                                        height: 6
                                        radius: 3
                                        color: subRoot.pal.accentFg
                                    }
                                }

                                Text {
                                    text: qsTr("Selected")
                                    font.family: GtkThemeService.fontFamily
                                    font.pixelSize: 11
                                    color: subRoot.pal.fg
                                }
                            }

                            Rectangle {
                                implicitWidth: 34
                                implicitHeight: 18
                                radius: 9
                                color: subRoot.pal.accent

                                Rectangle {
                                    width: 14
                                    height: 14
                                    radius: 7
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.right: parent.right
                                    anchors.rightMargin: 2
                                    color: subRoot.pal.accentFg
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        // Buttons (react to buttonImages toggle!)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                implicitWidth: priBtnRow.implicitWidth + 20
                                implicitHeight: 30
                                radius: 7
                                color: subRoot.pal.accent

                                RowLayout {
                                    id: priBtnRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        visible: GtkThemeService.buttonImages
                                        text: "check"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 14
                                        color: subRoot.pal.accentFg
                                    }

                                    Text {
                                        text: qsTr("Apply")
                                        font.family: GtkThemeService.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: subRoot.pal.accentFg
                                    }
                                }
                            }

                            Rectangle {
                                implicitWidth: secBtnRow.implicitWidth + 20
                                implicitHeight: 30
                                radius: 7
                                color: Qt.alpha(subRoot.pal.fg, 0.10)

                                RowLayout {
                                    id: secBtnRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        visible: GtkThemeService.buttonImages
                                        text: "close"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 14
                                        color: subRoot.pal.fg
                                    }

                                    Text {
                                        text: qsTr("Cancel")
                                        font.family: GtkThemeService.fontFamily
                                        font.pixelSize: 11
                                        color: subRoot.pal.fg
                                    }
                                }
                            }
                        }
                    }

                    // Right: Mini Context Menu (reacts to menuImages toggle!)
                    Rectangle {
                        Layout.preferredWidth: 136
                        implicitHeight: miniMenuCol.implicitHeight + 12
                        radius: 8
                        color: subRoot.pal.surface
                        border.width: 1
                        border.color: Qt.alpha(subRoot.pal.fg, 0.14)

                        ColumnLayout {
                            id: miniMenuCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 6
                            spacing: 2

                            Repeater {
                                model: [
                                    { "icon": "content_cut", "label": qsTr("Cut"), "hl": false },
                                    { "icon": "content_copy", "label": qsTr("Copy"), "hl": true },
                                    { "icon": "content_paste", "label": qsTr("Paste"), "hl": false }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 24
                                    radius: 5
                                    color: modelData.hl ? subRoot.pal.accent : "transparent"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6

                                        Text {
                                            visible: GtkThemeService.menuImages
                                            text: modelData.icon
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 13
                                            color: modelData.hl ? subRoot.pal.accentFg : subRoot.pal.fg
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.label
                                            font.family: GtkThemeService.fontFamily
                                            font.pixelSize: 11
                                            color: modelData.hl ? subRoot.pal.accentFg : subRoot.pal.fg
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

    // Search + Refresh
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: Config.m3PillRadius(implicitHeight)
            color: Colors.m3SurfaceContainerHigh

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: "search"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    color: styleSearchInput.activeFocus ? root.color1 : root.textMuted
                }

                TextInput {
                    id: styleSearchInput
                    Layout.fillWidth: true
                    text: subRoot.searchQuery
                    onTextChanged: subRoot.searchQuery = text
                    color: root.textBright
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter

                    Text {
                        anchors.fill: parent
                        text: qsTr("Filter app styles...")
                        color: root.textMuted
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter
                        visible: !parent.text
                    }
                }

                Rectangle {
                    visible: subRoot.searchQuery !== ""
                    implicitWidth: 22
                    implicitHeight: 22
                    radius: Config.m3PillRadius(width)
                    color: clearStyleSearchH.hovered ? Colors.m3SecondaryContainer : "transparent"

                    HoverHandler { id: clearStyleSearchH }

                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        color: clearStyleSearchH.hovered ? Colors.m3OnSecondaryContainer : root.textMuted
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: subRoot.searchQuery = ""
                    }
                }
            }
        }

        SettingButton {
            icon: "refresh"
            text: qsTr("Refresh")
            variant: "secondary"
            compact: true
            onClicked: GtkThemeService.loadCatalog(true)
        }
    }

    // Application Theme Grid with Real Palette Swatches
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Application Theme")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.bold: true
                color: root.textBright
            }

            Rectangle {
                implicitHeight: 20
                implicitWidth: themeCountLbl.implicitWidth + 12
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SurfaceContainerHigh

                Text {
                    id: themeCountLbl
                    anchors.centerIn: parent
                    text: subRoot.filteredThemes.length.toString()
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    font.bold: true
                    color: root.textMuted
                }
            }

            Item { Layout.fillWidth: true }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: subRoot.filteredThemes

                delegate: Rectangle {
                    id: themeCard
                    required property var modelData
                    readonly property bool isActive: GtkThemeService.gtkTheme === modelData.name
                    readonly property var cardPal: modelData.palette || ({})

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 62
                    radius: Config.m3ItemRadius
                    color: isActive
                        ? Colors.m3SecondaryContainer
                        : (themeCardH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    HoverHandler { id: themeCardH }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        // Miniature theme window swatch
                        Rectangle {
                            implicitWidth: 38
                            implicitHeight: 30
                            radius: 7
                            color: themeCard.cardPal.bg || "#242424"
                            clip: true

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 10
                                color: themeCard.cardPal.headerBg || "#1a1a1a"
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                anchors.margins: 4
                                width: 12
                                height: 8
                                radius: 3
                                color: themeCard.cardPal.accent || "#89b4fa"
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: themeCard.modelData.name
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: themeCard.isActive ? Font.DemiBold : Font.Medium
                                color: themeCard.isActive ? Colors.m3OnSecondaryContainer : root.textBright
                                elide: Text.ElideRight
                            }

                            Text {
                                text: themeCard.modelData.isDark ? qsTr("Dark style") : qsTr("Light / Adaptive style")
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                color: themeCard.isActive
                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78)
                                    : root.textMuted
                            }
                        }

                        Text {
                            visible: themeCard.isActive
                            text: "check_circle"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: Colors.m3OnSecondaryContainer
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            GtkThemeService.applySettings({ "gtkTheme": themeCard.modelData.name }, false);
                            root.showToast(qsTr("App style set to %1").arg(themeCard.modelData.name), "style");
                        }
                    }
                }
            }
        }
    }

    // Toolbar & Controls
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            text: qsTr("Toolbars & Controls")
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: root.textBright
        }

        SettingCard {
            SettingPills {
                icon: "view_agenda"
                title: qsTr("Toolbar Style")
                hint: qsTr("Choose how buttons appear on classic app toolbars")
                currentValue: GtkThemeService.toolbarStyle
                model: [
                    { "label": qsTr("Icons"), "val": "icons" },
                    { "label": qsTr("Text"), "val": "text" },
                    { "label": qsTr("Both"), "val": "both" },
                    { "label": qsTr("Horizontal"), "val": "both-horiz" }
                ]
                onSelected: (val) => GtkThemeService.applySettings({ "toolbarStyle": val }, false)
            }

            SettingDivider {}

            SettingPills {
                icon: "photo_size_select_large"
                title: qsTr("Toolbar Icon Size")
                hint: qsTr("Preferred icon size inside application toolbars")
                currentValue: GtkThemeService.toolbarIconSize
                model: [
                    { "label": qsTr("Small"), "val": "small" },
                    { "label": qsTr("Large"), "val": "large" }
                ]
                onSelected: (val) => GtkThemeService.applySettings({ "toolbarIconSize": val }, false)
            }

            SettingDivider {}

            SettingToggle {
                icon: "smart_button"
                title: qsTr("Icons on Buttons")
                hint: qsTr("Show icons next to labels inside standard dialog buttons")
                checked: GtkThemeService.buttonImages
                onToggled: (val) => GtkThemeService.applySettings({ "buttonImages": val }, false)
            }

            SettingDivider {}

            SettingToggle {
                icon: "menu"
                title: qsTr("Icons in Menus")
                hint: qsTr("Show icons next to items inside application context menus")
                checked: GtkThemeService.menuImages
                onToggled: (val) => GtkThemeService.applySettings({ "menuImages": val }, false)
            }
        }
    }
}
