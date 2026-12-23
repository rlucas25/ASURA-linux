import json
import os
import shutil
import subprocess
import unittest

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LAUNCHER_MATH_JS = os.path.join(
    BASE_DIR, "Asura-shell", "Shell", "quickshell", "Modules", "Launcher", "LauncherMath.js"
)
LAUNCHER_VARIANTS_JS = os.path.join(
    BASE_DIR, "Asura-shell", "Shell", "quickshell", "Modules", "Launcher", "LauncherVariants.js"
)


def _run_js(script_body: str):
    if shutil.which("gjs"):
        with open(LAUNCHER_MATH_JS, "r", encoding="utf-8") as fh:
            lib_src = fh.read().replace(".pragma library", "")
        with open(LAUNCHER_VARIANTS_JS, "r", encoding="utf-8") as fh:
            var_src = fh.read().replace(".pragma library", "")
        wrapper = f"""
const LauncherMath = (function() {{
{lib_src}
return {{
    normalizeLauncherPosition,
    isEdgePosition,
    resolveLauncherTarget,
    computeDockMorphRect
}};
}})();
const LauncherVariants = (function() {{
{var_src}
return {{
    STANDARD_WIDTH,
    VARIANTS,
    normalizeLauncherMode,
    getVariant
}};
}})();
const result = (function() {{
{script_body}
}})();
print(JSON.stringify(result));
"""
        res = subprocess.run(["gjs", "-c", wrapper], capture_output=True, text=True, check=True, timeout=10)
        return json.loads(res.stdout.strip().splitlines()[-1])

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
const LauncherMath = loadQmlJs({json.dumps(LAUNCHER_MATH_JS)});
const LauncherVariants = loadQmlJs({json.dumps(LAUNCHER_VARIANTS_JS)});
const result = (function() {{
{script_body}
}})();
process.stdout.write(JSON.stringify(result));
"""
        res = subprocess.run(["node", "-e", wrapper], capture_output=True, text=True, check=True, timeout=10)
        return json.loads(res.stdout)

    raise RuntimeError("Neither gjs nor node available to run LauncherMath.js tests")


class LauncherIntegrationTestCase(unittest.TestCase):
    def test_position_normalization_defaults_to_bottom(self) -> None:
        res = _run_js("""
            return {
                empty: LauncherMath.normalizeLauncherPosition(""),
                undef: LauncherMath.normalizeLauncherPosition(undefined),
                def: LauncherMath.normalizeLauncherPosition("default"),
                bar: LauncherMath.normalizeLauncherPosition("bar"),
                bottom: LauncherMath.normalizeLauncherPosition("bottom"),
                top: LauncherMath.normalizeLauncherPosition("top"),
                left: LauncherMath.normalizeLauncherPosition("left"),
                right: LauncherMath.normalizeLauncherPosition("right"),
                center: LauncherMath.normalizeLauncherPosition("center"),
                centralizado: LauncherMath.normalizeLauncherPosition("centralizado"),
                zen: LauncherMath.normalizeLauncherPosition("zen"),
                zenMode: LauncherMath.normalizeLauncherPosition("zen mode")
            };
        """)
        self.assertEqual(res["empty"], "bottom")
        self.assertEqual(res["undef"], "bottom")
        self.assertEqual(res["def"], "bottom")
        self.assertEqual(res["bar"], "bottom")
        self.assertEqual(res["bottom"], "bottom")
        self.assertEqual(res["top"], "top")
        self.assertEqual(res["left"], "left")
        self.assertEqual(res["right"], "right")
        self.assertEqual(res["center"], "center")
        self.assertEqual(res["centralizado"], "center")
        self.assertEqual(res["zen"], "center")
        self.assertEqual(res["zenMode"], "center")

    def test_variant_registry_and_orthogonal_modes(self) -> None:
        res = _run_js("""
            return {
                stdW: LauncherVariants.STANDARD_WIDTH,
                count: LauncherVariants.VARIANTS.length,
                defNorm: LauncherVariants.normalizeLauncherMode(""),
                zenNorm: LauncherVariants.normalizeLauncherMode("zen mode"),
                unknownNorm: LauncherVariants.normalizeLauncherMode("future_unknown"),
                defVar: LauncherVariants.getVariant("default"),
                zenVar: LauncherVariants.getVariant("zen")
            };
        """)
        self.assertEqual(res["stdW"], 470)
        self.assertGreaterEqual(res["count"], 2)
        self.assertEqual(res["defNorm"], "default")
        self.assertEqual(res["zenNorm"], "zen")
        self.assertEqual(res["unknownNorm"], "default")
        self.assertEqual(res["defVar"]["coverComponent"], "")
        self.assertEqual(res["defVar"]["preferredWidth"], 470)
        self.assertFalse(res["defVar"]["hideDefaultListWhenIdle"])
        self.assertEqual(res["zenVar"]["coverComponent"], "Variants/ZenCover.qml")
        self.assertEqual(res["zenVar"]["preferredWidth"], 470)
        self.assertTrue(res["zenVar"]["hideDefaultListWhenIdle"])

    def test_heterogeneous_multimonitor_resolution_no_conflicts(self) -> None:
        res = _run_js("""
            // Scenario 1: Bar=top, Dock=bottom (primary monitor only), Launcher=bottom
            const mon1_dock = LauncherMath.resolveLauncherTarget({
                launcherPosition: "bottom",
                barPosition: "top",
                dockPosition: "bottom",
                dockVisibleOnScreen: true
            });
            const mon2_nodock = LauncherMath.resolveLauncherTarget({
                launcherPosition: "bottom",
                barPosition: "top",
                dockPosition: "bottom",
                dockVisibleOnScreen: false
            });

            // Scenario 2: Bar=bottom, Dock=bottom (primary only), Launcher=bottom
            const mon1_both = LauncherMath.resolveLauncherTarget({
                launcherPosition: "bottom",
                barPosition: "bottom",
                dockPosition: "bottom",
                dockVisibleOnScreen: true
            });
            const mon2_barOnly = LauncherMath.resolveLauncherTarget({
                launcherPosition: "bottom",
                barPosition: "bottom",
                dockPosition: "bottom",
                dockVisibleOnScreen: false
            });

            // Scenario 3: Bar=top, Dock=bottom, Launcher=top -> Bar integration
            const top_bar = LauncherMath.resolveLauncherTarget({
                launcherPosition: "top",
                barPosition: "top",
                dockPosition: "bottom",
                dockVisibleOnScreen: true
            });

            // Scenario 4: Bar auto-hidden on launcher edge -> falls back to standalone edge without revealing Bar
            const top_bar_hidden = LauncherMath.resolveLauncherTarget({
                launcherPosition: "top",
                barPosition: "top",
                dockPosition: "bottom",
                dockVisibleOnScreen: true,
                barVisibleOnScreen: false
            });

            // Scenario 5: Center & Zen ignore bar/dock
            const center = LauncherMath.resolveLauncherTarget({
                launcherPosition: "center",
                barPosition: "top",
                dockPosition: "bottom",
                dockVisibleOnScreen: true
            });
            const zen = LauncherMath.resolveLauncherTarget({
                launcherPosition: "zen mode",
                barPosition: "top",
                dockPosition: "bottom",
                dockVisibleOnScreen: true
            });

            return { mon1_dock, mon2_nodock, mon1_both, mon2_barOnly, top_bar, top_bar_hidden, center, zen };
        """)

        # Monitor 1 transforms Dock; Monitor 2 falls back cleanly to standalone bottom edge
        self.assertEqual(res["mon1_dock"]["host"], "dock")
        self.assertTrue(res["mon1_dock"]["searchAtBottom"])
        self.assertFalse(res["mon1_dock"]["weldedToBar"])

        self.assertEqual(res["mon2_nodock"]["host"], "standalone")
        self.assertEqual(res["mon2_nodock"]["edge"], "bottom")
        self.assertTrue(res["mon2_nodock"]["searchAtBottom"])

        # Same-edge Bar+Dock on Mon1 -> Dock (weldedToBar); Mon2 without Dock -> Bar
        self.assertEqual(res["mon1_both"]["host"], "dock")
        self.assertTrue(res["mon1_both"]["weldedToBar"])
        self.assertEqual(res["mon2_barOnly"]["host"], "bar")
        self.assertTrue(res["mon2_barOnly"]["weldedToBar"])

        # Top launcher with top bar -> Bar integration
        self.assertEqual(res["top_bar"]["host"], "bar")
        self.assertEqual(res["top_bar"]["edge"], "top")

        self.assertEqual(res["top_bar_hidden"]["host"], "standalone")
        self.assertEqual(res["top_bar_hidden"]["edge"], "top")
        self.assertFalse(res["top_bar_hidden"]["weldedToBar"])

        # Center & legacy zen alias both resolve to center host (mode is orthogonal)
        self.assertEqual(res["center"]["host"], "center")
        self.assertEqual(res["zen"]["host"], "center")

    def test_dock_morph_rect_continuity_all_four_edges(self) -> None:
        res = _run_js("""
            const edges = [
                { edge: "bottom", dockX: 760, dockY: 1016, dockW: 400, dockH: 64, barOffset: 0 },
                { edge: "bottom", dockX: 760, dockY: 980,  dockW: 400, dockH: 64, barOffset: 36 },
                { edge: "top",    dockX: 760, dockY: 0,    dockW: 400, dockH: 64, barOffset: 0 },
                { edge: "left",   dockX: 0,   dockY: 340,  dockW: 64,  dockH: 400, barOffset: 0 },
                { edge: "right",  dockX: 1856, dockY: 340, dockW: 64,  dockH: 400, barOffset: 0 }
            ];
            return edges.map(e => ({
                edge: e.edge,
                barOffset: e.barOffset,
                start: LauncherMath.computeDockMorphRect(Object.assign({ monW: 1920, monH: 1080, launcherW: 484, launcherH: 420, progress: 0.0 }, e)),
                mid:   LauncherMath.computeDockMorphRect(Object.assign({ monW: 1920, monH: 1080, launcherW: 484, launcherH: 420, progress: 0.5 }, e)),
                end:   LauncherMath.computeDockMorphRect(Object.assign({ monW: 1920, monH: 1080, launcherW: 484, launcherH: 420, progress: 1.0 }, e)),
                over:  LauncherMath.computeDockMorphRect(Object.assign({ monW: 1920, monH: 1080, launcherW: 484, launcherH: 420, progress: 1.04 }, e))
            }));
        """)
        for row in res:
            edge = row["edge"]
            bo = row["barOffset"]
            st, mid, en, ov = row["start"], row["mid"], row["end"], row["over"]
            # At progress=1.0, must stay flush to anchor edge (with barOffset)
            if edge == "bottom":
                self.assertAlmostEqual(st["y"] + st["height"], 1080 - bo, places=3)
                self.assertAlmostEqual(en["y"] + en["height"], 1080 - bo, places=3)
                self.assertAlmostEqual(ov["y"] + ov["height"], 1080 - bo, places=3)
                self.assertGreater(mid["height"], st["height"])
                self.assertLess(mid["height"], en["height"])
            elif edge == "top":
                self.assertAlmostEqual(st["y"], bo, places=3)
                self.assertAlmostEqual(en["y"], bo, places=3)
                self.assertAlmostEqual(ov["y"], bo, places=3)
            elif edge == "left":
                self.assertAlmostEqual(st["x"], bo, places=3)
                self.assertAlmostEqual(en["x"], bo, places=3)
                self.assertAlmostEqual(ov["x"], bo, places=3)
            elif edge == "right":
                self.assertAlmostEqual(st["x"] + st["width"], 1920 - bo, places=3)
                self.assertAlmostEqual(en["x"] + en["width"], 1920 - bo, places=3)
                self.assertAlmostEqual(ov["x"] + ov["width"], 1920 - bo, places=3)


if __name__ == "__main__":
    unittest.main()
