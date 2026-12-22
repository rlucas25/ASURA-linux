#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 fillColor;
    vec4 trackColor;
    vec4 highlightColor;
    // x = width, y = height, z = radius, w = progress [0..1]
    vec4 params0;
    // x = timeSec, y = liquidActivity [0..1], z = unused, w = unused
    vec4 params1;
};

float sdRoundedBox(vec2 p, vec2 center, vec2 halfSize, float r) {
    float cr = min(r, min(halfSize.x, halfSize.y));
    vec2 d = abs(p - center) - halfSize + vec2(cr);
    return min(max(d.x, d.y), 0.0) + length(max(d, vec2(0.0))) - cr;
}

void main() {
    vec2 size = max(params0.xy, vec2(1.0));
    vec2 pixel = qt_TexCoord0 * size;
    float radius = max(0.0, params0.z);
    float prog = clamp(params0.w, 0.0, 1.0);
    float t = params1.x;
    float activity = clamp(params1.y, 0.0, 1.0);

    // Outer rounded card SDF with adaptive HiDPI antialiasing
    float dOuter = sdRoundedBox(pixel, size * 0.5, size * 0.5, radius);
    float fwOuter = clamp(fwidth(dOuter) * 0.65, 0.35, 1.5);
    float outerAlpha = 1.0 - smoothstep(-fwOuter, fwOuter, dOuter);
    if (outerAlpha <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float nx = clamp(pixel.x / size.x, 0.0, 1.0);
    float ny = clamp(pixel.y / size.y, 0.0, 1.0);

    // Taper meniscus wave smoothly near 0% and 100%
    float edgeFade = smoothstep(0.0, 0.06, prog) * smoothstep(1.0, 0.95, prog);
    float fillX = max(size.x * 0.04, size.x * prog);

    // Subtle capillary curvature where liquid meets top & bottom glass walls
    float wallCurve = (1.0 - 4.0 * ny * (1.0 - ny)) * 2.2;

    // Dual-harmonic smooth liquid meniscus (front primary + back depth layer)
    float wFront = sin(ny * 4.4 - t * 2.15) * 3.6 + sin(ny * 8.2 + t * 1.45) * 1.35;
    float wBack  = sin(ny * 3.8 + t * 1.60 + 1.35) * 4.2 + sin(ny * 7.0 - t * 1.05) * 1.55;

    float frontX = fillX + (wFront + wallCurve) * edgeFade * activity;
    float backX  = fillX + (5.5 + wBack + wallCurve * 0.7) * edgeFade * activity;

    float dFront = pixel.x - frontX;
    float dBack  = pixel.x - backX;

    float fwFront = clamp(fwidth(dFront) * 0.75, 0.45, 1.5);
    float fwBack  = clamp(fwidth(dBack) * 0.75, 0.45, 1.5);

    float maskFront = 1.0 - smoothstep(-fwFront, fwFront, dFront);
    float maskBack  = 1.0 - smoothstep(-fwBack, fwBack, dBack);

    // Vertical liquid depth sheen (lighter near top edge, richer near bottom)
    vec3 liquidRgb = mix(
        mix(fillColor.rgb, highlightColor.rgb, 0.08),
        fillColor.rgb * 0.92,
        ny
    );

    // Silk caustic internal flow (always alive during charging, even at 96%–100%)
    if (activity > 0.001) {
        float c1 = sin(nx * 10.5 - t * 2.3 + sin(ny * 4.2 + t * 0.95) * 1.15);
        float c2 = sin(nx * 16.0 - t * 3.1 - ny * 4.8 + cos(nx * 4.2 - t * 0.75) * 0.85);
        float caustic = pow(clamp(0.5 + 0.28 * c1 + 0.22 * c2, 0.0, 1.0), 2.3);
        liquidRgb = mix(liquidRgb, highlightColor.rgb, caustic * 0.17 * activity);

        // Specular surface-tension rim hugging the front meniscus curve
        float rim = exp(-abs(dFront) * 0.55) * edgeFade * activity * maskFront;
        liquidRgb = mix(liquidRgb, highlightColor.rgb, rim * 0.42);
    }

    // Subtle glass top highlight along the inner top edge
    float topSheen = (1.0 - smoothstep(0.0, 3.0, pixel.y)) * 0.12;
    liquidRgb = mix(liquidRgb, highlightColor.rgb, topSheen);

    // Composite premultiplied layers: track -> translucent back wave -> front liquid
    vec3 outRgb = trackColor.rgb * trackColor.a;
    float outA = trackColor.a;

    float backA = maskBack * 0.34 * activity * edgeFade;
    if (backA > 0.001) {
        vec3 backCol = mix(fillColor.rgb, highlightColor.rgb, 0.14);
        outRgb = backCol * backA + outRgb * (1.0 - backA);
        outA = backA + outA * (1.0 - backA);
    }

    float frontA = maskFront * fillColor.a;
    outRgb = liquidRgb * frontA + outRgb * (1.0 - frontA);
    outA = frontA + outA * (1.0 - frontA);

    float finalMask = outerAlpha * qt_Opacity;
    fragColor = vec4(outRgb * finalMask, outA * finalMask);
}
