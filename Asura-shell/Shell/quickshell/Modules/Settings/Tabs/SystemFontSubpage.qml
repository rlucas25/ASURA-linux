import "../Components"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Asura
import qs.Components
import qs.Services

ColumnLayout {
    id: subRoot

    required property var settingsRoot
    readonly property var root: settingsRoot

    property string fontSearchQuery: ""

    readonly property var hintingOptions: [
        { "val": "none", "label": qsTr("None") },
        { "val": "slight", "label": qsTr("Slight") },
        { "val": "medium", "label": qsTr("Medium") },
        { "val": "full", "label": qsTr("Full") }
    ]

    readonly property var antialiasOptions: [
        { "val": "none", "label": qsTr("None") },
        { "val": "grayscale", "label": qsTr("Grayscale") },
        { "val": "rgba", "label": qsTr("Subpixel (RGBA)") }
    ]

    readonly property var rgbaOptions: [
        { "val": "rgb", "label": "RGB" },
        { "val": "bgr", "label": "BGR" },
        { "val": "vrgb", "label": "VRGB" },
        { "val": "vbgr", "label": "VBGR" },
        { "val": "none", "label": qsTr("None") }
    ]

    readonly property var filteredFonts: {
        var list = GtkThemeService.availableFonts || [];
        var q = fontSearchQuery.trim().toLowerCase();
        var res = q ? list.filter(function(fam) {
            return String(fam || "").toLowerCase().indexOf(q) !== -1;
        }) : list;
        return res.slice(0, 80);
    }

    function optionLabel(options, currentVal) {
        for (var i = 0; i < options.length; i++) {
            if (options[i].val === currentVal)
                return options[i].label;
        }
        return String(currentVal || "");
    }

    Layout.fillWidth: true
    Layout.rightMargin: 12
    spacing: 20

    Component.onCompleted: {
        GtkThemeService.refresh();
        GtkThemeService.loadCatalog(false);
    }

    // Live Typography Preview Card
    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                implicitWidth: 36
                implicitHeight: 36
                radius: Config.m3PillRadius(width)
                color: Colors.m3SecondaryContainer

                Text {
                    anchors.centerIn: parent
                    text: "font_download"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 18
                    color: Colors.m3OnSecondaryContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: GtkThemeService.fontFamily
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: root.textBright
                }

                Text {
                    text: qsTr("%1 pt • %2× scale • %3 hinting")
                        .arg(GtkThemeService.fontSize)
                        .arg(GtkThemeService.textScalingFactor.toFixed(2))
                        .arg(subRoot.optionLabel(subRoot.hintingOptions, GtkThemeService.fontHinting))
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: root.textMuted
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: previewTextCol.implicitHeight + 24
            radius: Config.m3ItemRadius
            color: Colors.m3SurfaceContainerHigh

            ColumnLayout {
                id: previewTextCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 14
                spacing: 4

                Text {
                    Layout.fillWidth: true
                    text: qsTr("The quick brown fox jumps over the lazy dog")
                    font.family: GtkThemeService.fontFamily
                    font.pixelSize: Math.max(10, Math.min(28, Math.round(GtkThemeService.fontSize * GtkThemeService.textScalingFactor * 1.25)))
                    color: root.textBright
                    wrapMode: Text.Wrap
                }

                Text {
                    Layout.fillWidth: true
                    text: "Aa Bb Cc 0123456789 — ASURA Desktop Environment"
                    font.family: GtkThemeService.fontFamily
                    font.pixelSize: Math.max(9, Math.min(22, Math.round(GtkThemeService.fontSize * GtkThemeService.textScalingFactor)))
                    color: root.textMuted
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    // Typeface & Size Card (Font Family Dropdown + Size & Scaling Sliders)
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            text: qsTr("Typeface & Size")
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: root.textBright
        }

        SettingCard {
            // Font Family M3 Dropdown Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: qsTr("Default Font")
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: root.textBright
                    }

                    Text {
                        text: qsTr("Primary interface typeface used across applications")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: root.textMuted
                    }
                }

                Rectangle {
                    id: fontFamilyTrigger
                    implicitWidth: Math.max(220, fontTriggerRow.implicitWidth + 28)
                    implicitHeight: 38
                    radius: Config.m3ItemRadius > 0 ? Math.min(12, Config.m3ItemRadius) : 0
                    color: fontFamilyPopup.visible
                        ? Colors.m3SecondaryContainer
                        : (fontTriggerH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.08) : Colors.m3SurfaceContainerHigh)

                    Behavior on color { ColorAnimation { duration: 130 } }
                    HoverHandler { id: fontTriggerH }

                    RowLayout {
                        id: fontTriggerRow
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: GtkThemeService.fontFamily
                            font.family: GtkThemeService.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: fontFamilyPopup.visible ? Colors.m3OnSecondaryContainer : root.textBright
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "expand_more"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: fontFamilyPopup.visible ? Colors.m3OnSecondaryContainer : root.textMuted
                            rotation: fontFamilyPopup.visible ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 150 } }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (fontFamilyPopup.visible) {
                                fontFamilyPopup.close();
                            } else {
                                subRoot.fontSearchQuery = "";
                                fontFamilyPopup.open();
                                fontPopupSearch.forceActiveFocus();
                            }
                        }
                    }

                    Popup {
                        id: fontFamilyPopup
                        y: parent.height + 6
                        x: parent.width - width
                        width: Math.max(parent.width, 300)
                        padding: 8
                        modal: false
                        focus: true
                        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

                        background: Rectangle {
                            radius: Math.max(Config.m3ItemRadius, Config.effectiveGeneralRadius >= 16 ? 16 : Config.m3ItemRadius)
                            color: Colors.m3SurfaceContainerHigh

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -4
                                z: -1
                                radius: parent.radius + 4
                                color: Qt.rgba(0, 0, 0, 0.30)
                            }
                        }

                        contentItem: ColumnLayout {
                            width: fontFamilyPopup.width - 16
                            spacing: 8

                            // Search input inside popup
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 34
                                radius: Config.m3PillRadius(implicitHeight)
                                color: Colors.m3SurfaceContainer

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 6

                                    Text {
                                        text: "search"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 15
                                        color: root.textMuted
                                    }

                                    TextInput {
                                        id: fontPopupSearch
                                        Layout.fillWidth: true
                                        text: subRoot.fontSearchQuery
                                        onTextChanged: subRoot.fontSearchQuery = text
                                        color: root.textBright
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        selectByMouse: true
                                        verticalAlignment: TextInput.AlignVCenter

                                        Text {
                                            anchors.fill: parent
                                            text: qsTr("Search %1 fonts...").arg((GtkThemeService.availableFonts || []).length)
                                            color: root.textMuted
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            verticalAlignment: Text.AlignVCenter
                                            visible: !parent.text
                                        }
                                    }
                                }
                            }

                            Flickable {
                                id: fontListFlick
                                Layout.fillWidth: true
                                implicitHeight: Math.min(fontListCol.implicitHeight, 260)
                                contentWidth: width
                                contentHeight: fontListCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: fontListCol
                                    width: fontListFlick.width
                                    spacing: 3

                                    Repeater {
                                        model: subRoot.filteredFonts

                                        delegate: Rectangle {
                                            id: fontOpt
                                            required property string modelData
                                            readonly property bool isSelected: GtkThemeService.fontFamily === modelData

                                            Layout.fillWidth: true
                                            implicitHeight: 36
                                            radius: Config.m3ItemRadius > 0 ? Math.min(10, Config.m3ItemRadius) : 0
                                            color: isSelected
                                                ? Colors.m3SecondaryContainer
                                                : (fontOptH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.1) : "transparent")

                                            Behavior on color { ColorAnimation { duration: 110 } }
                                            HoverHandler { id: fontOptH }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 10
                                                spacing: 8

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: fontOpt.modelData
                                                    font.family: fontOpt.modelData
                                                    font.pixelSize: 12
                                                    font.weight: fontOpt.isSelected ? Font.DemiBold : Font.Normal
                                                    color: fontOpt.isSelected ? Colors.m3OnSecondaryContainer : root.textBright
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: fontOpt.isSelected
                                                    text: "check"
                                                    font.family: "Material Symbols Rounded"
                                                    font.pixelSize: 16
                                                    color: Colors.m3OnSecondaryContainer
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    GtkThemeService.applySettings({ "fontFamily": fontOpt.modelData }, false);
                                                    root.showToast(qsTr("System font set to %1").arg(fontOpt.modelData), "font_download");
                                                    fontFamilyPopup.close();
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

            SettingDivider {}

            SettingSlider {
                title: qsTr("Font Size")
                from: 8
                to: 20
                stepSize: 1
                unit: "pt"
                value: GtkThemeService.fontSize
                showReset: true
                resetValue: 11
                onValueModified: (val) => GtkThemeService.applySettings({ "fontSize": Math.round(val) }, true)
                onValueCommitted: (val) => GtkThemeService.applySettings({ "fontSize": Math.round(val) }, false)
            }

            SettingDivider {}

            SettingSlider {
                title: qsTr("Text Scaling Factor")
                from: 0.75
                to: 1.50
                stepSize: 0.05
                value: GtkThemeService.textScalingFactor
                customValueText: GtkThemeService.textScalingFactor.toFixed(2) + "×"
                showReset: true
                resetValue: 1.0
                onValueModified: (val) => GtkThemeService.applySettings({ "textScalingFactor": Math.round(val * 100) / 100 }, true)
                onValueCommitted: (val) => GtkThemeService.applySettings({ "textScalingFactor": Math.round(val * 100) / 100 }, false)
            }
        }
    }

    // Font Rendering Card (M3 Dropdown Rows for Hinting, Antialiasing, Subpixel Order)
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            text: qsTr("Font Rendering")
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: root.textBright
        }

        SettingCard {
            // Hinting Dropdown Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: qsTr("Hinting")
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: root.textBright
                    }

                    Text {
                        text: qsTr("Controls how sharply text aligns to screen pixels")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: root.textMuted
                    }
                }

                Rectangle {
                    implicitWidth: 175
                    implicitHeight: 38
                    radius: Config.m3ItemRadius > 0 ? Math.min(12, Config.m3ItemRadius) : 0
                    color: hintingPopup.visible
                        ? Colors.m3SecondaryContainer
                        : (hintingTrigH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.08) : Colors.m3SurfaceContainerHigh)

                    Behavior on color { ColorAnimation { duration: 130 } }
                    HoverHandler { id: hintingTrigH }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 10
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: subRoot.optionLabel(subRoot.hintingOptions, GtkThemeService.fontHinting)
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: hintingPopup.visible ? Colors.m3OnSecondaryContainer : root.textBright
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "expand_more"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: hintingPopup.visible ? Colors.m3OnSecondaryContainer : root.textMuted
                            rotation: hintingPopup.visible ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 150 } }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hintingPopup.visible ? hintingPopup.close() : hintingPopup.open()
                    }

                    Popup {
                        id: hintingPopup
                        y: parent.height + 6
                        x: parent.width - width
                        width: Math.max(parent.width, 190)
                        padding: 6
                        modal: false
                        focus: true
                        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

                        background: Rectangle {
                            radius: Math.max(Config.m3ItemRadius, Config.effectiveGeneralRadius >= 16 ? 16 : Config.m3ItemRadius)
                            color: Colors.m3SurfaceContainerHigh

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -4
                                z: -1
                                radius: parent.radius + 4
                                color: Qt.rgba(0, 0, 0, 0.28)
                            }
                        }

                        contentItem: ColumnLayout {
                            width: hintingPopup.width - 12
                            spacing: 3

                            Repeater {
                                model: subRoot.hintingOptions

                                delegate: Rectangle {
                                    id: hOpt
                                    required property var modelData
                                    readonly property bool isSelected: GtkThemeService.fontHinting === modelData.val

                                    Layout.fillWidth: true
                                    implicitHeight: 36
                                    radius: Config.m3ItemRadius > 0 ? Math.min(10, Config.m3ItemRadius) : 0
                                    color: isSelected
                                        ? Colors.m3SecondaryContainer
                                        : (hOptH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.1) : "transparent")

                                    Behavior on color { ColorAnimation { duration: 110 } }
                                    HoverHandler { id: hOptH }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: hOpt.modelData.label
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: hOpt.isSelected ? Font.DemiBold : Font.Normal
                                            color: hOpt.isSelected ? Colors.m3OnSecondaryContainer : root.textBright
                                        }

                                        Text {
                                            visible: hOpt.isSelected
                                            text: "check"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 16
                                            color: Colors.m3OnSecondaryContainer
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            GtkThemeService.applySettings({ "fontHinting": hOpt.modelData.val }, false);
                                            hintingPopup.close();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            SettingDivider {}

            // Antialiasing Dropdown Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: qsTr("Antialiasing")
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: root.textBright
                    }

                    Text {
                        text: qsTr("Smooths jagged edges on text glyphs")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: root.textMuted
                    }
                }

                Rectangle {
                    implicitWidth: 175
                    implicitHeight: 38
                    radius: Config.m3ItemRadius > 0 ? Math.min(12, Config.m3ItemRadius) : 0
                    color: aaPopup.visible
                        ? Colors.m3SecondaryContainer
                        : (aaTrigH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.08) : Colors.m3SurfaceContainerHigh)

                    Behavior on color { ColorAnimation { duration: 130 } }
                    HoverHandler { id: aaTrigH }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 10
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: subRoot.optionLabel(subRoot.antialiasOptions, GtkThemeService.fontAntialiasing)
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: aaPopup.visible ? Colors.m3OnSecondaryContainer : root.textBright
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "expand_more"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: aaPopup.visible ? Colors.m3OnSecondaryContainer : root.textMuted
                            rotation: aaPopup.visible ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 150 } }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: aaPopup.visible ? aaPopup.close() : aaPopup.open()
                    }

                    Popup {
                        id: aaPopup
                        y: parent.height + 6
                        x: parent.width - width
                        width: Math.max(parent.width, 195)
                        padding: 6
                        modal: false
                        focus: true
                        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

                        background: Rectangle {
                            radius: Math.max(Config.m3ItemRadius, Config.effectiveGeneralRadius >= 16 ? 16 : Config.m3ItemRadius)
                            color: Colors.m3SurfaceContainerHigh

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -4
                                z: -1
                                radius: parent.radius + 4
                                color: Qt.rgba(0, 0, 0, 0.28)
                            }
                        }

                        contentItem: ColumnLayout {
                            width: aaPopup.width - 12
                            spacing: 3

                            Repeater {
                                model: subRoot.antialiasOptions

                                delegate: Rectangle {
                                    id: aaOpt
                                    required property var modelData
                                    readonly property bool isSelected: GtkThemeService.fontAntialiasing === modelData.val

                                    Layout.fillWidth: true
                                    implicitHeight: 36
                                    radius: Config.m3ItemRadius > 0 ? Math.min(10, Config.m3ItemRadius) : 0
                                    color: isSelected
                                        ? Colors.m3SecondaryContainer
                                        : (aaOptH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.1) : "transparent")

                                    Behavior on color { ColorAnimation { duration: 110 } }
                                    HoverHandler { id: aaOptH }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: aaOpt.modelData.label
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: aaOpt.isSelected ? Font.DemiBold : Font.Normal
                                            color: aaOpt.isSelected ? Colors.m3OnSecondaryContainer : root.textBright
                                        }

                                        Text {
                                            visible: aaOpt.isSelected
                                            text: "check"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 16
                                            color: Colors.m3OnSecondaryContainer
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            GtkThemeService.applySettings({ "fontAntialiasing": aaOpt.modelData.val }, false);
                                            aaPopup.close();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            SettingDivider {}

            // Subpixel Order Dropdown Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: qsTr("Subpixel Order")
                        font.family: "Google Sans"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: root.textBright
                    }

                    Text {
                        text: qsTr("Display subpixel layout when subpixel smoothing is active")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: root.textMuted
                    }
                }

                Rectangle {
                    implicitWidth: 175
                    implicitHeight: 38
                    radius: Config.m3ItemRadius > 0 ? Math.min(12, Config.m3ItemRadius) : 0
                    color: rgbaPopup.visible
                        ? Colors.m3SecondaryContainer
                        : (rgbaTrigH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.08) : Colors.m3SurfaceContainerHigh)

                    Behavior on color { ColorAnimation { duration: 130 } }
                    HoverHandler { id: rgbaTrigH }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 10
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: subRoot.optionLabel(subRoot.rgbaOptions, GtkThemeService.fontRgbaOrder)
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: rgbaPopup.visible ? Colors.m3OnSecondaryContainer : root.textBright
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "expand_more"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 18
                            color: rgbaPopup.visible ? Colors.m3OnSecondaryContainer : root.textMuted
                            rotation: rgbaPopup.visible ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 150 } }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rgbaPopup.visible ? rgbaPopup.close() : rgbaPopup.open()
                    }

                    Popup {
                        id: rgbaPopup
                        y: parent.height + 6
                        x: parent.width - width
                        width: Math.max(parent.width, 190)
                        padding: 6
                        modal: false
                        focus: true
                        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

                        background: Rectangle {
                            radius: Math.max(Config.m3ItemRadius, Config.effectiveGeneralRadius >= 16 ? 16 : Config.m3ItemRadius)
                            color: Colors.m3SurfaceContainerHigh

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -4
                                z: -1
                                radius: parent.radius + 4
                                color: Qt.rgba(0, 0, 0, 0.28)
                            }
                        }

                        contentItem: ColumnLayout {
                            width: rgbaPopup.width - 12
                            spacing: 3

                            Repeater {
                                model: subRoot.rgbaOptions

                                delegate: Rectangle {
                                    id: rOpt
                                    required property var modelData
                                    readonly property bool isSelected: GtkThemeService.fontRgbaOrder === modelData.val

                                    Layout.fillWidth: true
                                    implicitHeight: 36
                                    radius: Config.m3ItemRadius > 0 ? Math.min(10, Config.m3ItemRadius) : 0
                                    color: isSelected
                                        ? Colors.m3SecondaryContainer
                                        : (rOptH.hovered ? Qt.lighter(Colors.m3SurfaceContainerHigh, 1.1) : "transparent")

                                    Behavior on color { ColorAnimation { duration: 110 } }
                                    HoverHandler { id: rOptH }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: rOpt.modelData.label
                                            font.family: "Google Sans"
                                            font.pixelSize: 12
                                            font.weight: rOpt.isSelected ? Font.DemiBold : Font.Normal
                                            color: rOpt.isSelected ? Colors.m3OnSecondaryContainer : root.textBright
                                        }

                                        Text {
                                            visible: rOpt.isSelected
                                            text: "check"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 16
                                            color: Colors.m3OnSecondaryContainer
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            GtkThemeService.applySettings({ "fontRgbaOrder": rOpt.modelData.val }, false);
                                            rgbaPopup.close();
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
}
