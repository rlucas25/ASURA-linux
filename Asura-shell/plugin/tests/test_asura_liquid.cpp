#include <cmath>
#include <iostream>

#include "popoutlayout.hpp"
#include "springtensor.hpp"

using namespace asura::liquid;

static int fail(const char* msg) {
    std::cerr << "FAIL: " << msg << "\n";
    return 1;
}

int main() {
    // 1. Test SpringTensor area preservation, teleport guard & rest convergence
    SpringTensor s;
    s.step(50000.0f, 0.0f, 0.016f, 0.08f);
    if (s.active) return fail("Spring woke on teleport speed");

    for (int i = 0; i < 10; ++i) {
        s.step(1200.0f, 500.0f, 0.016f, 0.08f);
    }
    if (!s.active) return fail("Spring did not activate on real impulse");
    const float det = s.dm00 * s.dm11 - s.dm01 * s.dm01;
    if (std::abs(det - 1.0f) > 0.06f) return fail("Spring determinant drifted from area preservation");

    float inv[4];
    const float minEig = s.computeInverse(inv);
    if (minEig < 0.5f || minEig > 1.0f) return fail("Invalid minEig");
    const float prod00 = s.dm00 * inv[0] + s.dm01 * inv[2];
    if (std::abs(prod00 - 1.0f) > 1e-3f) return fail("Inverse tensor mismatch");

    for (int i = 0; i < 240; ++i) {
        if (!s.step(0.0f, 0.0f, 0.016f, 0.08f)) break;
    }
    if (s.active) return fail("Spring failed to converge to rest");

    // 2. Test AsuraPopoutLayout parity with LiquidMath.js
    AsuraPopoutLayout layout;
    layout.setEdge(QStringLiteral("top"));
    layout.setSpan(1920.0);
    layout.setDepth(1080.0);
    layout.setBarThickness(36.0);
    layout.setOpenW(360.0);
    layout.setOpenH(420.0);
    layout.setAlongCenter(1760.0);
    layout.setTriggerSpan(44.0);
    layout.setSmoothK(16.0);
    layout.setCardRadius(24.0);
    layout.setWeldToBar(true);
    layout.setAllowWallHug(true);
    layout.setProg(0.0);
    if (layout.visible()) return fail("Layout should not be visible at prog=0");

    layout.setProg(0.02);
    const qreal earlyCenter = layout.clipRect().x() + layout.clipRect().width() * 0.5;
    if (std::abs(earlyCenter - 1760.0) > 6.0) return fail("Early bloom not centered on Wi-Fi icon");

    layout.setProg(1.0);
    if (!layout.visible()) return fail("Layout should be visible at prog=1");
    if (!layout.hugEnd()) return fail("Expected hugEnd on right-edge icon");
    if (std::abs(layout.clipRect().right() - 1920.0) > 0.5) return fail("Expected wall-hugged right edge at 1920");
    if (layout.radii().y() > 0.01f) return fail("Expected squared bottom-right corner on wall-hug");

    // Overshoot continuity check
    const qreal wAt1 = layout.clipRect().width();
    layout.setProg(1.10);
    if (layout.clipRect().width() <= wAt1) return fail("Expected smooth width overshoot above prog=1.0");

    std::cout << "ALL C++ ASURA.LIQUID TESTS PASSED\n";
    return 0;
}
