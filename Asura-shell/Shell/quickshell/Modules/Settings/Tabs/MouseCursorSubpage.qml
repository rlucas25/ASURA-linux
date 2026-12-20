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

    readonly property var filteredCursors: {
        var list = GtkThemeService.availableCursorThemes || [];
        var q = searchQuery.trim().toLowerCase();
        if (!q)
            return list;
        return list.filter(function(item) {
            return (item.name || "").toLowerCase().indexOf(q) !== -1;
        });
    }

    readonly property var activeCursorObj: {
        var list = GtkThemeService.availableCursorThemes || [];
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === GtkThemeService.cursorTheme)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property var activePreviews: (activeCursorObj && activeCursorObj.previews) ? activeCursorObj.previews : []

    Layout.fillWidth: true
    Layout.rightMargin: 12
    spacing: 20

    Component.onCompleted: {
        GtkThemeService.refresh();
        GtkThemeService.loadCatalog(false);
    }

    // Live Cursor Preview Showcase (scales dynamically with Cursor Size)
    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: qsTr("Live Cursor Preview")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.bold: true
                color: root.textBright
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                implicitHeight: 22
                implicitWidth: activeCurBadgeLbl.implicitWidth + 14
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SecondaryContainer

                Text {
                    id: activeCurBadgeLbl
                    anchors.centerIn: parent
                    text: GtkThemeService.cursorTheme + " • " + GtkThemeService.cursorSize + " px"
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    font.bold: true
                    color: Colors.m3OnSecondaryContainer
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 6
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: subRoot.activePreviews

                delegate: Rectangle {
                    required property var modelData
                    readonly property int previewPx: Math.max(16, Math.min(48, GtkThemeService.cursorSize))

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 82
                    radius: Config.m3ItemRadius
                    color: Colors.m3SurfaceContainerHigh

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: 48
                            implicitHeight: 48

                            Image {
                                anchors.centerIn: parent
                                width: parent.parent.parent.previewPx
                                height: parent.parent.parent.previewPx
                                source: modelData.path ? ("file://" + modelData.path) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.label || ""
                            font.family: "Google Sans"
                            font.pixelSize: 10
                            color: root.textMuted
                        }
                    }
                }
            }
        }
    }

    // Cursor Size Card
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            text: qsTr("Pointer Size")
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: root.textBright
        }

        SettingCard {
            SettingSlider {
                title: qsTr("Cursor Size")
                from: 16
                to: 48
                stepSize: 2
                unit: "px"
                value: GtkThemeService.cursorSize
                showReset: true
                resetValue: 24
                onValueModified: (val) => {
                    GtkThemeService.applySettings({ "cursorSize": Math.round(val) }, true);
                }
                onValueCommitted: (val) => {
                    GtkThemeService.applySettings({ "cursorSize": Math.round(val) }, false);
                }
            }

            SettingPills {
                currentValue: GtkThemeService.cursorSize
                model: [
                    { "label": "16 px", "val": 16 },
                    { "label": "20 px", "val": 20 },
                    { "label": "24 px", "val": 24 },
                    { "label": "32 px", "val": 32 },
                    { "label": "48 px", "val": 48 }
                ]
                onSelected: (val) => {
                    GtkThemeService.applySettings({ "cursorSize": val }, false);
                }
            }
        }
    }

    // Cursor Themes with Real Decoded XCursor Strips
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12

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
                        color: cursorSearchInput.activeFocus ? root.color1 : root.textMuted
                    }

                    TextInput {
                        id: cursorSearchInput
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
                            text: qsTr("Filter cursor themes...")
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
                        color: clearCursorSearchH.hovered ? Colors.m3SecondaryContainer : "transparent"

                        HoverHandler { id: clearCursorSearchH }

                        Text {
                            anchors.centerIn: parent
                            text: "close"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: clearCursorSearchH.hovered ? Colors.m3OnSecondaryContainer : root.textMuted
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

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: qsTr("Cursor Theme")
                font.family: "Google Sans"
                font.pixelSize: 13
                font.bold: true
                color: root.textBright
            }

            Rectangle {
                implicitHeight: 20
                implicitWidth: cursorCountLbl.implicitWidth + 12
                radius: Config.m3PillRadius(implicitHeight)
                color: Colors.m3SurfaceContainerHigh

                Text {
                    id: cursorCountLbl
                    anchors.centerIn: parent
                    text: subRoot.filteredCursors.length.toString()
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
                model: subRoot.filteredCursors

                delegate: Rectangle {
                    id: cursorCard
                    required property var modelData
                    readonly property bool isActive: GtkThemeService.cursorTheme === modelData.name
                    readonly property var cardPreviews: (modelData.previews || []).slice(0, 5)

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 92
                    radius: Config.m3CardRadius
                    color: isActive
                        ? Colors.m3SecondaryContainer
                        : (cursorCardH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    HoverHandler { id: cursorCardH }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: cursorCard.modelData.name
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: cursorCard.isActive ? Font.DemiBold : Font.Medium
                                color: cursorCard.isActive ? Colors.m3OnSecondaryContainer : root.textBright
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: cursorCard.isActive
                                text: "check_circle"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 18
                                color: Colors.m3OnSecondaryContainer
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: cursorCard.cardPreviews

                                delegate: Rectangle {
                                    required property var modelData

                                    implicitWidth: 32
                                    implicitHeight: 32
                                    radius: Config.m3ItemRadius
                                    color: cursorCard.isActive
                                        ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.14)
                                        : Colors.m3SurfaceContainerHigh

                                    Image {
                                        anchors.centerIn: parent
                                        width: 22
                                        height: 22
                                        source: modelData.path ? ("file://" + modelData.path) : ""
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            GtkThemeService.applySettings({ "cursorTheme": cursorCard.modelData.name }, false);
                            root.showToast(qsTr("Cursor set to %1").arg(cursorCard.modelData.name), "mouse");
                        }
                    }
                }
            }
        }
    }
}
