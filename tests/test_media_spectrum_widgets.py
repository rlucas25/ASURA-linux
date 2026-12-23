import json
import pathlib
import shutil
import subprocess
import unittest


REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
WIDGETS_DIR = REPO_ROOT / "Asura-shell/Shell/quickshell/Modules/DesktopWidgets/Widgets"
MEDIA_CFG_JS = WIDGETS_DIR / "MediaWidgetConfig.js"
SPEC_CFG_JS = WIDGETS_DIR / "SpectrumWidgetConfig.js"


def _run_js(script: str) -> dict:
    node = shutil.which("node")
    gjs = shutil.which("gjs")
    media_src = MEDIA_CFG_JS.read_text(encoding="utf-8").replace(".pragma library", "")
    spec_src = SPEC_CFG_JS.read_text(encoding="utf-8").replace(".pragma library", "")

    harness = f"""
const Media = (function() {{
{media_src}
return {{ STYLES, ORIENTATIONS, DEFAULT_OPTIONS, getStyleMeta, normalizeMediaOptions, computeMediaBaseSize }};
}})();
const Spec = (function() {{
{spec_src}
return {{ STYLES, ORIENTATIONS, DEFAULT_OPTIONS, getStyleMeta, normalizeSpectrumOptions, computeSpectrumBaseSize, srcIndex, easeLevel, resample, syntheticBands }};
}})();
const __out = (function() {{
{script}
}})();
"""
    if node:
        res = subprocess.run(
            [node, "-e", harness + "\nconsole.log(JSON.stringify(__out));"],
            capture_output=True, text=True, check=True
        )
        return json.loads(res.stdout.strip())
    if gjs:
        res = subprocess.run(
            [gjs, "-c", harness + "\nprint(JSON.stringify(__out));"],
            capture_output=True, text=True, check=True
        )
        return json.loads(res.stdout.strip())
    raise unittest.SkipTest("Neither node nor gjs available")


class MediaAndSpectrumWidgetsTestCase(unittest.TestCase):
    def test_media_styles_and_bounding_boxes(self):
        out = _run_js("""
            const boxes = [];
            for (const st of Media.STYLES) {
                for (const ori of Media.ORIENTATIONS) {
                    for (const ctrls of [false, true]) {
                        for (const prog of [false, true]) {
                            const norm = Media.normalizeMediaOptions({ style: st.id, orientation: ori.id, showControls: ctrls, showProgress: prog });
                            const sz = Media.computeMediaBaseSize(norm);
                            boxes.push({ id: st.id, ori: ori.id, w: sz.baseW, h: sz.baseH, bg: norm.showBackground });
                        }
                    }
                }
            }
            const fallback = Media.normalizeMediaOptions({ style: "invalid_style", orientation: "diagonal" });
            return { count: Media.STYLES.length, boxes, fallback };
        """)
        self.assertEqual(out["count"], 7)
        self.assertEqual(len(out["boxes"]), 56)
        for b in out["boxes"]:
            self.assertGreater(b["w"], 120)
            self.assertGreater(b["h"], 60)
            self.assertFalse(b["bg"])
        self.assertEqual(out["fallback"]["style"], "material")
        self.assertEqual(out["fallback"]["orientation"], "horizontal")

    def test_spectrum_styles_and_ryoku_math(self):
        out = _run_js("""
            const boxes = [];
            for (const st of Spec.STYLES) {
                for (const ori of Spec.ORIENTATIONS) {
                    const norm = Spec.normalizeSpectrumOptions({ style: st.id, orientation: ori.id });
                    const sz = Spec.computeSpectrumBaseSize(norm);
                    boxes.push({ id: st.id, ori: ori.id, w: sz.baseW, h: sz.baseH, bg: norm.showBackground });
                }
            }
            const mirroredCenter = Spec.srcIndex(14, 28, true);
            const mirroredEdge = Spec.srcIndex(0, 28, true);
            const attackStep = Spec.easeLevel(0.0, 1.0, 0.016, 0.032, 0.16);
            const decayStep = Spec.easeLevel(1.0, 0.0, 0.016, 0.032, 0.16);
            const resampled = Spec.resample([0, 0.5, 1.0], 7);
            const synth = Spec.syntheticBands(24, 1.2, true);
            const edgeBottom = Spec.normalizeSpectrumOptions({ style: "bars", edge: "bottom", orientation: "vertical" });
            const edgeRight = Spec.normalizeSpectrumOptions({ style: "wave", edge: "right", orientation: "horizontal" });
            const radialEdge = Spec.normalizeSpectrumOptions({ style: "radial", edge: "bottom" });
            const defSpec = Spec.normalizeSpectrumOptions({});
            return { count: Spec.STYLES.length, boxes, mirroredCenter, mirroredEdge, attackStep, decayStep, resampled, synth, edgeBottom, edgeRight, radialEdge, defSpec };
        """)
        self.assertEqual(out["count"], 9)
        self.assertEqual(len(out["boxes"]), 18)
        for b in out["boxes"]:
            self.assertGreater(b["w"], 80)
            self.assertGreater(b["h"], 80)
            self.assertFalse(b["bg"])
        # Edge docking forces matching orientation and clears for radial
        self.assertEqual(out["edgeBottom"]["edge"], "bottom")
        self.assertEqual(out["edgeBottom"]["orientation"], "horizontal")
        self.assertEqual(out["edgeRight"]["edge"], "right")
        self.assertEqual(out["edgeRight"]["orientation"], "vertical")
        self.assertEqual(out["radialEdge"]["edge"], "none")
        # Default options: no peak caps, auto-hide enabled
        self.assertFalse(out["defSpec"]["peakCaps"])
        self.assertTrue(out["defSpec"]["hideWhenIdle"])
        # Mirror folds index 14 (center of 28) to bass index 0, and edge 0 to treble 14
        self.assertEqual(out["mirroredCenter"], 0)
        self.assertEqual(out["mirroredEdge"], 14)
        # Attack snaps faster than decay falls
        self.assertGreater(out["attackStep"], 1.0 - out["decayStep"])
        self.assertEqual(len(out["resampled"]), 7)
        self.assertAlmostEqual(out["resampled"][0], 0.0, places=4)
        self.assertAlmostEqual(out["resampled"][6], 1.0, places=4)
        self.assertEqual(len(out["synth"]), 24)
        self.assertTrue(all(0.05 <= v <= 1.0 for v in out["synth"]))


if __name__ == "__main__":
    unittest.main()
