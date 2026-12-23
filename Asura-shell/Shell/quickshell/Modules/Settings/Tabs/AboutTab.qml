import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Asura
import qs.Services
import "../Components"

ColumnLayout {
    id: tabRoot

    required property var settingsRoot
    readonly property var root: settingsRoot
    Layout.fillWidth: true
    spacing: 16

    Component.onCompleted: {
        SystemMonitorService.subscribe();
        SystemMonitorService.refresh();
        if (UpdateService.lastCheckTimestamp === 0) {
            UpdateService.checkForUpdates(false);
        }
    }

    Component.onDestruction: {
        SystemMonitorService.unsubscribe();
    }

    function copyAllSpecs() {
        const text = [
            `OS: ${SystemMonitorService.distroName} ${SystemMonitorService.arch}`,
            `Host: ${SystemMonitorService.hostName}`,
            `Kernel: ${SystemMonitorService.kernelVersion}`,
            `Uptime: ${SystemMonitorService.uptimeStr}`,
            `Packages: ${SystemMonitorService.packageCount}`,
            `Shell: ${SystemMonitorService.userShell}`,
            `WM: ${SystemMonitorService.wmVersion}`,
            `CPU: ${SystemMonitorService.cpuModel} (${SystemMonitorService.cpuCores} cores)`,
            `GPU: ${SystemMonitorService.gpuName}`,
            `Memory: ${SystemMonitorService.memUsedGb} GB / ${SystemMonitorService.memTotalGb} GB`,
            `Disk: ${SystemMonitorService.diskUsedGb} GB / ${SystemMonitorService.diskTotalGb} GB`
        ].join("\n");
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", text]);
        root.showToast(qsTr("System specifications copied to clipboard!"), "content_copy");
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: heroContentRow.implicitHeight + 40
        radius: Config.m3CardRadius
        color: Colors.m3SurfaceContainer

        RowLayout {
            id: heroContentRow
            anchors.fill: parent
            anchors.margins: 20
            spacing: 20

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 88
                implicitHeight: 88
                radius: 44
                color: Colors.m3IconContainer

                Text {
                    anchors.centerIn: parent
                    text: "desktop_windows"
                    font.pixelSize: 42
                    font.family: "Material Symbols Rounded"
                    color: Colors.cfg.primary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                RowLayout {
                    spacing: 8

                    Text {
                        text: SystemMonitorService.distroName || "Linux"
                        font.pixelSize: 22
                        font.bold: true
                        font.family: "Google Sans"
                        color: root.textBright
                    }

                    Rectangle {
                        implicitWidth: archText.implicitWidth + 14
                        implicitHeight: 20
                        radius: 10
                        color: Colors.m3SecondaryContainer

                        Text {
                            id: archText
                            anchors.centerIn: parent
                            text: SystemMonitorService.arch || "x86_64"
                            font.pixelSize: 10
                            font.bold: true
                            font.family: "Google Sans"
                            color: Colors.m3OnSecondaryContainer
                        }
                    }
                }

                Text {
                    text: "Kernel " + (SystemMonitorService.kernelVersion || "Loading...") + " • Host: " + (SystemMonitorService.hostName || "localhost")
                    font.pixelSize: 11
                    font.family: "Google Sans"
                    color: root.textMuted
                }

                Text {
                    text: (SystemMonitorService.wmVersion || "Hyprland") + " • Shell: " + (SystemMonitorService.userShell || "bash")
                    font.pixelSize: 11
                    font.family: "Google Sans"
                    color: root.textMuted
                }

                Row {
                    Layout.topMargin: 4
                    spacing: -6

                    readonly property var paletteColors: [
                        { color: Colors.cfg.primary, name: "Primary" },
                        { color: Colors.cfg.secondary, name: "Secondary" },
                        { color: Colors.cfg.tertiary, name: "Tertiary" },
                        { color: Colors.cfg.surfaceContainer, name: "Surface" },
                        { color: Colors.cfg.warning, name: "Warning" },
                        { color: Colors.cfg.error, name: "Error" }
                    ]

                    Repeater {
                        model: parent.paletteColors

                        Rectangle {
                            id: dotRect
                            required property var modelData
                            required property int index

                            width: 24
                            height: 24
                            radius: 12
                            color: modelData.color
                            z: 10 - index
                            border.width: 2
                            border.color: root.surface

                            scale: dotMa.containsMouse ? 1.25 : 1.0
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            MouseArea {
                                id: dotMa
                                anchors.fill: parent
                                hoverEnabled: true
                            }

                            ToolTip.visible: dotMa.containsMouse
                            ToolTip.text: modelData.name + ": " + modelData.color
                            ToolTip.delay: 200
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                spacing: 8

                SettingButton {
                    text: qsTr("Copy Specs")
                    icon: "content_copy"
                    variant: "secondary"
                    compact: true
                    onClicked: tabRoot.copyAllSpecs()
                }

                SettingButton {
                    text: qsTr("Reload Shell")
                    icon: "refresh"
                    variant: "primary"
                    compact: true
                    onClicked: {
                        if (root && root.reloadShellProc) {
                            root.reloadShellProc.running = true;
                        } else {
                            Quickshell.reload(true);
                        }
                    }
                }
            }
        }
    }

    SettingSectionHeader {
        id: hwHeader
        icon: "memory"
        title: qsTr("Hardware & Specifications")
        description: qsTr("Live telemetry for processor, graphics, memory, and storage")
        collapsible: true
        hint: qsTr("Displays live hardware usage percentages, temperatures, and storage metrics")
        targetContent: hwGrid
    }

    GridLayout {
        id: hwGrid
        columns: 2
        columnSpacing: 12
        rowSpacing: 12
        Layout.fillWidth: true

        AboutCard {
            icon: "memory"
            label: qsTr("Processor (CPU)")
            value: SystemMonitorService.cpuModel
            subtitle: SystemMonitorService.cpuCores + " Cores • " + SystemMonitorService.cpuTemp + "°C • " + Math.round(SystemMonitorService.cpuPercent) + "% load"
            progress: SystemMonitorService.cpuPercent / 100.0
            copyText: SystemMonitorService.cpuModel
            accentColor: Colors.cfg.primary
            onCopied: (t) => root.showToast(qsTr("CPU model copied"), "content_copy")
        }

        AboutCard {
            icon: "videogame_asset"
            label: qsTr("Graphics (GPU)")
            value: SystemMonitorService.gpuName
            subtitle: (SystemMonitorService.gpuTemp > 0 ? (SystemMonitorService.gpuTemp + "°C • ") : "") + Math.round(SystemMonitorService.gpuPercent) + "% load" + (SystemMonitorService.gpuTotalGb > 0 ? (" • " + SystemMonitorService.gpuUsedGb + "/" + SystemMonitorService.gpuTotalGb + " GB") : "")
            progress: SystemMonitorService.gpuPercent / 100.0
            copyText: SystemMonitorService.gpuName
            accentColor: Colors.cfg.secondary
            onCopied: (t) => root.showToast(qsTr("GPU model copied"), "content_copy")
        }

        AboutCard {
            icon: "memory"
            label: qsTr("System Memory")
            value: SystemMonitorService.memUsedGb + " GB / " + SystemMonitorService.memTotalGb + " GB"
            subtitle: Math.round(SystemMonitorService.memPercent) + "% used" + (SystemMonitorService.swapPercent > 0 ? (" • Swap " + Math.round(SystemMonitorService.swapPercent) + "%") : "")
            progress: SystemMonitorService.memPercent / 100.0
            copyText: SystemMonitorService.memUsedGb + " GB / " + SystemMonitorService.memTotalGb + " GB"
            accentColor: Colors.cfg.primary
            onCopied: (t) => root.showToast(qsTr("Memory info copied"), "content_copy")
        }

        AboutCard {
            icon: "hard_drive"
            label: qsTr("Root Storage (/)")
            value: SystemMonitorService.diskUsedGb + " GB / " + SystemMonitorService.diskTotalGb + " GB"
            subtitle: SystemMonitorService.diskFreeGb + " GB free (" + Math.round(SystemMonitorService.diskPercent) + "% used)"
            progress: SystemMonitorService.diskPercent / 100.0
            copyText: SystemMonitorService.diskUsedGb + " GB / " + SystemMonitorService.diskTotalGb + " GB"
            accentColor: Colors.cfg.tertiary
            onCopied: (t) => root.showToast(qsTr("Storage info copied"), "content_copy")
        }
    }

    SettingSectionHeader {
        id: swHeader
        icon: "terminal"
        title: qsTr("Software & Desktop Environment")
        description: qsTr("Compositor, kernel build, user shell, and package manager")
        collapsible: true
        hint: qsTr("Software environment and package management details")
        targetContent: swGrid
    }

    GridLayout {
        id: swGrid
        columns: 2
        columnSpacing: 12
        rowSpacing: 12
        Layout.fillWidth: true

        AboutCard {
            icon: "laptop"
            label: qsTr("Operating System")
            value: SystemMonitorService.distroName
            subtitle: (SystemMonitorService.arch || "x86_64") + " • Host: " + (SystemMonitorService.hostName || "localhost")
            copyText: SystemMonitorService.distroName
            accentColor: Colors.cfg.primary
            onCopied: (t) => root.showToast(qsTr("OS info copied"), "content_copy")
        }

        AboutCard {
            icon: "desktop_windows"
            label: qsTr("Window Manager")
            value: SystemMonitorService.wmVersion || "Hyprland"
            subtitle: qsTr("Wayland display server compositor")
            copyText: SystemMonitorService.wmVersion || "Hyprland"
            accentColor: Colors.cfg.secondary
            onCopied: (t) => root.showToast(qsTr("WM version copied"), "content_copy")
        }

        AboutCard {
            icon: "terminal"
            label: qsTr("Linux Kernel")
            value: SystemMonitorService.kernelVersion || "Loading..."
            subtitle: qsTr("Core system kernel build")
            copyText: SystemMonitorService.kernelVersion
            accentColor: Colors.cfg.tertiary
            onCopied: (t) => root.showToast(qsTr("Kernel version copied"), "content_copy")
        }

        AboutCard {
            icon: "widgets"
            label: qsTr("Packages")
            value: SystemMonitorService.packageCount || "Loading..."
            subtitle: qsTr("Installed packages in package manager")
            copyText: SystemMonitorService.packageCount
            accentColor: Colors.cfg.primary
            onCopied: (t) => root.showToast(qsTr("Packages count copied"), "content_copy")
        }

        AboutCard {
            icon: "terminal"
            label: qsTr("Default Shell")
            value: SystemMonitorService.userShell || "bash"
            subtitle: qsTr("Interactive command interpreter")
            copyText: SystemMonitorService.userShell
            accentColor: Colors.cfg.secondary
            onCopied: (t) => root.showToast(qsTr("Shell name copied"), "content_copy")
        }

        AboutCard {
            icon: "schedule"
            label: qsTr("System Uptime")
            value: SystemMonitorService.uptimeStr || "Loading..."
            subtitle: qsTr("Time elapsed since system startup")
            copyText: SystemMonitorService.uptimeStr
            accentColor: Colors.cfg.tertiary
            onCopied: (t) => root.showToast(qsTr("Uptime copied"), "content_copy")
        }
    }

    SettingSectionHeader {
        id: updateHeader
        icon: "update"
        title: qsTr("Software Updates")
        description: qsTr("System releases, update channel and automatic update preferences")
        collapsible: true
        hint: qsTr("Check for Asura Shell updates and configure automatic background updates")
        targetContent: updateCard
    }

    Rectangle {
        id: updateCard
        Layout.fillWidth: true
        implicitHeight: updateCol.implicitHeight + 32
        radius: 14
        color: root.surface
        border.color: "transparent"
        border.width: 0

        ColumnLayout {
            id: updateCol
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 44
                    radius: 22
                    color: UpdateService.updateAvailable ? Qt.alpha(Colors.cfg.warning, 0.16) : Colors.m3IconContainer

                    Text {
                        id: updateStatusIcon
                        anchors.centerIn: parent
                        text: (UpdateService.checking || UpdateService.updating)
                            ? "sync"
                            : (UpdateService.updateAvailable ? "arrow_circle_down" : "verified")
                        font.pixelSize: 22
                        font.family: "Material Symbols Rounded"
                        color: UpdateService.updateAvailable ? Colors.cfg.warning : Colors.cfg.primary

                        RotationAnimation on rotation {
                            running: UpdateService.checking || UpdateService.updating
                            from: 0
                            to: 360
                            loops: Animation.Infinite
                            duration: 1200
                            onRunningChanged: {
                                if (!running)
                                    updateStatusIcon.rotation = 0;
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        spacing: 8

                        Text {
                            text: qsTr("Asura Shell Updates")
                            font.pixelSize: 15
                            font.bold: true
                            font.family: "Google Sans"
                            color: root.textBright
                        }

                        Rectangle {
                            implicitWidth: badgeText.implicitWidth + 14
                            implicitHeight: 22
                            radius: 11
                            color: {
                                if (UpdateService.updating) return Colors.m3SecondaryContainer;
                                if (UpdateService.checking) return Qt.alpha(Colors.cfg.tertiary, 0.18);
                                if (UpdateService.updateAvailable) return Qt.alpha(Colors.cfg.warning, 0.18);
                                return Colors.m3SecondaryContainer;
                            }

                            Text {
                                id: badgeText
                                anchors.centerIn: parent
                                text: {
                                    if (UpdateService.updating) return qsTr("Updating...");
                                    if (UpdateService.checking) return qsTr("Checking...");
                                    if (UpdateService.updateAvailable) return qsTr("Update Available");
                                    return qsTr("Up to Date");
                                }
                                font.pixelSize: 10
                                font.bold: true
                                font.family: "Google Sans"
                                color: {
                                    if (UpdateService.updating) return Colors.cfg.primary;
                                    if (UpdateService.checking) return Colors.cfg.tertiary;
                                    if (UpdateService.updateAvailable) return Colors.cfg.warning;
                                    return Colors.cfg.secondary;
                                }
                            }
                        }
                    }

                    Text {
                        text: UpdateService.statusMessage + (UpdateService.lastCheckStr !== "" ? (" • " + qsTr("Last checked at %1").arg(UpdateService.lastCheckStr)) : "")
                        font.pixelSize: 11
                        font.family: "Google Sans"
                        color: root.textMuted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 12
                rowSpacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 72
                    radius: Config.m3ItemRadius
                    color: Colors.m3SurfaceContainerHigh

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Rectangle {
                            implicitWidth: 38
                            implicitHeight: 38
                            radius: 19
                            color: Colors.m3IconContainer

                            Text {
                                anchors.centerIn: parent
                                text: "check_circle"
                                font.pixelSize: 20
                                font.family: "Material Symbols Rounded"
                                color: Colors.cfg.primary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: qsTr("INSTALLED VERSION")
                                font.pixelSize: 10
                                font.bold: true
                                font.family: "Google Sans"
                                color: Colors.cfg.textSecondary
                            }

                            RowLayout {
                                spacing: 8

                                Text {
                                    text: UpdateService.currentVersion
                                    font.pixelSize: 15
                                    font.bold: true
                                    font.family: "Google Sans"
                                    color: root.textBright
                                }

                                Rectangle {
                                    visible: UpdateService.updateBranch !== "" && UpdateService.updateBranch !== "main"
                                    implicitWidth: branchBadgeText.implicitWidth + 14
                                    implicitHeight: 20
                                    radius: 10
                                    color: Colors.m3SecondaryContainer

                                    Text {
                                        id: branchBadgeText
                                        anchors.centerIn: parent
                                        text: UpdateService.updateBranch
                                        font.pixelSize: 10
                                        font.bold: true
                                        font.family: "Google Sans"
                                        color: Colors.m3OnSecondaryContainer
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 72
                    radius: Config.m3ItemRadius
                    color: UpdateService.updateAvailable ? Colors.m3SecondaryContainer : Colors.m3SurfaceContainerHigh

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Rectangle {
                            implicitWidth: 38
                            implicitHeight: 38
                            radius: 19
                            color: UpdateService.updateAvailable ? Qt.alpha(Colors.m3OnSecondaryContainer, 0.16) : Colors.m3IconContainer

                            Text {
                                anchors.centerIn: parent
                                text: UpdateService.updateAvailable ? "upgrade" : "task_alt"
                                font.pixelSize: 20
                                font.family: "Material Symbols Rounded"
                                color: UpdateService.updateAvailable ? Colors.cfg.primary : Colors.cfg.secondary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: qsTr("LATEST VERSION")
                                font.pixelSize: 10
                                font.bold: true
                                font.family: "Google Sans"
                                color: Colors.cfg.textSecondary
                            }

                            Text {
                                text: UpdateService.latestVersion
                                font.pixelSize: 15
                                font.bold: true
                                font.family: "Google Sans"
                                color: UpdateService.updateAvailable ? Colors.cfg.primary : root.textBright
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingButton {
                    text: UpdateService.checking ? qsTr("Checking...") : qsTr("Check for Updates")
                    icon: "refresh"
                    variant: "secondary"
                    compact: true
                    disabled: UpdateService.checking || UpdateService.updating || UpdateService.rollingBack
                    onClicked: {
                        UpdateService.checkForUpdates(true);
                    }
                }

                SettingButton {
                    text: UpdateService.updating ? qsTr("Updating...") : qsTr("Update Now")
                    icon: "system_update"
                    variant: "primary"
                    compact: true
                    disabled: UpdateService.updating || UpdateService.rollingBack || (!UpdateService.updateAvailable && !UpdateService.checking)
                    onClicked: {
                        root.showToast(qsTr("Starting update process..."), "system_update");
                        UpdateService.applyUpdate();
                    }
                }

                SettingButton {
                    visible: UpdateService.hasBackup
                    text: UpdateService.rollingBack ? qsTr("Restoring...") : (UpdateService.backupVersion !== "" ? qsTr("Restore %1").arg(UpdateService.backupVersion) : qsTr("Rollback"))
                    icon: "history"
                    variant: "secondary"
                    compact: true
                    disabled: UpdateService.checking || UpdateService.updating || UpdateService.rollingBack
                    onClicked: {
                        root.showToast(qsTr("Restoring previous version..."), "history");
                        UpdateService.rollbackUpdate();
                    }
                }

                Item { Layout.fillWidth: true }
            }

            Rectangle {
                id: releaseNotesCard

                property bool expanded: false

                function escapeHtml(str) {
                    return String(str || "")
                        .replace(/&/g, "&amp;")
                        .replace(/</g, "&lt;")
                        .replace(/>/g, "&gt;");
                }

                function formatInlineMarkdown(rawText) {
                    var text = escapeHtml(rawText);
                    var codeTokens = [];
                    var codeColor = Colors.cfg.primary ? Colors.cfg.primary.toString() : "#89B4FA";
                    var boldColor = root.textBright ? root.textBright.toString() : "#FFFFFF";

                    // Extract inline code first so asterisks inside code are preserved
                    text = text.replace(/`([^`]+)`/g, function(_, code) {
                        var idx = codeTokens.length;
                        codeTokens.push("<span style=\"font-family:'JetBrains Mono','GeistMono Nerd Font Propo',monospace; color:" + codeColor + ";\">" + code + "</span>");
                        return "@@CODE_" + idx + "@@";
                    });

                    // Bold (**...**)
                    text = text.replace(/\*\*([^*]+)\*\*/g, "<b style=\"color:" + boldColor + ";\">$1</b>");

                    // Italic (*...*)
                    text = text.replace(/\*([^*]+)\*/g, "<i>$1</i>");

                    // Restore inline code tokens
                    for (var i = 0; i < codeTokens.length; i++) {
                        text = text.replace("@@CODE_" + i + "@@", codeTokens[i]);
                    }
                    return text;
                }

                function sectionMeta(title) {
                    var key = String(title || "").trim().toLowerCase();
                    if (key === "added" || key === "new") {
                        return { icon: "add_circle", color: Colors.cfg.primary };
                    }
                    if (key === "changed" || key === "improved" || key === "updated") {
                        return { icon: "tune", color: Colors.cfg.secondary };
                    }
                    if (key === "fixed" || key === "bug fixes") {
                        return { icon: "bug_report", color: Colors.cfg.tertiary };
                    }
                    if (key === "removed" || key === "deprecated") {
                        return { icon: "remove_circle", color: Colors.cfg.error || "#ff5555" };
                    }
                    return { icon: "auto_awesome", color: Colors.cfg.primary };
                }

                readonly property var parsedReleaseSections: {
                    var raw = UpdateService.releaseNotes || "";
                    var lines = raw.split(/\r?\n/);
                    var sections = [];
                    var current = null;

                    for (var i = 0; i < lines.length; i++) {
                        var line = lines[i].trim();
                        if (!line)
                            continue;

                        var headingMatch = line.match(/^#{2,4}\s+(.+)$/);
                        if (headingMatch) {
                            current = {
                                title: headingMatch[1].trim(),
                                items: []
                            };
                            sections.push(current);
                            continue;
                        }

                        var bulletMatch = line.match(/^[-*]\s+(.+)$/);
                        var textContent = bulletMatch ? bulletMatch[1].trim() : line;
                        if (!current) {
                            current = {
                                title: qsTr("Highlights"),
                                items: []
                            };
                            sections.push(current);
                        }
                        current.items.push({
                            isBullet: Boolean(bulletMatch),
                            text: textContent
                        });
                    }
                    return sections;
                }

                visible: UpdateService.releaseNotes.trim().length > 0
                Layout.fillWidth: true
                implicitHeight: releaseNotesCol.implicitHeight + 8
                radius: Config.m3ItemRadius
                color: Colors.m3SurfaceContainerHigh
                clip: true

                ColumnLayout {
                    id: releaseNotesCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 4
                    spacing: 0

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: Config.m3ClampedCardRadius(implicitHeight)
                        color: releaseNotesHeaderHover.hovered
                            ? Colors.m3SecondaryContainer
                            : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: "new_releases"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 17
                                color: releaseNotesHeaderHover.hovered ? Colors.m3OnSecondaryContainer : Colors.cfg.primary
                            }

                            Text {
                                text: qsTr("What's New in %1").arg(UpdateService.latestVersion)
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.bold: true
                                color: releaseNotesHeaderHover.hovered ? Colors.m3OnSecondaryContainer : root.textBright
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: releaseNotesCard.expanded ? qsTr("Hide") : qsTr("Show")
                                font.family: "Google Sans"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: releaseNotesHeaderHover.hovered ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                            }

                            Text {
                                text: "expand_more"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 18
                                color: releaseNotesHeaderHover.hovered ? Colors.m3OnSecondaryContainer : Colors.cfg.textSecondary
                                rotation: releaseNotesCard.expanded ? 180 : 0

                                Behavior on rotation {
                                    NumberAnimation {
                                        duration: 180
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                        }

                        HoverHandler {
                            id: releaseNotesHeaderHover
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                releaseNotesCard.expanded = !releaseNotesCard.expanded;
                            }
                        }
                    }

                    Rectangle {
                        visible: releaseNotesCard.expanded
                        Layout.fillWidth: true
                        Layout.leftMargin: 10
                        Layout.rightMargin: 10
                        Layout.topMargin: 4
                        Layout.bottomMargin: 8
                        implicitHeight: 1
                        color: Qt.alpha(root.textBright, 0.08)
                    }

                    ColumnLayout {
                        visible: releaseNotesCard.expanded
                        Layout.fillWidth: true
                        Layout.leftMargin: 12
                        Layout.rightMargin: 12
                        Layout.bottomMargin: 10
                        spacing: 14

                        Repeater {
                            model: releaseNotesCard.parsedReleaseSections

                            delegate: ColumnLayout {
                                id: sectionBlock
                                required property var modelData
                                readonly property var meta: releaseNotesCard.sectionMeta(modelData.title)

                                Layout.fillWidth: true
                                spacing: 8

                                // Section Pill Header (Added / Changed / Fixed)
                                Rectangle {
                                    implicitHeight: 24
                                    implicitWidth: secHeaderRow.implicitWidth + 16
                                    radius: Config.m3PillRadius(implicitHeight)
                                    color: Qt.alpha(sectionBlock.meta.color, 0.16)

                                    RowLayout {
                                        id: secHeaderRow
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Text {
                                            text: sectionBlock.meta.icon
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 14
                                            color: sectionBlock.meta.color
                                        }

                                        Text {
                                            text: sectionBlock.modelData.title
                                            font.family: "Google Sans"
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: sectionBlock.meta.color
                                        }
                                    }
                                }

                                // Bullet Items
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 4
                                    spacing: 7

                                    Repeater {
                                        model: sectionBlock.modelData.items

                                        delegate: RowLayout {
                                            required property var modelData

                                            Layout.fillWidth: true
                                            spacing: 10

                                            Rectangle {
                                                visible: modelData.isBullet
                                                Layout.alignment: Qt.AlignTop
                                                Layout.topMargin: 7
                                                implicitWidth: 5
                                                implicitHeight: 5
                                                radius: 3
                                                color: Qt.alpha(sectionBlock.meta.color, 0.85)
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                textFormat: Text.RichText
                                                text: releaseNotesCard.formatInlineMarkdown(modelData.text)
                                                font.family: "Google Sans"
                                                font.pixelSize: 12
                                                lineHeight: 1.45
                                                color: Qt.alpha(root.textBright, 0.82)
                                                wrapMode: Text.Wrap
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

            SettingToggle {
                icon: "autorenew"
                title: qsTr("Automatic Updates")
                description: qsTr("Periodically check for updates in background and automatically apply new releases")
                hint: qsTr("Checks every 12-24h using a low-overhead cached probe and automatically pulls improvements")
                checked: Config.cfg.autoUpdate
                onToggled: (newState) => {
                    Config.cfg.autoUpdate = newState;
                    Config.save();
                    root.showToast(newState ? qsTr("Automatic updates enabled") : qsTr("Automatic updates disabled"), "autorenew");
                }
            }
        }
    }

    SettingSectionHeader {
        id: asuraHeader
        icon: "info"
        title: qsTr("About Asura Shell")
        description: qsTr("Reactive Wayland shell engine powered by Quickshell & Qt 6")
        collapsible: true
        hint: qsTr("Quick links to configuration files, directories, and documentation")
        targetContent: asuraCard
    }

    Rectangle {
        id: asuraCard
        Layout.fillWidth: true
        implicitHeight: asuraCol.implicitHeight + 40
        radius: Config.m3CardRadius
        color: Colors.m3SurfaceContainer

        ColumnLayout {
            id: asuraCol
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 44
                    radius: 22
                    color: Colors.m3IconContainer

                    Text {
                        anchors.centerIn: parent
                        text: "info"
                        font.pixelSize: 22
                        font.family: "Material Symbols Rounded"
                        color: Colors.cfg.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: "Asura Shell"
                        font.pixelSize: 15
                        font.bold: true
                        font.family: "Google Sans"
                        color: root.textBright
                    }

                    Text {
                        text: qsTr("Modern, reactive desktop shell for Hyprland • Quickshell & Qt 6")
                        font.pixelSize: 10
                        font.family: "Google Sans"
                        color: root.textMuted
                    }
                }
            }

            SettingDivider {}

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingButton {
                    text: qsTr("Config Directory")
                    icon: "folder"
                    variant: "secondary"
                    compact: true
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/.config/asura"]);
                    }
                }

                SettingButton {
                    text: qsTr("Shell Source")
                    icon: "code"
                    variant: "secondary"
                    compact: true
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", Quickshell.shellPath("")]);
                    }
                }

                Item { Layout.fillWidth: true }

                SettingButton {
                    text: qsTr("View Keybinds")
                    icon: "keyboard"
                    variant: "primary"
                    compact: true
                    onClicked: {
                        root.openTab("shortcuts");
                    }
                }
            }
        }
    }

    SettingSectionHeader {
        icon: "schedule"
        title: qsTr("Clock & Time Format")
        description: qsTr("Time standard (12h / 24h) and calendar week configuration")
    }

    SettingCard {
        SettingToggle {
            icon: "schedule"
            title: qsTr("24-Hour Time Format")
            checked: !!(Config.cfg && Config.cfg.clock24h)
            onToggled: (newState) => {
                Config.cfg.clock24h = newState;
                Config.save();
            }
        }

        SettingDivider {}

        SettingToggle {
            icon: "calendar_month"
            title: qsTr("Start Week on Monday")
            checked: !!(Config.cfg && Config.cfg.weekStartsOnMonday)
            onToggled: (newState) => {
                Config.cfg.weekStartsOnMonday = newState;
                Config.save();
            }
        }
    }

    SettingSectionHeader {
        icon: "videocam"
        title: qsTr("Desktop & System Paths")
        description: qsTr("Directories and file paths for system screen recordings and media captures")
    }

    SettingCard {
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Text {
                text: "videocam"
                font.pixelSize: 22
                font.family: "Material Symbols Rounded"
                color: root.color1
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: qsTr("Screen Recordings Folder")
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.bold: true
                    color: root.textColor
                }

                Text {
                    text: (Config.cfg && Config.cfg.recordingsFolder) ? Config.cfg.recordingsFolder : "~/Videos/Recordings"
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    color: root.textMuted
                    elide: Text.ElideMiddle
                    Layout.fillWidth: true
                }
            }

            SettingButton {
                icon: "folder_open"
                text: qsTr("Browse")
                variant: "secondary"
                compact: true
                onClicked: root.selectRecordingsFolderProc.running = true
            }

            SettingButton {
                visible: Config.cfg && Config.cfg.recordingsFolder && Config.cfg.recordingsFolder !== "~/Videos/Recordings"
                icon: "restart_alt"
                variant: "secondary"
                compact: true
                onClicked: {
                    Config.cfg.recordingsFolder = "~/Videos/Recordings";
                    Config.save();
                }
            }
        }
    }
}
