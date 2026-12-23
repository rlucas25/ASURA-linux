import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Services

PanelWindow {
    id: overlayWin

    property bool isPrimaryMonitor: true

    visible: UpdateService.overlayVisible
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "asura-update-overlay"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: (visible && isPrimaryMonitor && UpdateService.overlayPhase === "error")
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None

    FocusScope {
        anchors.fill: parent
        focus: overlayWin.visible && overlayWin.isPrimaryMonitor && UpdateService.overlayPhase === "error"
        Keys.onEscapePressed: {
            if (UpdateService.overlayPhase === "error") {
                UpdateService.dismissOverlay();
            }
        }

        UpdateOverlayContent {
            anchors.fill: parent
            overlayPhase: UpdateService.overlayPhase
            operationKind: UpdateService.operationKind
            progress: UpdateService.progress
            stageId: UpdateService.stageId
            stageMessage: UpdateService.stageMessage
            errorMessage: UpdateService.errorMessage
            currentVersion: UpdateService.currentVersion
            targetVersion: UpdateService.operationKind === "rollback"
                ? UpdateService.backupVersion
                : UpdateService.latestVersion
            updateBranch: UpdateService.updateBranch
            isPrimaryMonitor: overlayWin.isPrimaryMonitor

            onCurtainExited: {
                if (overlayWin.isPrimaryMonitor) {
                    UpdateService.notifyCurtainExited();
                }
            }
            onDismissRequested: UpdateService.dismissOverlay()
            onRetryRequested: UpdateService.retryFromOverlay()
        }
    }
}
