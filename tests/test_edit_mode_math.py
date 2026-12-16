import json
import os
import subprocess
import unittest

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WIDGETS_DIR = os.path.join(BASE_DIR, "Asura-shell", "Shell", "quickshell", "Modules", "DesktopWidgets")
EDIT_MATH_JS = os.path.join(WIDGETS_DIR, "EditModeMath.js")
SNAP_MATH_JS = os.path.join(WIDGETS_DIR, "WidgetSnapMath.js")


def _run_js(script_body: str):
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
const EditMath = loadQmlJs({json.dumps(EDIT_MATH_JS)});
const SnapMath = loadQmlJs({json.dumps(SNAP_MATH_JS)});
const result = (function() {{
{script_body}
}})();
process.stdout.write(JSON.stringify(result));
"""
    res = subprocess.run(["node", "-e", wrapper], capture_output=True, text=True, check=True, timeout=10)
    return json.loads(res.stdout)


class EditModeMathTestCase(unittest.TestCase):
    def test_viewport_and_progress_transform_stay_within_usable_area(self):
        out = _run_js("""
            const vp = EditMath.viewportGeometry({
                screenWidth: 1920,
                screenHeight: 1080,
                insetTop: 36,
                insetBottom: 82,
                insetLeft: 0,
                insetRight: 0
            });
            const c0 = EditMath.cardRect(vp, 0, 1920, 1080);
            const c1 = EditMath.cardRect(vp, 1, 1920, 1080);
            const ptCanvas = { x: 960, y: 540 };
            const ptScreen = EditMath.screenPointFromCanvas(vp, 1, ptCanvas.x, ptCanvas.y);
            const ptBack = EditMath.canvasPointFromScreen(vp, 1, ptScreen.x, ptScreen.y);
            return { vp, c0, c1, ptCanvas, ptBack };
        """)
        vp = out["vp"]
        c0 = out["c0"]
        c1 = out["c1"]
        # At progress 0 -> full screen identity
        self.assertAlmostEqual(c0["x"], 0.0)
        self.assertAlmostEqual(c0["y"], 0.0)
        self.assertAlmostEqual(c0["width"], 1920.0)
        self.assertAlmostEqual(c0["height"], 1080.0)
        # At progress 1 -> strictly inside usableArea with clearance for top toolbar + bottom inspector/tray
        self.assertGreater(vp["scale"], 0.5)
        self.assertLessEqual(vp["scale"], 0.80)
        self.assertGreaterEqual(c1["y"], 36 + 46)
        self.assertLessEqual(c1["y"] + c1["height"], 1080 - 82 - 150)
        # Round-trip canvas <-> screen coordinates exact
        self.assertAlmostEqual(out["ptBack"]["x"], 960.0, places=5)
        self.assertAlmostEqual(out["ptBack"]["y"], 540.0, places=5)

    def test_escape_ladder_precedence_and_undo_stack_cap(self):
        out = _run_js("""
            const esc = [
                EditMath.resolveEscape({ menuOpen: true, gestureInFlight: true, selectionCount: 1 }),
                EditMath.resolveEscape({ menuOpen: false, gestureInFlight: true, selectionCount: 1 }),
                EditMath.resolveEscape({ menuOpen: false, gestureInFlight: false, selectionCount: 1 }),
                EditMath.resolveEscape({ menuOpen: false, gestureInFlight: false, selectionCount: 0 })
            ];
            let stack = [];
            for (let i = 0; i < 60; i++) {
                stack = EditMath.undoPush(stack, i);
            }
            const popped = EditMath.undoPop(stack);
            return { esc, cappedLen: stack.length, firstKept: stack[0], poppedEntry: popped.entry, afterPopLen: popped.stack.length };
        """)
        self.assertEqual(out["esc"], ["closeMenu", "cancelGesture", "clearSelection", "exit"])
        self.assertEqual(out["cappedLen"], 50)
        self.assertEqual(out["firstKept"], 10)
        self.assertEqual(out["poppedEntry"], 59)
        self.assertEqual(out["afterPopLen"], 49)

    def test_snap_math_magnetic_hysteresis_rotation_and_ctrl_bypass(self):
        out = _run_js("""
            const metrics = {
                safeMargin: 24,
                elementGap: 14,
                barPosition: "top",
                barExtent: 40,
                dockEnabled: true,
                dockPosition: "bottom",
                dockExtent: 82
            };
            // Near horizontal screen center (960) and top bar edge + gap (54) -> snaps to both
            const s1 = SnapMath.computeSnapPosition(966, 108, 120, 50, 1920, 1080, metrics, [], 12, true, null);
            // Hysteresis: moving 15px away from 960 stays locked while prevLock is held
            const s2 = SnapMath.computeSnapPosition(975, 108, 120, 50, 1920, 1080, metrics, [], 12, true, s1.lock);
            // Ctrl bypass (snapEnabled = false) -> returns raw unclamped-to-guide position with zero guides
            const s3 = SnapMath.computeSnapPosition(966, 108, 120, 50, 1920, 1080, metrics, [], 12, false, s1.lock);
            // Angle snap stops & bypass
            const a15 = SnapMath.snapAngle(13.5, 4.5, true);
            const aFree = SnapMath.snapAngle(13.5, 4.5, false);
            return { s1, s2, s3, a15, aFree };
        """)
        self.assertAlmostEqual(out["s1"]["cx"], 960.0)
        self.assertAlmostEqual(out["s1"]["cy"], 104.0)  # barExtent(40) + gap(14) + halfH(50)
        self.assertEqual(out["s1"]["vGuides"][0]["kind"], "center")
        self.assertEqual(out["s1"]["hGuides"][0]["kind"], "bar")
        # Hysteresis holds lock at +15px (< exitThresh 19px)
        self.assertAlmostEqual(out["s2"]["cx"], 960.0)
        # Ctrl bypass releases snap completely
        self.assertAlmostEqual(out["s3"]["cx"], 966.0)
        self.assertEqual(out["s3"]["vGuides"], [])
        self.assertEqual(out["s3"]["hGuides"], [])
        # Angle magnetic stop vs free
        self.assertEqual(out["a15"]["angle"], 15)
        self.assertTrue(out["a15"]["snapped"])
        self.assertEqual(out["aFree"]["angle"], 14)
        self.assertFalse(out["aFree"]["snapped"])

    def test_nearest_edge_transform_rect_and_extended_escape_ladder(self):
        out = _run_js("""
            const card169 = { x: 240, y: 120, width: 1440, height: 810 };
            const cardUltra = { x: 180, y: 140, width: 2560, height: 800 };
            const edges169 = {
                top: EditMath.nearestEdge(card169, 960, 160),
                bottom: EditMath.nearestEdge(card169, 960, 890),
                left: EditMath.nearestEdge(card169, 280, 525),
                right: EditMath.nearestEdge(card169, 1650, 525),
                outsideLeft: EditMath.nearestEdge(card169, 40, 525),
                outsideBottom: EditMath.nearestEdge(card169, 960, 1060)
            };
            const edgesUltra = {
                left: EditMath.nearestEdge(cardUltra, 260, 540),
                right: EditMath.nearestEdge(cardUltra, 2680, 540),
                top: EditMath.nearestEdge(cardUltra, 1460, 170),
                bottom: EditMath.nearestEdge(cardUltra, 1460, 910)
            };
            const vp = EditMath.viewportGeometry({ screenWidth: 1920, screenHeight: 1080 });
            const barRect = { x: 0, y: 0, width: 1920, height: 36 };
            const dockRect = { x: 700, y: 1000, width: 520, height: 70 };
            const barAt0 = EditMath.transformRect(vp, 0, barRect);
            const barAt1 = EditMath.transformRect(vp, 1, barRect);
            const dockAt1 = EditMath.transformRect(vp, 1, dockRect);
            const escExt = [
                EditMath.resolveEscape({ popoverOpen: true, gestureInFlight: true, hasItemSelection: true, focusTarget: "bar" }),
                EditMath.resolveEscape({ popoverOpen: false, gestureInFlight: true, hasItemSelection: true, focusTarget: "bar" }),
                EditMath.resolveEscape({ popoverOpen: false, gestureInFlight: false, hasItemSelection: true, focusTarget: "bar" }),
                EditMath.resolveEscape({ popoverOpen: false, gestureInFlight: false, hasItemSelection: false, focusTarget: "bar" }),
                EditMath.resolveEscape({ popoverOpen: false, gestureInFlight: false, hasItemSelection: false, focusTarget: "dock" }),
                EditMath.resolveEscape({ popoverOpen: false, gestureInFlight: false, hasItemSelection: false, focusTarget: "desktop" })
            ];
            return { edges169, edgesUltra, vp, barAt0, barAt1, dockAt1, escExt };
        """)
        self.assertEqual(out["edges169"], {
            "top": "top",
            "bottom": "bottom",
            "left": "left",
            "right": "right",
            "outsideLeft": "left",
            "outsideBottom": "bottom",
        })
        self.assertEqual(out["edgesUltra"], {
            "left": "left",
            "right": "right",
            "top": "top",
            "bottom": "bottom",
        })
        # transformRect identity at progress 0 and scaled match at progress 1
        self.assertAlmostEqual(out["barAt0"]["x"], 0.0)
        self.assertAlmostEqual(out["barAt0"]["width"], 1920.0)
        self.assertAlmostEqual(out["barAt0"]["height"], 36.0)
        vp = out["vp"]
        self.assertAlmostEqual(out["barAt1"]["x"], vp["x"], places=4)
        self.assertAlmostEqual(out["barAt1"]["y"], vp["y"], places=4)
        self.assertAlmostEqual(out["barAt1"]["width"], 1920.0 * vp["scale"], places=4)
        self.assertAlmostEqual(out["barAt1"]["height"], 36.0 * vp["scale"], places=4)
        self.assertAlmostEqual(out["dockAt1"]["x"], 700.0 * vp["scale"] + vp["x"], places=4)
        self.assertAlmostEqual(out["dockAt1"]["y"], 1000.0 * vp["scale"] + vp["y"], places=4)
        self.assertEqual(out["escExt"], [
            "closeMenu",
            "cancelGesture",
            "clearSelection",
            "clearFocusTarget",
            "clearFocusTarget",
            "exit",
        ])

    def test_bar_zone_and_dock_insert_precision(self):
        out = _run_js("""
            const zones = {
                left: {
                    start: 12,
                    end: 320,
                    listLen: 2,
                    items: [
                        { start: 12, end: 120, zoneIndex: 0 },
                        { start: 140, end: 320, zoneIndex: 1 }
                    ]
                },
                center: {
                    start: 860,
                    end: 1060,
                    listLen: 1,
                    items: [
                        { start: 860, end: 1060, zoneIndex: 0 }
                    ]
                },
                right: {
                    start: 1580,
                    end: 1908,
                    listLen: 2,
                    items: [
                        { start: 1580, end: 1720, zoneIndex: 0 },
                        { start: 1740, end: 1908, zoneIndex: 1 }
                    ]
                }
            };
            const leftOfCenter = EditMath.resolveBarZoneAndIndex(zones, 830, 1920);
            const rightOfCenter = EditMath.resolveBarZoneAndIndex(zones, 1090, 1920);
            const betweenLeft = EditMath.resolveBarZoneAndIndex(zones, 130, 1920);
            const beforeFirstLeft = EditMath.resolveBarZoneAndIndex(zones, 20, 1920);
            const afterLastRight = EditMath.resolveBarZoneAndIndex(zones, 1900, 1920);

            const dockStart = EditMath.resolveDockInsertIndex(3, 0, 56, 8, 10);
            const dockMid = EditMath.resolveDockInsertIndex(3, 0, 56, 8, 70);
            const dockEnd = EditMath.resolveDockInsertIndex(3, 0, 56, 8, 220);
            return { leftOfCenter, rightOfCenter, betweenLeft, beforeFirstLeft, afterLastRight, dockStart, dockMid, dockEnd };
        """)
        # Dropping on the LEFT side of Center capsule inserts at index 0 (left), NOT right!
        self.assertEqual(out["leftOfCenter"]["zone"], "center")
        self.assertEqual(out["leftOfCenter"]["index"], 0)
        self.assertLess(out["leftOfCenter"]["indicator"], 860)
        # Dropping on the RIGHT side of Center capsule inserts at index 1 (right)
        self.assertEqual(out["rightOfCenter"]["zone"], "center")
        self.assertEqual(out["rightOfCenter"]["index"], 1)
        self.assertGreater(out["rightOfCenter"]["indicator"], 1060)
        # Between two applets in Left zone -> index 1
        self.assertEqual(out["betweenLeft"]["zone"], "left")
        self.assertEqual(out["betweenLeft"]["index"], 1)
        # Before first applet in Left -> index 0
        self.assertEqual(out["beforeFirstLeft"]["zone"], "left")
        self.assertEqual(out["beforeFirstLeft"]["index"], 0)
        # After last applet in Right -> index 2
        self.assertEqual(out["afterLastRight"]["zone"], "right")
        self.assertEqual(out["afterLastRight"]["index"], 2)
        # Dock exact insertion indices: 0, 1, 3
        self.assertEqual(out["dockStart"]["index"], 0)
        self.assertEqual(out["dockMid"]["index"], 1)
        self.assertEqual(out["dockEnd"]["index"], 3)


if __name__ == "__main__":
    unittest.main()

