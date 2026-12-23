import json
import pathlib
import shutil
import subprocess
import unittest


REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
WIDGETS_DIR = REPO_ROOT / "Asura-shell/Shell/quickshell/Modules/DesktopWidgets/Widgets"


def _run_js(script: str) -> dict:
    node = shutil.which("node")
    gjs = shutil.which("gjs")
    sys_src = (WIDGETS_DIR / "SystemMonitorWidgetConfig.js").read_text(encoding="utf-8").replace(".pragma library", "")
    bat_src = (WIDGETS_DIR / "BatteryWidgetConfig.js").read_text(encoding="utf-8").replace(".pragma library", "")
    tsk_src = (WIDGETS_DIR / "TasksWidgetConfig.js").read_text(encoding="utf-8").replace(".pragma library", "")

    harness = f"""
const Sys = (function() {{ {sys_src} return {{ STYLES, ORIENTATIONS, DEFAULT_OPTIONS, normalizeSysMonOptions, computeSysMonBaseSize }}; }})();
const Bat = (function() {{ {bat_src} return {{ STYLES, ORIENTATIONS, DEFAULT_OPTIONS, normalizeBatteryOptions, normalizeBatteryPct, computeBatteryBaseSize }}; }})();
const Tsk = (function() {{ {tsk_src} return {{ STYLES, DEFAULT_OPTIONS, normalizeTasksOptions, computeTasksBaseSize }}; }})();
const __out = (function() {{ {script} }})();
"""
    if node:
        res = subprocess.run([node, "-e", harness + "\nconsole.log(JSON.stringify(__out));"], capture_output=True, text=True, check=True)
        return json.loads(res.stdout.strip())
    if gjs:
        res = subprocess.run([gjs, "-c", harness + "\nprint(JSON.stringify(__out));"], capture_output=True, text=True, check=True)
        return json.loads(res.stdout.strip())
    raise unittest.SkipTest("Neither node nor gjs available")


class NewDesktopWidgetsTestCase(unittest.TestCase):
    def test_sysmon_styles_and_metric_fallback(self):
        out = _run_js("""
            const boxes = [];
            for (const st of Sys.STYLES) {
                for (const ori of Sys.ORIENTATIONS) {
                    const sz = Sys.computeSysMonBaseSize({ style: st.id, orientation: ori.id });
                    boxes.push({ id: st.id, ori: ori.id, w: sz.baseW, h: sz.baseH });
                }
            }
            const allOff = Sys.normalizeSysMonOptions({ showCpu: false, showRam: false, showGpu: false, showTemp: false });
            return { count: Sys.STYLES.length, boxes, allOff };
        """)
        self.assertEqual(out["count"], 6)
        self.assertEqual(len(out["boxes"]), 12)
        for b in out["boxes"]:
            self.assertGreater(b["w"], 100)
            self.assertGreater(b["h"], 60)
        # Disabling all 4 metrics safely keeps CPU enabled
        self.assertTrue(out["allOff"]["showCpu"])

    def test_battery_styles_and_bluetooth_pct_normalization(self):
        out = _run_js("""
            const boxes = [];
            for (const st of Bat.STYLES) {
                for (const ori of Bat.ORIENTATIONS) {
                    const sz = Bat.computeBatteryBaseSize({ style: st.id, orientation: ori.id, showBluetooth: true, showDetails: true });
                    boxes.push({ id: st.id, ori: ori.id, w: sz.baseW, h: sz.baseH });
                }
            }
            return {
                count: Bat.STYLES.length,
                boxes,
                p09: Bat.normalizeBatteryPct(0.9),
                p10: Bat.normalizeBatteryPct(1.0),
                p85: Bat.normalizeBatteryPct(85),
                pNeg: Bat.normalizeBatteryPct(-1)
            };
        """)
        self.assertEqual(out["count"], 6)
        self.assertEqual(len(out["boxes"]), 12)
        self.assertEqual(out["p09"], 90)
        self.assertEqual(out["p10"], 100)
        self.assertEqual(out["p85"], 85)
        self.assertEqual(out["pNeg"], -1)

    def test_tasks_styles_and_max_items(self):
        out = _run_js("""
            const boxes = [];
            for (const st of Tsk.STYLES) {
                for (const lim of [3, 5, 8]) {
                    const sz = Tsk.computeTasksBaseSize({ style: st.id, maxItems: lim });
                    boxes.push({ id: st.id, lim, w: sz.baseW, h: sz.baseH });
                }
            }
            const badLim = Tsk.normalizeTasksOptions({ maxItems: 99, style: "unknown" });
            return { count: Tsk.STYLES.length, boxes, badLim };
        """)
        self.assertEqual(out["count"], 5)
        self.assertEqual(len(out["boxes"]), 15)
        self.assertEqual(out["badLim"]["maxItems"], 5)
        self.assertEqual(out["badLim"]["style"], "checklist")


if __name__ == "__main__":
    unittest.main()
