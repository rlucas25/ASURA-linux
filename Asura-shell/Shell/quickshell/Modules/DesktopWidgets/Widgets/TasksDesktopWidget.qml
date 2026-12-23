import QtQuick
import QtQuick.Layouts
import qs.Asura
import qs.Services
import "TasksWidgetConfig.js" as TasksConfig

Item {
    id: tasksRoot

    property string widgetMode: "default"
    property var widgetOptions: ({})
    property real widgetScale: 1.0
    property bool previewMode: false

    readonly property var resolvedConfig: TasksConfig.normalizeTasksOptions(widgetOptions)
    readonly property string tasksStyle: resolvedConfig.style
    readonly property int maxItems: resolvedConfig.maxItems
    readonly property bool showCompleted: resolvedConfig.showCompleted
    readonly property bool showHeader: resolvedConfig.showHeader
    readonly property real s: isNaN(widgetScale) ? 1.0 : Math.max(0.15, widgetScale)
    readonly property bool interactive: !previewMode && !DesktopWidgetService.diyModeActive

    // Universal 3-tone mini-palette
    readonly property string colorTone: (widgetOptions && widgetOptions.colorTone) ? String(widgetOptions.colorTone) : "primary"
    readonly property var widgetPal: DesktopWidgetService.resolveWidgetPalette(colorTone)
    readonly property color inkPrimary: widgetPal.inkPrimary
    readonly property color inkSecondary: widgetPal.inkSecondary
    readonly property color inkAccent: widgetPal.inkAccent
    readonly property color accent2: widgetPal.accent2
    readonly property color accent3: widgetPal.accent3
    readonly property color accentSuccess: widgetPal.accentSuccess
    readonly property color accentWarm: widgetPal.accentWarm

    readonly property var sourceTasks: {
        if (previewMode) {
            return [
                { "id": "p1", "text": "Review widget scaling", "done": false, "priority": "high", "startTime": "15:30" },
                { "id": "p2", "text": "Polish Battery widget", "done": false, "priority": "medium", "startTime": "17:00" },
                { "id": "p3", "text": "Push v1.2.0 to dev", "done": false, "priority": "low", "startTime": "" },
                { "id": "p4", "text": "Fix Bluetooth battery %", "done": true, "priority": "none", "startTime": "" }
            ];
        }
        return TaskService.allTasks || [];
    }

    function _taskLabel(t) {
        if (!t) return "";
        return String(t.text !== undefined ? t.text : (t.title || ""));
    }

    readonly property int pendingCount: {
        var c = 0;
        for (var i = 0; i < sourceTasks.length; i++) {
            if (sourceTasks[i] && !sourceTasks[i].done) c++;
        }
        return c;
    }

    readonly property var visibleTasks: {
        var filtered = [];
        for (var i = 0; i < sourceTasks.length; i++) {
            var t = sourceTasks[i];
            if (!t) continue;
            if (!showCompleted && t.done) continue;
            filtered.push(t);
        }
        filtered.sort(function(a, b) {
            if (Boolean(a.done) !== Boolean(b.done)) return a.done ? 1 : -1;
            var pwA = TaskService.getPriorityWeight(a.priority);
            var pwB = TaskService.getPriorityWeight(b.priority);
            if (pwA !== pwB) return pwB - pwA;
            return String(a.startTime || "99:99").localeCompare(String(b.startTime || "99:99"));
        });
        return filtered.slice(0, maxItems);
    }

    readonly property var nextPendingTask: {
        for (var i = 0; i < visibleTasks.length; i++) {
            if (visibleTasks[i] && !visibleTasks[i].done) return visibleTasks[i];
        }
        return visibleTasks.length > 0 ? visibleTasks[0] : null;
    }

    function _toggle(taskId) {
        if (interactive && taskId)
            TaskService.toggleTask(taskId);
    }

    // =========================================================================
    // STYLE 1: CHECKLIST — Clean floating M3 interactive checklist
    // =========================================================================
    Item {
        visible: tasksRoot.tasksStyle === "checklist"
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.max(4, Math.round(6 * tasksRoot.s))
            spacing: Math.max(4, Math.round(6 * tasksRoot.s))

            RowLayout {
                visible: tasksRoot.showHeader
                Layout.fillWidth: true
                spacing: Math.max(4, Math.round(6 * tasksRoot.s))

                Text {
                    text: "checklist"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: Math.max(11, Math.round(16 * tasksRoot.s))
                    color: tasksRoot.inkAccent
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Tasks")
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(9, Math.round(13 * tasksRoot.s))
                    font.weight: Font.Bold
                    color: tasksRoot.inkPrimary
                }
                Rectangle {
                    implicitWidth: cntLbl.implicitWidth + Math.max(8, Math.round(12 * tasksRoot.s))
                    implicitHeight: Math.max(14, Math.round(20 * tasksRoot.s))
                    width: implicitWidth
                    height: implicitHeight
                    radius: height * 0.5
                    color: tasksRoot.widgetPal.surfaceContainer
                    Text {
                        id: cntLbl
                        anchors.centerIn: parent
                        text: qsTr("%1 left").arg(tasksRoot.pendingCount)
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(7, Math.round(10 * tasksRoot.s))
                        font.weight: Font.DemiBold
                        color: tasksRoot.widgetPal.onSurfaceContainer
                    }
                }
            }

            Repeater {
                model: tasksRoot.visibleTasks
                delegate: Rectangle {
                    id: chkRow
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(20, Math.round(28 * tasksRoot.s))
                    radius: Math.max(6, Math.round(10 * tasksRoot.s))
                    color: chkMa.containsMouse ? Qt.alpha(tasksRoot.inkPrimary, 0.10) : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(4 * tasksRoot.s)
                        anchors.rightMargin: Math.round(4 * tasksRoot.s)
                        spacing: Math.max(6, Math.round(8 * tasksRoot.s))

                        // M3 rounded checkbox
                        Rectangle {
                            Layout.preferredWidth: Math.max(12, Math.round(18 * tasksRoot.s))
                            Layout.preferredHeight: Layout.preferredWidth
                            radius: Math.max(3, Math.round(5 * tasksRoot.s))
                            color: chkRow.modelData.done ? tasksRoot.accentSuccess : "transparent"
                            border.width: Math.max(1.5, Math.round(1.8 * tasksRoot.s))
                            border.color: chkRow.modelData.done ? tasksRoot.accentSuccess : Qt.alpha(tasksRoot.accent2, 0.72)

                            Text {
                                visible: Boolean(chkRow.modelData.done)
                                anchors.centerIn: parent
                                text: "check"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: Math.max(8, Math.round(13 * tasksRoot.s))
                                color: tasksRoot.widgetPal.onAccent
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: tasksRoot._taskLabel(chkRow.modelData)
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(8, Math.round(12.5 * tasksRoot.s))
                            font.weight: chkRow.modelData.done ? Font.Normal : Font.Medium
                            font.strikeout: Boolean(chkRow.modelData.done)
                            color: chkRow.modelData.done ? tasksRoot.inkSecondary : tasksRoot.inkPrimary
                            elide: Text.ElideRight
                        }

                        // Priority indicator dot
                        Rectangle {
                            visible: !chkRow.modelData.done && chkRow.modelData.priority && chkRow.modelData.priority !== "none"
                            Layout.preferredWidth: Math.max(4, Math.round(7 * tasksRoot.s))
                            Layout.preferredHeight: Layout.preferredWidth
                            radius: Layout.preferredWidth * 0.5
                            color: TaskService.getPriorityColor(chkRow.modelData.priority)
                        }
                    }

                    MouseArea {
                        id: chkMa
                        anchors.fill: parent
                        hoverEnabled: tasksRoot.interactive
                        enabled: tasksRoot.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tasksRoot._toggle(chkRow.modelData.id)
                    }
                }
            }

            Text {
                visible: tasksRoot.visibleTasks.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: qsTr("All caught up")
                font.family: "Google Sans"
                font.pixelSize: Math.max(9, Math.round(12.5 * tasksRoot.s))
                color: tasksRoot.inkSecondary
            }

            Item { Layout.fillHeight: true }
        }
    }

    // =========================================================================
    // STYLE 2: PAPER — Adaptive Neobrutalist notebook checklist card
    // =========================================================================
    Item {
        id: paperTasksRoot
        visible: tasksRoot.tasksStyle === "paper"
        anchors.fill: parent

        readonly property real nbOff: Math.max(3, Math.round(5 * tasksRoot.s))
        readonly property real nbBorder: Math.max(2, Math.round(2.5 * tasksRoot.s))
        readonly property color nbBg: tasksRoot.colorTone === "dark" ? Colors.cfg.textBright : Colors.m3SurfaceContainerHigh
        readonly property color nbBorderCol: Qt.alpha(tasksRoot.inkPrimary, 0.86)

        Rectangle {
            x: parent.nbOff
            y: parent.nbOff
            width: parent.width - parent.nbOff
            height: parent.height - parent.nbOff
            radius: Math.max(2, Math.round(4 * tasksRoot.s))
            color: "#090a0d"
        }

        Rectangle {
            width: parent.width - parent.nbOff
            height: parent.height - parent.nbOff
            radius: Math.max(2, Math.round(4 * tasksRoot.s))
            color: parent.nbBg
            border.width: parent.nbBorder
            border.color: parent.nbBorderCol

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: parent.border.width
                spacing: 0

                Rectangle {
                    visible: tasksRoot.showHeader
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(18, Math.round(28 * tasksRoot.s))
                    color: tasksRoot.inkAccent

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Math.max(1.5, Math.round(2 * tasksRoot.s))
                        color: paperTasksRoot.nbBorderCol
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(10 * tasksRoot.s)
                        anchors.rightMargin: Math.round(10 * tasksRoot.s)
                        Text {
                            Layout.fillWidth: true
                            text: qsTr("TASKS // %1").arg(tasksRoot.pendingCount)
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Math.max(7, Math.round(10.5 * tasksRoot.s))
                            font.weight: Font.Black
                            color: tasksRoot.widgetPal.onAccent
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: Math.max(5, Math.round(8 * tasksRoot.s))
                    spacing: Math.max(3, Math.round(5 * tasksRoot.s))

                    Repeater {
                        model: tasksRoot.visibleTasks
                        delegate: Item {
                            id: pTaskRow
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(18, Math.round(26 * tasksRoot.s))

                            RowLayout {
                                anchors.fill: parent
                                spacing: Math.max(6, Math.round(8 * tasksRoot.s))

                                Rectangle {
                                    Layout.preferredWidth: Math.max(12, Math.round(16 * tasksRoot.s))
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: 0
                                    color: pTaskRow.modelData.done ? tasksRoot.accentSuccess : "transparent"
                                    border.width: Math.max(1.5, Math.round(2 * tasksRoot.s))
                                    border.color: paperTasksRoot.nbBorderCol

                                    Text {
                                        visible: Boolean(pTaskRow.modelData.done)
                                        anchors.centerIn: parent
                                        text: "check"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: Math.max(8, Math.round(12 * tasksRoot.s))
                                        color: tasksRoot.widgetPal.onAccent
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: tasksRoot._taskLabel(pTaskRow.modelData)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: Math.max(8, Math.round(11.5 * tasksRoot.s))
                                    font.weight: Font.Bold
                                    font.strikeout: Boolean(pTaskRow.modelData.done)
                                    color: pTaskRow.modelData.done ? tasksRoot.inkSecondary : tasksRoot.inkPrimary
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: tasksRoot.interactive
                                cursorShape: Qt.PointingHandCursor
                                onClicked: tasksRoot._toggle(pTaskRow.modelData.id)
                            }
                        }
                    }

                    Text {
                        visible: tasksRoot.visibleTasks.length === 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: qsTr("NO PENDING TASKS")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(8, Math.round(11 * tasksRoot.s))
                        color: tasksRoot.inkSecondary
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }

    // =========================================================================
    // STYLE 3: FOCUS — Single highest-priority "Next Up" spotlight
    // =========================================================================
    Item {
        visible: tasksRoot.tasksStyle === "focus"
        anchors.fill: parent

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - Math.round(12 * tasksRoot.s)
            spacing: Math.max(4, Math.round(6 * tasksRoot.s))

            RowLayout {
                visible: tasksRoot.showHeader
                Layout.fillWidth: true
                spacing: Math.max(4, Math.round(6 * tasksRoot.s))

                Rectangle {
                    implicitWidth: focBadgeRow.implicitWidth + Math.max(8, Math.round(12 * tasksRoot.s))
                    implicitHeight: Math.max(15, Math.round(21 * tasksRoot.s))
                    width: implicitWidth
                    height: implicitHeight
                    radius: height * 0.5
                    color: tasksRoot.widgetPal.surfaceContainer

                    Row {
                        id: focBadgeRow
                        anchors.centerIn: parent
                        spacing: Math.max(3, Math.round(4 * tasksRoot.s))
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "center_focus_strong"
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: Math.max(9, Math.round(12 * tasksRoot.s))
                            color: tasksRoot.widgetPal.onSurfaceContainer
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Next Up")
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(7, Math.round(10 * tasksRoot.s))
                            font.weight: Font.DemiBold
                            color: tasksRoot.widgetPal.onSurfaceContainer
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: qsTr("%1 pending").arg(tasksRoot.pendingCount)
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(7, Math.round(10.5 * tasksRoot.s))
                    color: tasksRoot.inkSecondary
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.max(8, Math.round(10 * tasksRoot.s))

                Rectangle {
                    visible: tasksRoot.nextPendingTask !== null
                    Layout.preferredWidth: Math.max(16, Math.round(24 * tasksRoot.s))
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: Math.max(4, Math.round(7 * tasksRoot.s))
                    color: (tasksRoot.nextPendingTask && tasksRoot.nextPendingTask.done) ? tasksRoot.accentSuccess : "transparent"
                    border.width: Math.max(1.5, Math.round(2 * tasksRoot.s))
                    border.color: (tasksRoot.nextPendingTask && tasksRoot.nextPendingTask.done) ? tasksRoot.accentSuccess : tasksRoot.accentWarm

                    Text {
                        visible: Boolean(tasksRoot.nextPendingTask && tasksRoot.nextPendingTask.done)
                        anchors.centerIn: parent
                        text: "check"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(10, Math.round(15 * tasksRoot.s))
                        color: tasksRoot.widgetPal.onAccent
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: tasksRoot.interactive && tasksRoot.nextPendingTask !== null
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (tasksRoot.nextPendingTask) tasksRoot._toggle(tasksRoot.nextPendingTask.id)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: tasksRoot.nextPendingTask ? tasksRoot._taskLabel(tasksRoot.nextPendingTask) : qsTr("All tasks completed")
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(10, Math.round(17 * tasksRoot.s))
                    font.weight: Font.Bold
                    color: tasksRoot.nextPendingTask ? tasksRoot.inkPrimary : tasksRoot.inkSecondary
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                }
            }
        }
    }

    // =========================================================================
    // STYLE 4: TERMINAL (ASCII) — Monospace TUI checklist
    // =========================================================================
    Item {
        visible: tasksRoot.tasksStyle === "terminal"
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            width: parent.width - Math.round(12 * tasksRoot.s)
            spacing: Math.max(2, Math.round(4 * tasksRoot.s))

            Text {
                visible: tasksRoot.showHeader
                width: parent.width
                text: "┌─[ TASKS · " + tasksRoot.pendingCount + " left ]────────┐"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(11 * tasksRoot.s))
                font.weight: Font.Bold
                color: tasksRoot.inkAccent
                elide: Text.ElideRight
            }

            Repeater {
                model: tasksRoot.visibleTasks
                delegate: Item {
                    id: tAsciiRow
                    required property var modelData
                    width: parent.width
                    height: Math.max(14, Math.round(20 * tasksRoot.s))

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        text: (tAsciiRow.modelData.done ? "[x] " : "[ ] ") + tasksRoot._taskLabel(tAsciiRow.modelData)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Math.max(8, Math.round(11.5 * tasksRoot.s))
                        font.weight: tAsciiRow.modelData.done ? Font.Normal : Font.Medium
                        font.strikeout: Boolean(tAsciiRow.modelData.done)
                        color: tAsciiRow.modelData.done ? tasksRoot.inkSecondary : tasksRoot.inkPrimary
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: tasksRoot.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tasksRoot._toggle(tAsciiRow.modelData.id)
                    }
                }
            }

            Text {
                visible: tasksRoot.visibleTasks.length === 0
                width: parent.width
                text: "  (empty)"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(8, Math.round(11 * tasksRoot.s))
                color: tasksRoot.inkSecondary
            }

            Text {
                width: parent.width
                text: "└───────────────────────────┘"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(7, Math.round(11 * tasksRoot.s))
                color: Qt.alpha(tasksRoot.inkPrimary, 0.45)
                elide: Text.ElideRight
            }
        }
    }

    // =========================================================================
    // STYLE 5: MATERIAL — Expressive M3 tonal task cards with morphing checkboxes
    // =========================================================================
    Item {
        visible: tasksRoot.tasksStyle === "material"
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.max(3, Math.round(5 * tasksRoot.s))
            spacing: Math.max(5, Math.round(7 * tasksRoot.s))

            RowLayout {
                visible: tasksRoot.showHeader
                Layout.fillWidth: true
                spacing: Math.max(6, Math.round(8 * tasksRoot.s))

                Rectangle {
                    Layout.preferredWidth: Math.max(18, Math.round(26 * tasksRoot.s))
                    Layout.preferredHeight: Layout.preferredWidth
                    radius: Layout.preferredWidth * 0.5
                    color: tasksRoot.widgetPal.surfaceContainer

                    Text {
                        anchors.centerIn: parent
                        text: "task_alt"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: Math.max(10, Math.round(15 * tasksRoot.s))
                        color: tasksRoot.widgetPal.onSurfaceContainer
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: qsTr("Tasks")
                    font.family: "Google Sans"
                    font.pixelSize: Math.max(10, Math.round(14.5 * tasksRoot.s))
                    font.weight: Font.DemiBold
                    color: tasksRoot.inkPrimary
                }

                Rectangle {
                    implicitWidth: matLeftLbl.implicitWidth + Math.max(10, Math.round(14 * tasksRoot.s))
                    implicitHeight: Math.max(16, Math.round(22 * tasksRoot.s))
                    width: implicitWidth
                    height: implicitHeight
                    radius: height * 0.5
                    color: tasksRoot.widgetPal.surfaceContainer

                    Text {
                        id: matLeftLbl
                        anchors.centerIn: parent
                        text: qsTr("%1 left").arg(tasksRoot.pendingCount)
                        font.family: "Google Sans"
                        font.pixelSize: Math.max(8, Math.round(10.5 * tasksRoot.s))
                        font.weight: Font.Medium
                        font.features: ({ "tnum": 1 })
                        color: tasksRoot.widgetPal.onSurfaceContainer
                    }
                }
            }

            Repeater {
                model: tasksRoot.visibleTasks
                delegate: Rectangle {
                    id: matTaskRow
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(24, Math.round(34 * tasksRoot.s))
                    radius: Math.max(8, Math.round(16 * tasksRoot.s))
                    color: matTaskMa.pressed
                        ? Qt.alpha(tasksRoot.inkPrimary, 0.16)
                        : (matTaskMa.containsMouse ? Qt.alpha(Colors.m3SurfaceContainerHigh, 0.92) : Qt.alpha(Colors.m3SurfaceContainerHigh, 0.68))
                    border.width: Math.max(1, Math.round(1 * tasksRoot.s))
                    border.color: Qt.alpha(Colors.cfg.outlineVariant, 0.18)
                    scale: matTaskMa.pressed ? 0.98 : 1.0
                    Behavior on color { ColorAnimation { duration: 110 } }
                    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.max(8, Math.round(11 * tasksRoot.s))
                        anchors.rightMargin: Math.max(8, Math.round(11 * tasksRoot.s))
                        spacing: Math.max(7, Math.round(10 * tasksRoot.s))

                        // M3 morphing circle -> squircle checkbox
                        Rectangle {
                            Layout.preferredWidth: Math.max(14, Math.round(20 * tasksRoot.s))
                            Layout.preferredHeight: Layout.preferredWidth
                            radius: matTaskRow.modelData.done ? Math.max(4, Math.round(7 * tasksRoot.s)) : Layout.preferredWidth * 0.5
                            color: matTaskRow.modelData.done ? tasksRoot.accentSuccess : "transparent"
                            border.width: Math.max(1.5, Math.round(2 * tasksRoot.s))
                            border.color: matTaskRow.modelData.done ? tasksRoot.accentSuccess : Qt.alpha(tasksRoot.accent2, 0.72)
                            Behavior on radius { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            Text {
                                visible: Boolean(matTaskRow.modelData.done)
                                anchors.centerIn: parent
                                text: "check"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: Math.max(9, Math.round(14 * tasksRoot.s))
                                color: tasksRoot.widgetPal.onAccent
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: tasksRoot._taskLabel(matTaskRow.modelData)
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(9, Math.round(12.5 * tasksRoot.s))
                            font.weight: matTaskRow.modelData.done ? Font.Normal : Font.Medium
                            font.strikeout: Boolean(matTaskRow.modelData.done)
                            color: matTaskRow.modelData.done ? tasksRoot.inkSecondary : tasksRoot.inkPrimary
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: !matTaskRow.modelData.done && Boolean(matTaskRow.modelData.startTime)
                            text: String(matTaskRow.modelData.startTime || "")
                            font.family: "Google Sans"
                            font.pixelSize: Math.max(7, Math.round(10 * tasksRoot.s))
                            font.weight: Font.Medium
                            font.features: ({ "tnum": 1 })
                            color: tasksRoot.inkSecondary
                        }

                        Rectangle {
                            visible: !matTaskRow.modelData.done && matTaskRow.modelData.priority && matTaskRow.modelData.priority !== "none"
                            Layout.preferredWidth: Math.max(5, Math.round(7 * tasksRoot.s))
                            Layout.preferredHeight: Layout.preferredWidth
                            radius: Layout.preferredWidth * 0.5
                            color: TaskService.getPriorityColor(matTaskRow.modelData.priority)
                        }
                    }

                    MouseArea {
                        id: matTaskMa
                        anchors.fill: parent
                        hoverEnabled: tasksRoot.interactive
                        enabled: tasksRoot.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tasksRoot._toggle(matTaskRow.modelData.id)
                    }
                }
            }

            Text {
                visible: tasksRoot.visibleTasks.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: qsTr("All caught up")
                font.family: "Google Sans"
                font.pixelSize: Math.max(9, Math.round(12.5 * tasksRoot.s))
                color: tasksRoot.inkSecondary
            }

            Item { Layout.fillHeight: true }
        }
    }
}
