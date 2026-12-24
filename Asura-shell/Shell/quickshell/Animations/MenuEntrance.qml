import QtQuick

QtObject {
    id: root

    property bool active: true

    property int duration: 320
    property int delay: 0
    property real startOffsetY: 14
    property real startScale: 0.98

    readonly property real progress: animProgress.value
    readonly property real opacity: Math.max(0.0, Math.min(1.0, progress))
    readonly property real offsetY: Motion.reduce ? 0 : (startOffsetY * (1.0 - progress))
    readonly property real scale: Motion.reduce ? 1.0 : (startScale + (1.0 - startScale) * progress)
    readonly property bool running: animSeq.running

    function staggerDelay(index, stepMs) {
        var step = stepMs !== undefined ? stepMs : 35;
        return Motion.reduce ? 0 : (Motion.dur(delay) + (index * Motion.dur(step)));
    }

    function restart() {
        animSeq.stop();
        if (Motion.reduce || root.duration <= 0) {
            animProgress.value = active ? 1.0 : 0.0;
            return;
        }
        animProgress.value = 0.0;
        if (active) {
            animSeq.restart();
        }
    }

    function reset() {
        animSeq.stop();
        animProgress.value = active ? 1.0 : 0.0;
    }

    onActiveChanged: {
        if (active) {
            restart();
        } else {
            animSeq.stop();
            animProgress.value = 0.0;
        }
    }

    property QtObject _internal: QtObject {
        id: animProgress
        property real value: root.active ? 1.0 : 0.0
    }

    property SequentialAnimation animation: SequentialAnimation {
        id: animSeq

        PauseAnimation {
            duration: Motion.dur(Math.max(0, root.delay))
        }

        NumberAnimation {
            target: animProgress
            property: "value"
            from: 0.0
            to: 1.0
            duration: Motion.dur(root.duration)
            easing.type: Easing.OutCubic
        }
    }

    Component.onCompleted: {
        if (active) {
            restart();
        } else {
            animProgress.value = 0.0;
        }
    }
}
