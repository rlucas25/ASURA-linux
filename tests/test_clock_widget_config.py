import json
import os
import shutil
import subprocess
import unittest

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLOCK_CFG_JS = os.path.join(
    BASE_DIR,
    "Asura-shell",
    "Shell",
    "quickshell",
    "Modules",
    "DesktopWidgets",
    "Widgets",
    "ClockWidgetConfig.js",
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
const ClockConfig = loadQmlJs({json.dumps(CLOCK_CFG_JS)});
const result = (function() {{
{script_body}
}})();
process.stdout.write(JSON.stringify(result));
"""
        res = subprocess.run(["node", "-e", wrapper], capture_output=True, text=True, check=True, timeout=10)
        return json.loads(res.stdout)

    if shutil.which("gjs"):
        with open(CLOCK_CFG_JS, "r", encoding="utf-8") as fh:
            lib_src = fh.read().replace(".pragma library", "")
        wrapper = f"""
const ClockConfig = (function() {{
{lib_src}
return {{
    STYLES,
    ORIENTATIONS,
    DEFAULT_OPTIONS,
    getStyleMeta,
    normalizeClockOptions,
    computeClockBaseSize
}};
}})();
const result = (function() {{
{script_body}
}})();
print(JSON.stringify(result));
"""
        res = subprocess.run(["gjs", "-c", wrapper], capture_output=True, text=True, check=True, timeout=10)
        return json.loads(res.stdout.strip().splitlines()[-1])

    raise unittest.SkipTest("Neither node nor gjs available to execute ClockWidgetConfig.js")


class ClockWidgetConfigTestCase(unittest.TestCase):
    def test_legacy_mode_migration_and_background_default(self) -> None:
        res = _run_js("""
            return {
                minimal: ClockConfig.normalizeClockOptions({}, "minimal", false),
                stacked: ClockConfig.normalizeClockOptions({}, "stacked", true),
                clockDate: ClockConfig.normalizeClockOptions({}, "clock_date", false),
                override: ClockConfig.normalizeClockOptions(
                    { style: "blossom", orientation: "vertical", showDate: true, use24h: true, showBackground: true },
                    "minimal",
                    false
                ),
                invalidFallback: ClockConfig.normalizeClockOptions(
                    { style: "unknown_style", orientation: "diagonal" },
                    "stacked",
                    false
                )
            };
        """)
        self.assertEqual(res["minimal"], {"style": "simple", "orientation": "horizontal", "showDate": False, "use24h": False, "showBackground": False})
        self.assertEqual(res["stacked"], {"style": "simple", "orientation": "vertical", "showDate": False, "use24h": True, "showBackground": False})
        self.assertEqual(res["clockDate"], {"style": "material", "orientation": "horizontal", "showDate": True, "use24h": False, "showBackground": False})
        self.assertEqual(res["override"], {"style": "blossom", "orientation": "vertical", "showDate": True, "use24h": True, "showBackground": True})
        self.assertEqual(res["invalidFallback"], {"style": "simple", "orientation": "vertical", "showDate": False, "use24h": False, "showBackground": False})

    def test_all_32_combinations_produce_valid_bounding_boxes(self) -> None:
        res = _run_js("""
            const allStyles = ClockConfig.STYLES.map(s => s.id);
            const out = { styles: allStyles, sizes: {} };
            for (const st of allStyles) {
                out.sizes[st] = {};
                for (const ori of ["horizontal", "vertical"]) {
                    out.sizes[st][ori] = {
                        noDate: ClockConfig.computeClockBaseSize({ style: st, orientation: ori, showDate: false }),
                        withDate: ClockConfig.computeClockBaseSize({ style: st, orientation: ori, showDate: true })
                    };
                }
            }
            return out;
        """)
        self.assertEqual(
            res["styles"],
            ["simple", "material", "paper", "analog", "blossom", "dotmatrix", "outline", "orbital", "pixelart", "ascii", "cyber"],
        )
        round_styles = {"analog", "blossom", "orbital"}
        for st in res["styles"]:
            h_no = res["sizes"][st]["horizontal"]["noDate"]
            h_dt = res["sizes"][st]["horizontal"]["withDate"]
            v_no = res["sizes"][st]["vertical"]["noDate"]
            v_dt = res["sizes"][st]["vertical"]["withDate"]

            if st in round_styles:
                self.assertEqual(h_no["baseW"], h_no["baseH"], f"{st} round dial without date should be square")
                self.assertEqual(v_no["baseW"], v_no["baseH"], f"{st} round dial without date should be square")
                self.assertGreater(h_dt["baseW"], h_dt["baseH"], f"{st} horizontal with date should be landscape")
                self.assertGreater(v_dt["baseH"], v_dt["baseW"], f"{st} vertical with date should be portrait")
            else:
                self.assertGreater(h_no["baseW"], h_no["baseH"], f"{st} horizontal noDate")
                self.assertGreater(h_dt["baseW"], h_dt["baseH"], f"{st} horizontal withDate")
                self.assertGreater(v_no["baseH"], v_no["baseW"], f"{st} vertical noDate")
                self.assertGreater(v_dt["baseH"], v_dt["baseW"], f"{st} vertical withDate")

            self.assertGreater(
                h_dt["baseW"] * h_dt["baseH"],
                h_no["baseW"] * h_no["baseH"],
                f"{st} horizontal date expands bounding box",
            )
            self.assertGreater(v_dt["baseH"], v_no["baseH"], f"{st} vertical date expands height")


if __name__ == "__main__":
    unittest.main()
