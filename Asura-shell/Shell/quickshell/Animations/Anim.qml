import QtQuick

NumberAnimation {
    id: root

    property string type: "emphasized"

    duration: {
        switch (type) {
            case "liquidOpen":
                return Motion.liquidOpen;
            case "liquidClose":
                return Motion.liquidClose;
            case "liquidSlide":
                return Motion.liquidSlide;
            case "liquidResize":
                return Motion.liquidResize;
            case "crossfade":
                return Motion.crossfade;
            case "effects":
                return Motion.effects;
            case "standard":
                return Motion.standard;
            case "expressiveFast":
                return Motion.expressiveFast;
            case "expressive":
                return Motion.expressive;
            case "emphasized":
            default:
                return Motion.emphasized;
        }
    }

    easing.type: (type === "liquidClose" || type === "crossfade") ? Easing.OutCubic : Easing.BezierSpline
    easing.bezierCurve: {
        switch (type) {
            case "liquidOpen":
                return Motion.liquidOpenCurve;
            case "liquidSlide":
                return Motion.liquidSlideCurve;
            case "liquidResize":
                return Motion.liquidResizeCurve;
            case "expressive":
                return Motion.expressiveCurve;
            case "expressiveFast":
                return Motion.expressiveFastCurve;
            case "effects":
                return Motion.effectsCurve;
            case "standard":
                return Motion.standardCurve;
            case "emphasized":
            default:
                return Motion.emphasizedCurve;
        }
    }
}
