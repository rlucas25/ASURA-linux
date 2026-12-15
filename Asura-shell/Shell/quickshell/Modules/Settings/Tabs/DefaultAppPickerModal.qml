import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Asura
import qs.Services
import "../Components"

Item {
    id: pickerModalRoot

    required property var settingsRoot
    readonly property var root: settingsRoot
    property var defaultAppsTab: null
    readonly property var activeCat: defaultAppsTab ? defaultAppsTab.activePickerCategory : null

    anchors.fill: parent
    z: 99995
    visible: activeCat !== null
    opacity: visible ? 1 : 0
    focus: visible

    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    Keys.onEscapePressed: (event) => {
        if (defaultAppsTab) {
            defaultAppsTab.closeAppPicker();
        }
        event.accepted = true;
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.65)

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: if (defaultAppsTab) defaultAppsTab.closeAppPicker()
        }
    }

    Rectangle {
        id: pickerModalCard
        anchors.centerIn: parent
        width: Math.min(520, (root ? root.width : 600) - 40)
        height: Math.min((root ? root.height : 700) - 60, pickerModalContentCol.implicitHeight + 44)
        radius: Config.m3ContainerRadius
        color: Colors.m3Surface
        clip: true

        MouseArea {
            anchors.fill: parent
        }

        SettingButton {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 14
            anchors.rightMargin: 14
            z: 20
            icon: "close"
            variant: "ghost"
            compact: true
            onClicked: if (defaultAppsTab) defaultAppsTab.closeAppPicker()
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 18
            contentHeight: pickerModalContentCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: pickerModalContentCol
                width: parent.width
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    Layout.rightMargin: 36 // Reserve space for the pinned corner close button
                    spacing: 12

                    Rectangle {
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: 20
                        color: Colors.m3IconContainer

                        Text {
                            anchors.centerIn: parent
                            text: activeCat ? (activeCat.icon || "apps") : "apps"
                            font.pixelSize: 20
                            font.family: "Material Symbols Rounded"
                            color: root.color1
                        }
                    }

                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true

                        Text {
                            text: activeCat ? qsTr("Choose %1").arg(activeCat.title) : qsTr("Choose Application")
                            font.family: "Google Sans"
                            font.pixelSize: 15
                            font.bold: true
                            color: root.textBright
                        }

                        Text {
                            text: activeCat ? (activeCat.desc || qsTr("Select an installed application or type a custom command")) : ""
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            color: root.textMuted
                        }
                    }
                }

                SettingDivider {
                    Layout.fillWidth: true
                }

                Text {
                    text: qsTr("Available Applications:")
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.bold: true
                    color: root.textColor
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: (activeCat && activeCat.options) ? activeCat.options : []

                        delegate: Rectangle {
                            id: optionItemCard
                            required property var modelData

                            readonly property bool isCurrent: {
                                if (!activeCat) return false;
                                var cur = (DefaultAppsService.currentApps && DefaultAppsService.currentApps[activeCat.key] !== undefined)
                                    ? DefaultAppsService.currentApps[activeCat.key]
                                    : (activeCat.current || "");
                                var curLower = String(cur).trim().toLowerCase();
                                var optCmd = String(modelData.cmd || "").trim().toLowerCase();
                                if (curLower === optCmd) return true;
                                var curBase = curLower.split(" ")[0].split("/").pop();
                                var optBase = optCmd.split(" ")[0].split("/").pop();
                                return curBase === optBase;
                            }

                            Layout.fillWidth: true
                            implicitHeight: 50
                            radius: 14
                            color: isCurrent
                                ? Colors.m3SecondaryContainer
                                : (optHover.hovered ? Colors.m3SurfaceContainerHigh : Colors.m3SurfaceContainer)

                            Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    implicitWidth: 32
                                    implicitHeight: 32
                                    radius: 10
                                    color: optionItemCard.isCurrent
                                        ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.14)
                                        : Colors.m3SurfaceContainerHigh

                                    Image {
                                        id: optIconImg
                                        anchors.centerIn: parent
                                        width: 20
                                        height: 20
                                        visible: modelData.icon && status === Image.Ready
                                        source: modelData.icon ? (modelData.icon.indexOf("/") === 0 ? ("file://" + modelData.icon) : ("image://icon/" + modelData.icon)) : ""
                                        smooth: true
                                        mipmap: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !optIconImg.visible
                                        text: activeCat ? (activeCat.icon || "apps") : "apps"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 16
                                        color: optionItemCard.isCurrent ? Colors.m3OnSecondaryContainer : root.color1
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        text: modelData.name
                                        font.family: "Google Sans"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        color: optionItemCard.isCurrent ? Colors.m3OnSecondaryContainer : root.textBright
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: modelData.cmd
                                        font.family: "Google Sans"
                                        font.pixelSize: 10
                                        color: optionItemCard.isCurrent ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.78) : root.textMuted
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Text {
                                    visible: optionItemCard.isCurrent
                                    text: "check"
                                    font.pixelSize: 16
                                    font.family: "Material Symbols Rounded"
                                    color: Colors.m3OnSecondaryContainer
                                }

                                Text {
                                    visible: !optionItemCard.isCurrent
                                    text: "chevron_right"
                                    font.pixelSize: 16
                                    font.family: "Material Symbols Rounded"
                                    color: optHover.hovered ? root.color1 : root.textMuted
                                }
                            }

                            HoverHandler { id: optHover }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (activeCat && defaultAppsTab) {
                                        DefaultAppsService.setApp(activeCat.key, modelData.cmd);
                                        defaultAppsTab.statusMessage = qsTr("Default %1 set to %2").arg(activeCat.title).arg(modelData.name);
                                        defaultAppsTab.statusClearTimer.restart();
                                        defaultAppsTab.closeAppPicker();
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        visible: (!activeCat || !activeCat.options || activeCat.options.length === 0)

                        Text {
                            text: qsTr("No detected preset applications for this category.")
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            color: root.textMuted
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Qt.alpha(root.borderCol, 0.35)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: qsTr("Custom Command or Executable:")
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        font.bold: true
                        color: root.textColor
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: Config.m3PillRadius(implicitHeight)
                            color: Colors.m3SurfaceContainerHigh

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    text: "terminal"
                                    font.pixelSize: 16
                                    font.family: "Material Symbols Rounded"
                                    color: customInput.activeFocus ? root.color1 : root.textMuted
                                }

                                TextInput {
                                    id: customInput
                                    Layout.fillWidth: true
                                    text: {
                                        if (!activeCat) return "";
                                        if (DefaultAppsService.currentApps && DefaultAppsService.currentApps[activeCat.key] !== undefined) {
                                            return DefaultAppsService.currentApps[activeCat.key];
                                        }
                                        return activeCat.current || "";
                                    }
                                    color: root.textBright
                                    font.family: "Google Sans"
                                    font.pixelSize: 11
                                    selectByMouse: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    onAccepted: applyCustomBtnArea.clicked(null)

                                    Text {
                                        anchors.fill: parent
                                        text: qsTr("Type custom command (e.g. kitty -e yazi)...")
                                        color: root.textMuted
                                        font.family: "Google Sans"
                                        font.pixelSize: 11
                                        verticalAlignment: Text.AlignVCenter
                                        visible: !parent.text && !parent.activeFocus
                                    }
                                }
                            }
                        }

                        SettingButton {
                            text: qsTr("Apply")
                            variant: "primary"
                            compact: true
                            onClicked: {
                                var val = customInput.text.trim();
                                if (val && activeCat && defaultAppsTab) {
                                    DefaultAppsService.setApp(activeCat.key, val);
                                    defaultAppsTab.statusMessage = qsTr("Updated %1 to '%2'").arg(activeCat.title).arg(val);
                                    defaultAppsTab.statusClearTimer.restart();
                                    defaultAppsTab.closeAppPicker();
                                }
                            }
                        }

                        SettingButton {
                            icon: "play_arrow"
                            variant: "secondary"
                            compact: true
                            onClicked: {
                                var val = customInput.text.trim();
                                if (val && defaultAppsTab) {
                                    DefaultAppsService.testLaunch(val);
                                    defaultAppsTab.statusMessage = qsTr("Launched '%1'").arg(val);
                                    defaultAppsTab.statusClearTimer.restart();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
