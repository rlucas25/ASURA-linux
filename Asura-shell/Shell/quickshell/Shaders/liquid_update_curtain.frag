#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 bgColor;
    vec4 accentPrimary;
    vec4 accentSecondary;
    vec4 accentTertiary;
    vec4 statusColor;
    // x = width, y = height, z = curtainProgress [0..1], w = timeSec
    vec4 params0;
    // x = flowDir (+1 flood down, -1 drain up), y = statusMix [0..1], z = reduceMotion [0..1], w = unused
    vec4 params1;
};

void main() {
    vec2 uv = qt_TexCoord0;
    float prog = clamp(params0.z, 0.0, 1.0);
    float t = params0.w;
    float flowDir = params1.x;
    float statusMix = clamp(params1.y, 0.0, 1.0);
    float reduceMotion = clamp(params1.z, 0.0, 1.0);

    if (prog <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    // Active accent blends smoothly toward success/error color when completing or on error
    vec3 pri = mix(accentPrimary.rgb, statusColor.rgb, statusMix);
    vec3 sec = mix(accentSecondary.rgb, statusColor.rgb, statusMix * 0.55);
    vec3 ter = accentTertiary.rgb;

    // 1. Reduce-motion clean crossfade fallback
    float maskAlpha = 1.0;
    float rimGlow = 0.0;
    float crestSpec = 0.0;

    if (reduceMotion > 0.5) {
        maskAlpha = smoothstep(0.0, 1.0, prog);
    } else {
        // Taper wave amplitude cleanly at 0% and 100%
        float edgeFade = smoothstep(0.0, 0.14, prog) * smoothstep(1.0, 0.86, prog);
        float x = uv.x;

        // Multi-harmonic organic wave front + subtle capillary wall curvature
        float w1 = sin(x * 6.2831853 * 1.35 + t * 2.1 * flowDir) * 0.028;
        float w2 = sin(x * 6.2831853 * 2.75 - t * 3.1 * flowDir + 1.2) * 0.013;
        float w3 = cos(x * 6.2831853 * 4.40 + t * 1.7) * 0.006;
        float capillary = pow(abs(x - 0.5) * 2.0, 2.4) * 0.024 * flowDir;

        float waveOffset = (w1 + w2 + w3 + capillary) * edgeFade;

        // Map progress [0..1] across [-0.08 .. 1.08] so the entire wave enters & exits cleanly
        float frontY = mix(-0.08, 1.08, prog) + waveOffset;

        // Signed distance to the liquid front (negative = inside liquid)
        // Entering (flowDir >= 0): fills from top (uv.y <= frontY)
        // Exiting  (flowDir <  0): drains upward (uv.y <= frontY as prog -> 0)
        float dist = uv.y - frontY;
        float aa = max(0.002, fwidth(dist) * 1.25);
        maskAlpha = 1.0 - smoothstep(-aa, aa, dist);

        // Luminous meniscus band just inside the advancing/receding liquid edge
        float insideEdge = smoothstep(-0.09, -0.002, dist) * maskAlpha;
        rimGlow = insideEdge * edgeFade;
        crestSpec = exp(-abs(dist) / 0.0075) * edgeFade;
    }

    if (maskAlpha <= 0.001 && crestSpec <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    // 2. Calm ASURA living liquid caustics inside the veil
    float aspect = max(0.5, params0.x / max(1.0, params0.y));
    vec2 centered = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);

    // Slow drifting tonal blooms (primary, secondary, tertiary)
    vec2 p1 = vec2(sin(t * 0.35) * 0.28, cos(t * 0.27) * 0.16);
    vec2 p2 = vec2(cos(t * 0.29 + 2.1) * 0.36, sin(t * 0.31 + 1.4) * 0.22);
    vec2 p3 = vec2(sin(t * 0.23 + 4.0) * 0.30, cos(t * 0.38 + 0.7) * 0.24);

    float g1 = exp(-dot(centered - p1, centered - p1) * 3.2);
    float g2 = exp(-dot(centered - p2, centered - p2) * 2.6);
    float g3 = exp(-dot(centered - p3, centered - p3) * 3.0);

    // Subtle silk liquid ripple bands
    float silk = 0.5 + 0.5 * sin(centered.x * 5.2 + sin(centered.y * 4.4 - t * 0.6) * 1.3 + t * 0.45);
    float centerFocus = exp(-dot(centered, centered) * 2.2);

    vec3 col = bgColor.rgb;
    col = mix(col, pri, g1 * 0.16 + centerFocus * 0.07);
    col = mix(col, sec, g2 * 0.13);
    col = mix(col, ter, g3 * 0.10);
    col += pri * (silk * 0.025 * (0.4 + 0.6 * centerFocus));

    // Add meniscus glow & specular edge highlight
    col = mix(col, pri, rimGlow * 0.34);
    col += mix(pri, vec3(1.0), 0.55) * (crestSpec * 0.48);

    // Subtle vignette for crisp center focus
    float vig = smoothstep(1.35, 0.25, length(centered));
    col *= mix(0.84, 1.0, vig);

    float finalAlpha = clamp(max(maskAlpha, crestSpec * 0.55), 0.0, 1.0) * bgColor.a * qt_Opacity;
    fragColor = vec4(col * finalAlpha, finalAlpha);
}
