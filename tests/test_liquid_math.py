import json
import os
import shutil
import subprocess
import unittest

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIQUID_MATH_JS = os.path.join(
    BASE_DIR, "Asura-shell", "Shell", "quickshell", "Animations", "LiquidMath.js"
)


def _run_js(script_body: str):
    if shutil.which("node"):
        wrapper = f"""
const fs = require("fs");
const vm = require("vm");
function loadQmlJs(p) {{
    const src = fs.readFileSync(p, "utf8").replace(/^\\.pragma\\s+library\\s*$/m, "");
    const ctx = {{ Math, Number, String, Boolean, Array, Object, isNaN, isFinite }};
    vm.createContext(ctx);
    vm.runInContext(src, ctx);
    return ctx;
}}
const LiquidMath = loadQmlJs({json.dumps(LIQUID_MATH_JS)});
const result = (function() {{
{script_body}
}})();
process.stdout.write(JSON.stringify(result));
"""
        res = subprocess.run(["node", "-e", wrapper], capture_output=True, text=True, check=True, timeout=10)
        return json.loads(res.stdout)

    if shutil.which("gjs"):
        with open(LIQUID_MATH_JS, "r", encoding="utf-8") as fh:
            lib_src = fh.read().replace(".pragma library", "")
        wrapper = f"""
const LiquidMath = (function() {{
{lib_src}
return {{
    clamp,
    createSpringState,
    resetSpringState,
    stepLiquidSpring,
    buildAnchoredMatrix,
    computePopoutGeometry
}};
}})();
const result = (function() {{
{script_body}
}})();
print(JSON.stringify(result));
"""
        res = subprocess.run(["gjs", "-c", wrapper], capture_output=True, text=True, check=True, timeout=10)
        return json.loads(res.stdout.strip().splitlines()[-1])

    raise unittest.SkipTest("Neither node nor gjs available to execute LiquidMath.js")


class LiquidMathTestCase(unittest.TestCase):
    def test_spring_area_preservation_and_convergence(self):
        out = _run_js("""
            const s = LiquidMath.createSpringState();
            // Impulse diagonally across the bar for 10 frames (16ms each)
            let peakStretchX = 1.0;
            let detAfterImpulse = 1.0;
            for (let i = 0; i < 10; i++) {
                LiquidMath.stepLiquidSpring(s, 1200, 600, 0.016, { deformAmount: 0.08 });
                if (s.dm00 > peakStretchX) peakStretchX = s.dm00;
            }
            detAfterImpulse = s.dm00 * s.dm11 - s.dm01 * s.dm01;
            const activeAfterImpulse = s.active;
            const offDiag = s.dm01;

            // Settle to rest with zero velocity
            let stepsToRest = 0;
            for (let i = 0; i < 240; i++) {
                LiquidMath.stepLiquidSpring(s, 0, 0, 0.016, { deformAmount: 0.08 });
                stepsToRest++;
                if (!s.active) break;
            }
            return {
                peakStretchX,
                detAfterImpulse,
                activeAfterImpulse,
                offDiag,
                settled: !s.active,
                stepsToRest,
                finalState: s
            };
        """)
        self.assertTrue(out["activeAfterImpulse"])
        self.assertGreater(out["peakStretchX"], 1.01)
        self.assertGreater(out["offDiag"], 0.005)
        # Area-preserving tensor: det(M) stays close to 1.0
        self.assertAlmostEqual(out["detAfterImpulse"], 1.0, delta=0.05)
        # Converges cleanly and turns off FrameAnimation
        self.assertTrue(out["settled"])
        self.assertLess(out["stepsToRest"], 180)
        self.assertAlmostEqual(out["finalState"]["dm00"], 1.0, places=5)
        self.assertAlmostEqual(out["finalState"]["dm01"], 0.0, places=5)
        self.assertAlmostEqual(out["finalState"]["dm11"], 1.0, places=5)

    def test_spring_hitch_stability_and_teleport_guard(self):
        out = _run_js("""
            const s = LiquidMath.createSpringState();
            // Teleport speed (> 9000 px/s) should NOT wake the spring
            LiquidMath.stepLiquidSpring(s, 50000, 0, 0.016, { deformAmount: 0.08 });
            const wokeOnTeleport = s.active;

            // Severe frame hitches (100ms, 500ms) under high stiffness must never diverge or NaN
            for (let i = 0; i < 15; i++) {
                LiquidMath.stepLiquidSpring(s, 1800, -900, i % 2 === 0 ? 0.12 : 0.50, {
                    deformAmount: 0.12,
                    stiffness: 850,
                    damping: 20
                });
            }
            return {
                wokeOnTeleport,
                finite: isFinite(s.dm00) && isFinite(s.dm01) && isFinite(s.dm11),
                bounded: Math.abs(s.dm00 - 1.0) <= 1.0 && Math.abs(s.dm01) <= 1.0 && Math.abs(s.dm11 - 1.0) <= 1.0
            };
        """)
        self.assertFalse(out["wokeOnTeleport"])
        self.assertTrue(out["finite"])
        self.assertTrue(out["bounded"])

    def test_anchored_matrix_preserves_pivot(self):
        out = _run_js("""
            const px = 180, py = 0;
            const m = LiquidMath.buildAnchoredMatrix(1.06, 0.02, 0.9434, px, py);
            const outX = m[0] * px + m[1] * py + m[3];
            const outY = m[4] * px + m[5] * py + m[7];
            return { outX, outY, px, py };
        """)
        self.assertAlmostEqual(out["outX"], out["px"], places=6)
        self.assertAlmostEqual(out["outY"], out["py"], places=6)

    def test_popout_geometry_neck_burial_and_static_mask_all_edges(self):
        out = _run_js("""
            const edges = ["top", "bottom", "left", "right"];
            const results = {};
            for (const edge of edges) {
                const g0 = LiquidMath.computePopoutGeometry({
                    edge, span: 1920, depth: 1080, barThickness: 36,
                    openW: 360, openH: 420, alongCenter: 960,
                    prog: 0.0, smoothK: 16, cardRadius: 24, weldToBar: true
                });
                const gMid = LiquidMath.computePopoutGeometry({
                    edge, span: 1920, depth: 1080, barThickness: 36,
                    openW: 360, openH: 420, alongCenter: 960,
                    prog: 0.5, smoothK: 16, cardRadius: 24, weldToBar: true
                });
                const g1 = LiquidMath.computePopoutGeometry({
                    edge, span: 1920, depth: 1080, barThickness: 36,
                    openW: 360, openH: 420, alongCenter: 960,
                    prog: 1.0, smoothK: 16, cardRadius: 24, weldToBar: true
                });
                results[edge] = { g0, gMid, g1 };
            }
            return results;
        """)
        for edge in ("top", "bottom", "left", "right"):
            g0 = out[edge]["g0"]
            gMid = out[edge]["gMid"]
            g1 = out[edge]["g1"]
            self.assertFalse(g0["visible"])
            self.assertTrue(gMid["visible"])
            self.assertTrue(g1["visible"])
            # Burial drains from smoothK (16) at prog=0 down to 0 at prog=1
            self.assertAlmostEqual(g0["burial"], 16.0, places=5)
            self.assertAlmostEqual(g1["burial"], 0.0, places=5)
            # Static Wayland mask rect never changes with prog
            self.assertEqual(
                (g0["maskX"], g0["maskY"], g0["maskW"], g0["maskH"]),
                (g1["maskX"], g1["maskY"], g1["maskW"], g1["maskH"]),
            )
            self.assertEqual(
                (gMid["maskX"], gMid["maskY"], gMid["maskW"], gMid["maskH"]),
                (g1["maskX"], g1["maskY"], g1["maskW"], g1["maskH"]),
            )
        # Top bar flattens top corners and rounds bottom corners
        top_r = out["top"]["g1"]["radii"]
        self.assertEqual((top_r["tl"], top_r["tr"]), (0.0, 0.0))
        self.assertEqual((top_r["bl"], top_r["br"]), (24.0, 24.0))
        # Bottom bar flattens bottom corners and rounds top corners
        bot_r = out["bottom"]["g1"]["radii"]
        self.assertEqual((bot_r["bl"], bot_r["br"]), (0.0, 0.0))
        self.assertEqual((bot_r["tl"], bot_r["tr"]), (24.0, 24.0))
        # Left bar flattens left corners and rounds right corners
        left_r = out["left"]["g1"]["radii"]
        self.assertEqual((left_r["tl"], left_r["bl"]), (0.0, 0.0))
        self.assertEqual((left_r["tr"], left_r["br"]), (24.0, 24.0))
        # Right bar flattens right corners and rounds left corners
        right_r = out["right"]["g1"]["radii"]
        self.assertEqual((right_r["tr"], right_r["br"]), (0.0, 0.0))
        self.assertEqual((right_r["tl"], right_r["bl"]), (24.0, 24.0))

    def test_wall_hug_and_unwelded_mode(self):
        out = _run_js("""
            const hugL = LiquidMath.computePopoutGeometry({
                edge: "top", span: 1920, depth: 1080, barThickness: 36,
                openW: 360, openH: 400, alongCenter: 100,
                prog: 1.0, smoothK: 16, cardRadius: 24, weldToBar: true, allowWallHug: true
            });
            const hugR = LiquidMath.computePopoutGeometry({
                edge: "top", span: 1920, depth: 1080, barThickness: 36,
                openW: 360, openH: 400, alongCenter: 1860,
                prog: 1.0, smoothK: 16, cardRadius: 24, weldToBar: true, allowWallHug: true
            });
            const unwelded = LiquidMath.computePopoutGeometry({
                edge: "top", span: 1920, depth: 1080, barThickness: 36,
                openW: 360, openH: 400, alongCenter: 1860,
                prog: 1.0, smoothK: 16, cardRadius: 20, weldToBar: false, edgeGap: 8
            });
            return { hugL, hugR, unwelded };
        """)
        # Left edge hug snaps flush to x=0 and squares bottom-left corner
        self.assertTrue(out["hugL"]["hugStart"])
        self.assertFalse(out["hugL"]["hugEnd"])
        self.assertAlmostEqual(out["hugL"]["clipX"], 0.0)
        self.assertEqual(out["hugL"]["radii"]["bl"], 0.0)
        self.assertEqual(out["hugL"]["radii"]["br"], 24.0)

        # Right edge hug snaps flush to right wall and squares bottom-right corner
        self.assertTrue(out["hugR"]["hugEnd"])
        self.assertAlmostEqual(out["hugR"]["clipX"] + out["hugR"]["clipW"], 1920.0)
        self.assertEqual(out["hugR"]["radii"]["br"], 0.0)
        self.assertEqual(out["hugR"]["radii"]["bl"], 24.0)

        # Unwelded mode floats off bar with edgeGap and rounds all 4 corners
        uw = out["unwelded"]
        self.assertFalse(uw["hugStart"])
        self.assertFalse(uw["hugEnd"])
        self.assertEqual(uw["neck"], 0.0)
        self.assertEqual(uw["burial"], 0.0)
        self.assertAlmostEqual(uw["clipY"], 44.0)
        self.assertEqual(
            (uw["radii"]["tl"], uw["radii"]["tr"], uw["radii"]["bl"], uw["radii"]["br"]),
            (20.0, 20.0, 20.0, 20.0),
        )

    def test_right_side_icons_bloom_from_exact_icon_center(self):
        out = _run_js("""
            const wifiEarly = LiquidMath.computePopoutGeometry({
                edge: "top", span: 1920, depth: 1080, barThickness: 36,
                openW: 360, openH: 440, alongCenter: 1760, triggerSpan: 44,
                prog: 0.02, smoothK: 16, cardRadius: 24, weldToBar: true, allowWallHug: true
            });
            const wifiOpen = LiquidMath.computePopoutGeometry({
                edge: "top", span: 1920, depth: 1080, barThickness: 36,
                openW: 360, openH: 440, alongCenter: 1760, triggerSpan: 44,
                prog: 1.0, smoothK: 16, cardRadius: 24, weldToBar: true, allowWallHug: true
            });
            return {
                earlyCenterX: wifiEarly.clipX + wifiEarly.clipW * 0.5,
                earlyBr: wifiEarly.radii.br,
                openRight: wifiOpen.clipX + wifiOpen.clipW,
                openBr: wifiOpen.radii.br
            };
        """)
        # At prog=0.02, card blooms directly around the Wi-Fi icon (1760), not stuck at 1920
        self.assertAlmostEqual(out["earlyCenterX"], 1760.0, delta=6.0)
        # Bottom-right corner stays rounded during early bloom, then squares off smoothly at the right wall
        self.assertAlmostEqual(out["earlyBr"], 24.0, places=3)
        self.assertAlmostEqual(out["openRight"], 1920.0, places=3)
        self.assertAlmostEqual(out["openBr"], 0.0, places=3)

    def test_overshoot_continuity_and_spring_blob_anchoring(self):
        out = _run_js("""
            const g1 = LiquidMath.computePopoutGeometry({
                edge: "top", span: 1920, depth: 1080, barThickness: 36,
                openW: 360, openH: 420, alongCenter: 960,
                prog: 1.0, smoothK: 16, cardRadius: 24, weldToBar: true
            });
            const gOver = LiquidMath.computePopoutGeometry({
                edge: "top", span: 1920, depth: 1080, barThickness: 36,
                openW: 360, openH: 420, alongCenter: 960,
                prog: 1.10, smoothK: 16, cardRadius: 24, weldToBar: true
            });
            const gSpring = LiquidMath.computePopoutGeometry({
                edge: "top", span: 1920, depth: 1080, barThickness: 36,
                openW: 360, openH: 420, alongCenter: 960,
                prog: 1.0, smoothK: 16, cardRadius: 24, weldToBar: true,
                springScaleX: 1.06, springScaleY: 0.943
            });
            return { g1, gOver, gSpring };
        """)
        # Width carries a smooth fraction of overshoot above prog=1.0 (no hard clamp kink)
        self.assertGreater(out["gOver"]["clipW"], out["g1"]["clipW"])
        # Symmetric overshoot keeps horizontal center locked
        self.assertAlmostEqual(
            out["gOver"]["clipX"] + out["gOver"]["clipW"] * 0.5,
            out["g1"]["clipX"] + out["g1"]["clipW"] * 0.5,
            places=4,
        )
        # Spring scaling deforms only the SDF blob, keeping clip rect & top weld edge untouched
        self.assertAlmostEqual(out["gSpring"]["clipW"], out["g1"]["clipW"], places=5)
        self.assertAlmostEqual(out["gSpring"]["blobY"], out["g1"]["blobY"], places=5)
        self.assertGreater(out["gSpring"]["blobW"], out["g1"]["blobW"])
        self.assertLess(out["gSpring"]["blobH"], out["g1"]["blobH"])


if __name__ == "__main__":
    unittest.main()
