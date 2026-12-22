#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 fillColor;
    vec4 borderColor;
    // x = width, y = height, z = smoothK, w = meltMode (0.0 = organic squircle, 1.0 = circular arc)
    vec4 surfaceParams;
    // x = borderWidth, y = wallSmoothK (clamped to barThickness - 2), z = unused, w = unused
    vec4 borderParams;
    vec4 bar0Rect;
    vec4 bar0Radii; // (topRight, bottomRight, bottomLeft, topLeft)
    vec4 bar1Rect;
    vec4 bar1Radii;
    vec4 bar2Rect;
    vec4 bar2Radii;
    vec4 card0Rect;
    vec4 card0Radii;
    vec4 card1Rect;
    vec4 card1Radii;
    vec4 wall0Rect;
    vec4 wall1Rect;
    vec4 wall2Rect;
};

float sdRoundedBox4(vec2 p, vec2 center, vec2 halfSize, vec4 r) {
    vec2 q = p - center;
    r.xy = (q.x > 0.0) ? r.xy : r.wz;
    r.x  = (q.y > 0.0) ? r.y : r.x;
    vec2 d = abs(q) - halfSize + r.x;
    return min(max(d.x, d.y), 0.0) + length(max(d, vec2(0.0))) - r.x;
}

float evalRect(vec2 p, vec4 rect, vec4 radii) {
    if (rect.z <= 0.5 || rect.w <= 0.5)
        return 1e5;
    vec2 halfSize = rect.zw * 0.5;
    vec2 center = rect.xy + halfSize;
    float maxR = min(halfSize.x, halfSize.y);
    vec4 r = min(radii, vec4(maxR));
    return sdRoundedBox4(p, center, halfSize, r);
}

// Strictly k-bounded smooth-min so burial=(1-prog)*k drains fillet to exact zero.
// mode > 0.5: true circular arc (p = 2.0, Ryoku style).
// mode <= 0.5: organic liquid superellipse fillet (p = 2.45, Asura organic style).
float sminLiquid(float a, float b, float k, float mode) {
    if (k <= 0.001 || max(a, b) >= k)
        return min(a, b);
    vec2 u = max(vec2(k) - vec2(a, b), vec2(0.0));
    if (u.x <= 0.0 && u.y <= 0.0)
        return min(a, b);
    if (mode > 0.5) {
        return max(k, min(a, b)) - length(u);
    }
    const float p = 2.45;
    float norm = pow(pow(u.x, p) + pow(u.y, p), 1.0 / p);
    return max(k, min(a, b)) - norm;
}

void main() {
    vec2 pixel = qt_TexCoord0 * surfaceParams.xy;
    float k = max(0.0, surfaceParams.z);
    float mode = surfaceParams.w;
    float kWall = max(0.0, borderParams.y);

    // Phase 1: evaluate individual SDF groups (with gap-clamped inter-segment liquid neck for bar mode morphing)
    float dBar0 = evalRect(pixel, bar0Rect, bar0Radii);
    float dBar1 = evalRect(pixel, bar1Rect, bar1Radii);
    float dBar2 = evalRect(pixel, bar2Rect, bar2Radii);
    float dBar = min(dBar0, min(dBar1, dBar2));
    if (k > 0.001) {
        if (dBar0 < 1e4 && dBar1 < 1e4) {
            float gap01 = max(
                max(bar1Rect.x - (bar0Rect.x + bar0Rect.z), bar0Rect.x - (bar1Rect.x + bar1Rect.z)),
                max(bar1Rect.y - (bar0Rect.y + bar0Rect.w), bar0Rect.y - (bar1Rect.y + bar1Rect.w))
            );
            float k01 = min(k, max(0.0, gap01) * 1.65);
            if (k01 > 0.001)
                dBar = min(dBar, sminLiquid(dBar0, dBar1, k01, mode));
        }
        if (dBar1 < 1e4 && dBar2 < 1e4) {
            float gap12 = max(
                max(bar2Rect.x - (bar1Rect.x + bar1Rect.z), bar1Rect.x - (bar2Rect.x + bar2Rect.z)),
                max(bar2Rect.y - (bar1Rect.y + bar1Rect.w), bar1Rect.y - (bar2Rect.y + bar2Rect.w))
            );
            float k12 = min(k, max(0.0, gap12) * 1.65);
            if (k12 > 0.001)
                dBar = min(dBar, sminLiquid(dBar1, dBar2, k12, mode));
        }
        if (dBar0 < 1e4 && dBar2 < 1e4) {
            float gap02 = max(
                max(bar2Rect.x - (bar0Rect.x + bar0Rect.z), bar0Rect.x - (bar2Rect.x + bar2Rect.z)),
                max(bar2Rect.y - (bar0Rect.y + bar0Rect.w), bar0Rect.y - (bar2Rect.y + bar2Rect.w))
            );
            float k02 = min(k, max(0.0, gap02) * 1.65);
            if (k02 > 0.001)
                dBar = min(dBar, sminLiquid(dBar0, dBar2, k02, mode));
        }
    }
    float dCard0 = evalRect(pixel, card0Rect, card0Radii);
    float dCard1 = evalRect(pixel, card1Rect, card1Radii);
    float dWall = min(
        evalRect(pixel, wall0Rect, vec4(0.0)),
        min(
            evalRect(pixel, wall1Rect, vec4(0.0)),
            evalRect(pixel, wall2Rect, vec4(0.0))
        )
    );

    // Phase 2: hard-min baseline
    float d = min(min(dBar, dCard0), min(dCard1, dWall));

    // Phase 3: pair-wise smin (Ryoku style) — avoids double-bloating at triple junctions
    if (dCard0 < 1e4) {
        d = min(d, sminLiquid(dBar, dCard0, k, mode));
        if (dWall < 1e4)
            d = min(d, sminLiquid(dCard0, dWall, kWall, mode));
    }
    if (dCard1 < 1e4) {
        d = min(d, sminLiquid(dBar, dCard1, k, mode));
        if (dWall < 1e4)
            d = min(d, sminLiquid(dCard1, dWall, kWall, mode));
    }
    if (dWall < 1e4) {
        d = min(d, sminLiquid(dBar, dWall, kWall, mode));
    }

    // Adaptive HiDPI antialiasing via screen-space SDF derivative
    float fw = clamp(fwidth(d) * 0.65, 0.35, 1.5);
    float alpha = 1.0 - smoothstep(-fw, fw, d);

    // Optional continuous silhouette rim outline following the merged organic SDF
    vec3 bodyRgb = fillColor.rgb;
    float bodyA = fillColor.a * alpha;
    float bw = borderParams.x;
    if (bw > 0.01 && borderColor.a > 0.001) {
        float rim = smoothstep(-bw - fw, -bw + fw, d);
        float rimStrength = borderColor.a * rim;
        bodyRgb = mix(bodyRgb, borderColor.rgb, rimStrength);
        bodyA = max(bodyA, rimStrength * alpha);
    }

    float outAlpha = bodyA * qt_Opacity;
    fragColor = vec4(bodyRgb * outAlpha, outAlpha);
}
