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

    readonly property var filteredIconThemes: {
        var list = GtkThemeService.availableIconThemes || [];
        var q = searchQuery.trim().toLowerCase();
        if (!q)
            return list;
        return list.filter(function(item) {
            return (item.name || "").toLowerCase().indexOf(q) !== -1
                || (item.displayName || "").toLowerCase().indexOf(q) !== -1;
        });
    }

    readonly property var activeIconPack: {
        var list = GtkThemeService.availableIconThemes || [];
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === GtkThemeService.iconTheme)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property var activePreviews: (activeIconPack && activeIconPack.previews) ? activeIconPack.previews : []
    readonly property real cardSurfaceOpacity: Math.min(1.0, Math.max(0.92, Config.effectiveGeneralOpacity + 0.08))

    function iconPackMeta(item) {
        if (!item)
            return "";
        var p = String(item.path || "");
        var origin = (p.indexOf("/home/") === 0 || p.indexOf("~") === 0) ? qsTr("User") : qsTr("System");
        var low = String(item.name || "").toLowerCase();
        var variant = low.indexOf("dark") !== -1
            ? qsTr("Dark")
            : (low.indexOf("light") !== -1 ? qsTr("Light") : qsTr("Adaptive"));
        return origin + " • " + variant;
    }

    Layout.fillWidth: true
    spacing: 0

    Component.onCompleted: {
        GtkThemeService.refresh();
        GtkThemeService.loadCatalog(false);
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.rightMargin: 14
        spacing: 18

    // Rich 12-Icon Showcase Card with 6 full-width columns & clear row spacing
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: previewCardCol.implicitHeight + 32
        radius: Config.m3CardRadius
        color: Qt.alpha(Colors.m3SurfaceContainer, subRoot.cardSurfaceOpacity)

        ColumnLayout {
            id: previewCardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: qsTr("Icon Pack Preview")
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.bold: true
                    color: root.textBright
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitHeight: 24
                    implicitWidth: activeIconBadgeLbl.implicitWidth + 16
                    radius: Config.m3PillRadius(implicitHeight)
                    color: Colors.m3SecondaryContainer

                    Text {
                        id: activeIconBadgeLbl
                        anchors.centerIn: parent
                        text: (subRoot.activeIconPack && subRoot.activeIconPack.displayName) || GtkThemeService.iconTheme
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
                columnSpacing: 12
                rowSpacing: 14

                Repeater {
                    model: subRoot.activePreviews

                    delegate: Rectangle {
                        required property var modelData
                        readonly property string iconPath: (typeof modelData === "string") ? modelData : (modelData.path || "")
                        readonly property string iconLabel: (typeof modelData === "string") ? "" : (modelData.label || "")

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 82
                        implicitHeight: 82
                        radius: Config.m3ItemRadius
                        color: Qt.alpha(Colors.m3SurfaceContainerHigh, subRoot.cardSurfaceOpacity)

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            spacing: 7

                            Image {
                                Layout.alignment: Qt.AlignHCenter
                                source: parent.parent.iconPath ? ("file://" + parent.parent.iconPath) : ""
                                sourceSize.width: 64
                                sourceSize.height: 64
                                width: 32
                                height: 32
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: parent.parent.iconLabel
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: Qt.alpha(root.textBright, 0.86)
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }

    // Search + Refresh (right edge strictly aligned with preview card & pack grid)
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: Config.m3PillRadius(implicitHeight)
            color: Qt.alpha(Colors.m3SurfaceContainerHigh, subRoot.cardSurfaceOpacity)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: "search"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    color: iconSearchInput.activeFocus ? root.color1 : Qt.alpha(root.textBright, 0.72)
                }

                TextInput {
                    id: iconSearchInput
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
                        text: qsTr("Filter icon themes...")
                        color: Qt.alpha(root.textBright, 0.56)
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
                    color: clearIconSearchH.hovered ? Colors.m3SecondaryContainer : "transparent"

                    HoverHandler { id: clearIconSearchH }

                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        color: clearIconSearchH.hovered ? Colors.m3OnSecondaryContainer : root.textMuted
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
            Layout.alignment: Qt.AlignVCenter
            icon: "refresh"
            text: qsTr("Refresh")
            variant: "secondary"
            compact: true
            onClicked: GtkThemeService.loadCatalog(true)
        }
    }

    // Section title + count badge
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            text: qsTr("Installed Icon Packs")
            font.family: "Google Sans"
            font.pixelSize: 13
            font.bold: true
            color: root.textBright
        }

        Rectangle {
            implicitHeight: 20
            implicitWidth: iconPackCountLbl.implicitWidth + 12
            radius: Config.m3PillRadius(implicitHeight)
            color: Qt.alpha(Colors.m3SurfaceContainerHigh, subRoot.cardSurfaceOpacity)

            Text {
                id: iconPackCountLbl
                anchors.centerIn: parent
                text: subRoot.filteredIconThemes.length.toString()
                font.family: "Google Sans"
                font.pixelSize: 10
                font.bold: true
                color: Qt.alpha(root.textBright, 0.78)
            }
        }

        Item { Layout.fillWidth: true }
    }

    // Compact, information-rich Icon Pack cards
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        rowSpacing: 12

        Repeater {
            model: subRoot.filteredIconThemes

            delegate: Rectangle {
                id: iconCard
                required property var modelData
                readonly property bool isActive: GtkThemeService.iconTheme === modelData.name
                readonly property var previewFiles: (modelData.previews || []).slice(0, 6)

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: iconCardCol.implicitHeight + 24
                radius: Config.m3CardRadius
                color: isActive
                    ? Colors.m3SecondaryContainer
                    : Qt.alpha(iconCardH.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer, subRoot.cardSurfaceOpacity)

                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                HoverHandler { id: iconCardH }

                ColumnLayout {
                    id: iconCardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: iconCard.modelData.displayName || iconCard.modelData.name
                                font.family: "Google Sans"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: iconCard.isActive ? Colors.m3OnSecondaryContainer : root.textBright
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: subRoot.iconPackMeta(iconCard.modelData)
                                font.family: "Google Sans"
                                font.pixelSize: 10
                                color: iconCard.isActive
                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78)
                                    : Qt.alpha(root.textBright, 0.62)
                                elide: Text.ElideRight
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 7

                        Repeater {
                            model: iconCard.previewFiles

                            delegate: Rectangle {
                                required property var modelData
                                readonly property string pPath: (typeof modelData === "string") ? modelData : (modelData.path || "")

                                implicitWidth: 34
                                implicitHeight: 34
                                radius: Config.m3ItemRadius
                                color: iconCard.isActive
                                    ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.13)
                                    : Colors.m3SurfaceContainerHigh

                                Image {
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 22
                                    source: parent.pPath ? ("file://" + parent.pPath) : ""
                                    sourceSize.width: 48
                                    sourceSize.height: 48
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
                        GtkThemeService.applySettings({ "iconTheme": iconCard.modelData.name }, false);
                        root.showToast(qsTr("Icon theme set to %1").arg(iconCard.modelData.displayName || iconCard.modelData.name), "apps");
                    }
                }
            }
        }
    }
    }
}
