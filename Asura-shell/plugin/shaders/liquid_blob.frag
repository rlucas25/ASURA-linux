#version 440

layout(location = 0) in vec2 v_pixel;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 fillColor;
    vec4 borderColor;
    // x = width, y = height, z = smoothK, w = meltStyle (0 = organic L2.45, 1 = circular L2)
    vec4 surfaceParams;
    // x = borderWidth, y = wallK, z = unused, w = unused
    vec4 borderParams;
    vec4 bar0Rect;
    vec4 bar0Radii;
    vec4 bar1Rect;
    vec4 bar1Radii;
    vec4 bar2Rect;
    vec4 bar2Radii;
    vec4 card0Rect;
    vec4 card0Radii;
    // (inv00, inv01, inv10, inv11)
    vec4 card0InvDeform;
    // (pivotX, pivotY, minEig, hasDeform)
    vec4 card0Pivot;
    vec4 card1Rect;
    vec4 card1Radii;
    vec4 card1InvDeform;
    vec4 card1Pivot;
    vec4 wall0Rect;
    vec4 wall1Rect;
    vec4 wall2Rect;
};

// Per-corner rounded box SDF (radii: x=TR, y=BR, z=BL, w=TL)
float sdRoundedBox4(vec2 p, vec2 halfSize, vec4 radii) {
    vec2 rPair = (p.x > 0.0) ? radii.xy : radii.wz;
    float r = (p.y > 0.0) ? rPair.y : rPair.x;
    r = clamp(r, 0.0, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

float sminLiquid(float a, float b, float k, float mode) {
    if (k <= 0.001) return min(a, b);
    vec2 u = max(vec2(k - a, k - b), vec2(0.0));
    float p = mix(2.45, 2.0, step(0.5, mode));
    float d = pow(pow(u.x, p) + pow(u.y, p), 1.0 / p);
    return max(k, min(a, b)) - d;
}

float evalRect(vec2 p, vec4 rect, vec4 radii) {
    if (rect.z <= 0.5 || rect.w <= 0.5)
        return 1e5;
    vec2 halfSize = rect.zw * 0.5;
    vec2 center = rect.xy + halfSize;
    return sdRoundedBox4(p - center, halfSize, radii);
}

float evalDeformedRect(vec2 p, vec4 rect, vec4 radii, vec4 invDef, vec4 piv) {
    if (rect.z <= 0.5 || rect.w <= 0.5)
        return 1e5;
    vec2 q = p;
    float scaleFix = 1.0;
    if (piv.w > 0.5) {
        vec2 rel = p - piv.xy;
        q = piv.xy + vec2(
            invDef.x * rel.x + invDef.y * rel.y,
            invDef.z * rel.x + invDef.w * rel.y
        );
        scaleFix = max(0.5, piv.z);
    }
    vec2 halfSize = rect.zw * 0.5;
    vec2 center = rect.xy + halfSize;
    return sdRoundedBox4(q - center, halfSize, radii) * scaleFix;
}

void main() {
    vec2 pixel = v_pixel;
    float k = max(0.0, surfaceParams.z);
    float mode = surfaceParams.w;
    float kWall = (borderParams.y > 0.001) ? min(k, borderParams.y) : k;

    float dBar = min(
        evalRect(pixel, bar0Rect, bar0Radii),
        min(
            evalRect(pixel, bar1Rect, bar1Radii),
            evalRect(pixel, bar2Rect, bar2Radii)
        )
    );
    float dCard0 = evalDeformedRect(pixel, card0Rect, card0Radii, card0InvDeform, card0Pivot);
    float dCard1 = evalDeformedRect(pixel, card1Rect, card1Radii, card1InvDeform, card1Pivot);
    float dWall = min(
        evalRect(pixel, wall0Rect, vec4(0.0)),
        min(
            evalRect(pixel, wall1Rect, vec4(0.0)),
            evalRect(pixel, wall2Rect, vec4(0.0))
        )
    );

    float d = min(min(dBar, dCard0), min(dCard1, dWall));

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

    float fw = clamp(fwidth(d) * 0.65, 0.35, 1.5);
    float alpha = 1.0 - smoothstep(-fw, fw, d);
    if (alpha <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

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
