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

    // Liquid popout open: C1-continuous 2-segment damped spring spline (fast launch -> +11% overshoot -> micro-rebound -> rest)
    readonly property int liquidOpen: dur(440)
    readonly property var liquidOpenCurve: [0.18, 0.92, 0.34, 1.11, 0.56, 1.11, 0.72, 1.11, 0.78, 0.975, 1.0, 1.0]

    // Liquid popout close: fast, strictly monotonic retract (zero overshoot past bar lip)
    readonly property int liquidClose: dur(220)
    readonly property int liquidCloseCurve: Easing.OutCubic

    // Large panels (Control Panel, Launcher, Wallpaper, Presets): weightier C1 damped spring
    readonly property int liquidLargeOpen: dur(500)
    readonly property var liquidLargeOpenCurve: [0.20, 0.90, 0.36, 1.08, 0.58, 1.08, 0.74, 1.08, 0.80, 0.985, 1.0, 1.0]
    readonly property int liquidLargeClose: dur(290)
    readonly property int liquidLargeCloseCurve: Easing.OutCubic
    readonly property int liquidLargeResize: dur(440)

    // Gliding along the bar when switching between open menus (springy overshoot + settle)
    readonly property int liquidSlide: dur(380)
    readonly property var liquidSlideCurve: [0.18, 0.94, 0.36, 1.07, 0.58, 1.07, 0.74, 1.07, 0.80, 0.99, 1.0, 1.0]

    // Morphing width/height while already settled open (springy Caelestia-style spatial morph)
    readonly property int liquidResize: dur(400)
    readonly property var liquidResizeCurve: [0.18, 0.94, 0.36, 1.07, 0.58, 1.07, 0.74, 1.07, 0.80, 0.99, 1.0, 1.0]

    // Launcher-specific liquid curves: refined, subtly damped open (+2% micro-settle) and zero-overshoot resize while typing
    readonly property int launcherOpen: dur(360)
    readonly property var launcherOpenCurve: [0.20, 0.92, 0.40, 1.02, 0.62, 1.02, 0.76, 1.02, 0.86, 1.0, 1.0, 1.0]
    readonly property int launcherClose: dur(220)
    readonly property int launcherCloseCurve: Easing.OutCubic
    readonly property int launcherResize: dur(240)
    readonly property var launcherResizeCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]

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
