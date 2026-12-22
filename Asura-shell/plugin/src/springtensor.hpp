#pragma once

#include <algorithm>
#include <cmath>

namespace asura::liquid {

// Area-preserving 2x2 symmetric underdamped spring tensor (Caelestia BlobRect / Ryoku style).
// Runs in substeps <= 8ms with implicit damping so hitches never diverge.
struct SpringTensor {
    float dm00 = 1.0f;
    float dm01 = 0.0f;
    float dm11 = 1.0f;
    float vel00 = 0.0f;
    float vel01 = 0.0f;
    float vel11 = 0.0f;
    bool active = false;

    void reset() {
        dm00 = 1.0f;
        dm01 = 0.0f;
        dm11 = 1.0f;
        vel00 = 0.0f;
        vel01 = 0.0f;
        vel11 = 0.0f;
        active = false;
    }

    bool step(float velX, float velY, float dt,
              float deformAmount = 0.06f,
              float stiffness = 280.0f,
              float damping = 18.0f) {
        if (deformAmount <= 0.0005f || !std::isfinite(dt) || dt <= 0.0001f) {
            return active;
        }

        const float maxStretch = std::clamp(deformAmount * 1.85f, 0.02f, 0.22f);
        const float stretchScale = deformAmount * 0.00072f;
        constexpr float speedThreshold = 14.0f;
        constexpr float jumpSpeedCap = 9000.0f;

        const float clampedDt = std::min(dt, 0.1f);
        float vx = std::isfinite(velX) ? velX : 0.0f;
        float vy = std::isfinite(velY) ? velY : 0.0f;
        float speed = std::sqrt(vx * vx + vy * vy);

        if (speed > jumpSpeedCap) {
            vx = 0.0f;
            vy = 0.0f;
            speed = 0.0f;
        }

        if (!active) {
            if (speed < speedThreshold)
                return false;
            active = true;
        }

        float target00 = 1.0f;
        float target01 = 0.0f;
        float target11 = 1.0f;

        if (speed >= speedThreshold) {
            const float targetStretch = 1.0f + std::min(speed * stretchScale, maxStretch);
            const float targetCompress = 1.0f / targetStretch;
            const float cosA = vx / speed;
            const float sinA = vy / speed;
            const float cos2 = cosA * cosA;
            const float sin2 = sinA * sinA;
            const float cs = cosA * sinA;

            target00 = targetStretch * cos2 + targetCompress * sin2;
            target01 = (targetStretch - targetCompress) * cs;
            target11 = targetStretch * sin2 + targetCompress * cos2;
        }

        const int steps = std::max(1, static_cast<int>(std::ceil(clampedDt / 0.008f)));
        const float h = clampedDt / static_cast<float>(steps);
        const float invDamp = 1.0f / (1.0f + damping * h);

        for (int i = 0; i < steps; ++i) {
            vel00 = (vel00 - stiffness * (dm00 - target00) * h) * invDamp;
            dm00 += vel00 * h;

            vel01 = (vel01 - stiffness * (dm01 - target01) * h) * invDamp;
            dm01 += vel01 * h;

            vel11 = (vel11 - stiffness * (dm11 - target11) * h) * invDamp;
            dm11 += vel11 * h;
        }

        if (!std::isfinite(dm00) || !std::isfinite(dm01) || !std::isfinite(dm11) ||
            std::abs(dm00 - 1.0f) > 1.0f || std::abs(dm01) > 1.0f || std::abs(dm11 - 1.0f) > 1.0f) {
            reset();
            return false;
        }

        constexpr float eps = 0.0012f;
        constexpr float velEps = 0.012f;
        if (speed < speedThreshold &&
            std::abs(dm00 - 1.0f) < eps &&
            std::abs(dm01) < eps &&
            std::abs(dm11 - 1.0f) < eps &&
            std::abs(vel00) < velEps &&
            std::abs(vel01) < velEps &&
            std::abs(vel11) < velEps) {
            reset();
            return false;
        }

        return active;
    }

    // Writes inverse 2x2 matrix into invOut[4] = {inv00, inv01, inv10, inv11} and returns min eigenvalue
    float computeInverse(float invOut[4]) const {
        if (!active) {
            invOut[0] = 1.0f;
            invOut[1] = 0.0f;
            invOut[2] = 0.0f;
            invOut[3] = 1.0f;
            return 1.0f;
        }
        const float det = dm00 * dm11 - dm01 * dm01;
        if (det <= 0.1f || !std::isfinite(det)) {
            invOut[0] = 1.0f;
            invOut[1] = 0.0f;
            invOut[2] = 0.0f;
            invOut[3] = 1.0f;
            return 1.0f;
        }
        const float invDet = 1.0f / det;
        invOut[0] = dm11 * invDet;
        invOut[1] = -dm01 * invDet;
        invOut[2] = -dm01 * invDet;
        invOut[3] = dm00 * invDet;

        const float trace = dm00 + dm11;
        const float disc = std::sqrt(std::max(0.0f, (dm00 - dm11) * (dm00 - dm11) + 4.0f * dm01 * dm01));
        const float minEig = 0.5f * (trace - disc);
        return std::clamp(minEig, 0.5f, 1.0f);
    }
};

} // namespace asura::liquid
