pragma Singleton

import QtQuick
import Quickshell
import qs.Asura

// Centralized motion tokens for Asura-shell (inspired by Ryoku Motion.qml + Material 3 Expressive).
// Respects global speed scaling and instant Reduce Motion / Eco Mode cutoff.
Singleton {
    id: root

    readonly property bool reduce: Config.effectiveReduceMotion || (Config.cfg && Config.cfg.ecoMode === true)
    readonly property real speed: Config.effectiveMotionSpeed

    function dur(ms) {
        if (root.reduce || ms <= 0)
            return 0;
        return Math.max(1, Math.round(ms * root.speed));
    }

    // Liquid popout open: silky front-loaded expansion with a subtle expressive overshoot
    readonly property int liquidOpen: dur(380)
    readonly property var liquidOpenCurve: [0.22, 1.12, 0.24, 1.0, 1.0, 1.0]

    // Liquid popout close: fast, strictly monotonic retract (zero overshoot past bar lip)
    readonly property int liquidClose: dur(230)
    readonly property int liquidCloseCurve: Easing.OutCubic

    // Large panels (Control Panel, Launcher, Wallpaper, Presets): weightier, unhurried motion
    readonly property int liquidLargeOpen: dur(480)
    readonly property var liquidLargeOpenCurve: [0.38, 1.18, 0.22, 1.0, 1.0, 1.0]
    readonly property int liquidLargeClose: dur(360)
    readonly property int liquidLargeCloseCurve: Easing.OutCubic
    readonly property int liquidLargeResize: dur(420)

    // Gliding along the bar when switching between open menus (e.g. Volume -> Wi-Fi -> Battery)
    readonly property int liquidSlide: dur(310)
    readonly property var liquidSlideCurve: [0.16, 1.0, 0.3, 1.0, 1.0, 1.0]

    // Morphing width/height while already settled open
    readonly property int liquidResize: dur(320)
    readonly property var liquidResizeCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]

    // Dual-slot content crossfade inside the morphing popout
    readonly property int crossfade: dur(180)
    readonly property int crossfadeCurve: Easing.OutCubic

    // General shell animation tokens (used by Anim.qml)
    readonly property int effects: dur(200)
    readonly property var effectsCurve: [0.34, 0.8, 0.34, 1.0, 1.0, 1.0]

    readonly property int standard: dur(280)
    readonly property var standardCurve: [0.4, 0.0, 0.2, 1.0, 1.0, 1.0]

    readonly property int expressiveFast: dur(300)
    readonly property var expressiveFastCurve: [0.42, 1.42, 0.21, 0.94, 1.0, 1.0]

    readonly property int expressive: dur(420)
    readonly property var expressiveCurve: [0.38, 1.21, 0.22, 1.0, 1.0, 1.0]

    readonly property int emphasized: dur(380)
    readonly property var emphasizedCurve: [0.2, 0.0, 0.0, 1.0, 1.0, 1.0]

    readonly property int staggerStep: dur(30)
}
