#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 fillColor;
    vec4 borderColor;
    vec4 accentColor;
    // x = width, y = height, z = slabRadius, w = kMeniscus
    vec4 params0;
    // x = barOriginX, y = barOriginY, z = dirX, w = dirY
    vec4 frameOriginDir;
    // x = slabCenterV, y = slabHalfAlong, z = slabHalfOut, w = liquidFlex [0..1]
    vec4 slabParams;
    // x = collarHeight, y = rippleAmp, z = filamentSplit [0..1], w = waveTime
    vec4 poolParams;
    // x = accentGlow [0..1], y = borderWidth, z = recoilLife [0..1], w = recoilDist
    vec4 fxParams;
};

float sdRoundedBox(vec2 p, vec2 center, vec2 halfSize, float r) {
    float cr = min(r, min(halfSize.x, halfSize.y));
    vec2 d = abs(p - center) - halfSize + vec2(cr);
    return min(max(d.x, d.y), 0.0) + length(max(d, vec2(0.0))) - cr;
}

// C1-continuous organic polynomial smooth minimum (L2.35)
float sminOrganic(float a, float b, float k) {
    if (k <= 0.001) return min(a, b);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - pow(h, 2.35) * k * (0.5 / 2.35);
}

void main() {
    vec2 size = max(params0.xy, vec2(1.0));
    vec2 pixel = qt_TexCoord0 * size;

    // Canonical bar-aligned frame:
    // vOut = 0 is the bar's inner liquid surface (> 0 open screen, < 0 submerged behind bar)
    // uAlong = signed coordinate parallel to the bar centered on emergence axis
    vec2 rel = pixel - frameOriginDir.xy;
    vec2 outDir = frameOriginDir.zw;
    vec2 alongDir = vec2(-outDir.y, outDir.x);
    float vOut = dot(rel, outDir);
    float uAlong = dot(rel, alongDir);

    // Strict submersion clip right at the bar's inner lip (zero overdraw onto the bar)
    float emergeClip = smoothstep(-1.5, 1.0, vOut);
    if (emergeClip <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float slabRadius = max(0.0, params0.z);
    float kMeniscus = max(0.0, params0.w);

    float slabCenterV = slabParams.x;
    float halfAlong = max(1.0, slabParams.y);
    float halfOut = max(1.0, slabParams.z);
    float flex = clamp(slabParams.w, 0.0, 1.0);

    float collarHeight = max(0.0, poolParams.x);
    float rippleAmp = max(0.0, poolParams.y);
    float filamentSplit = clamp(poolParams.z, 0.0, 1.0);
    float waveTime = poolParams.w;

    float accentGlow = clamp(fxParams.x, 0.0, 1.0);
    float borderW = max(0.5, fxParams.y);
    float recoilLife = clamp(fxParams.z, 0.0, 1.0);
    float recoilDist = max(0.0, fxParams.w);

    // 1. Emerging semi-liquid slab SDF with viscoelastic edge undulation
    float dSlab = sdRoundedBox(
        vec2(uAlong, vOut),
        vec2(0.0, slabCenterV),
        vec2(halfAlong, halfOut),
        slabRadius
    );

    if (flex > 0.001) {
        float localU = uAlong / halfAlong;
        float localV = (vOut - slabCenterV) / halfOut;

        // Hydrodynamic leading-edge bow while pushing out of the liquid
        float leadWeight = smoothstep(-0.15, 1.0, localV);
        float centerArc = max(0.0, 1.0 - localU * localU);
        float bow = centerArc * 15.0 * leadWeight * flex * (1.0 - filamentSplit * 0.6);

        // Viscoelastic damped ripple along the trailing edge after breaking free
        float trailWeight = smoothstep(0.30, -1.0, localV);
        float uContain = smoothstep(1.18, 0.72, abs(localU));
        float trailWave = (
            sin(uAlong * 0.0165 + waveTime * 10.2) * 0.62 +
            cos(uAlong * 0.0285 - waveTime * 7.6) * 0.38
        ) * 14.5 * trailWeight * uContain * flex;

        // Gentle side-wall fluid undulation so the whole object reads as semi-liquid
        float sideWeight = smoothstep(0.42, 1.0, abs(localU)) * smoothstep(1.15, 0.74, abs(localV));
        float sideWave = sin(vOut * 0.023 - waveTime * 8.4 + sign(uAlong) * 0.65) * 6.5 * sideWeight * flex;

        dSlab -= (bow + trailWave + sideWave);
    }

    // 2. Liquid bar surface collar & traveling surface ripples
    float poolPresence = clamp((collarHeight + rippleAmp * 1.8 + kMeniscus * 0.32) / 12.0, 0.0, 1.0);
    float d = dSlab;

    if (poolPresence > 0.001) {
        float alongNorm = uAlong / max(halfAlong * 1.06, 1.0);
        float collar = exp(-alongNorm * alongNorm * 1.10) * collarHeight;

        float absU = abs(uAlong);
        float rippleEnv = exp(-absU / max(halfAlong * 1.18, 1.0));
        float ripple = sin(absU * 0.024 - waveTime * 9.2) * rippleAmp * rippleEnv;

        float poolSpan = halfAlong * 1.58;
        float spanMask = smoothstep(poolSpan, poolSpan * 0.72, absU);
        float surfaceH = max(0.0, collar + ripple) * spanMask;

        float poolTop = mix(-36.0, surfaceH, spanMask * poolPresence);
        float dPool = vOut - poolTop;

        // Broad clinging meniscus curtain splitting into 3 asymmetric organic filaments
        float l1 = exp(-pow((uAlong + halfAlong * 0.16) / (halfAlong * 0.27), 2.0));
        float l2 = exp(-pow((uAlong - halfAlong * 0.31) / (halfAlong * 0.22), 2.0)) * 0.90;
        float l3 = exp(-pow((uAlong + halfAlong * 0.58) / (halfAlong * 0.16), 2.0)) * 0.70;
        float filamentField = clamp(l1 + l2 + l3, 0.0, 1.10);

        float curtainMask = smoothstep(halfAlong * 1.24, halfAlong * 0.84, absU);
        float kLocal = kMeniscus * mix(curtainMask, filamentField, filamentSplit);

        d = sminOrganic(dSlab, dPool, kLocal);
    }

    // 3. Two asymmetric elongated recoil droplets snapping back into the bar
    if (recoilLife > 0.005) {
        vec2 p1 = vec2(uAlong + halfAlong * 0.16, vOut - recoilDist);
        p1 *= vec2(1.22, 0.74);
        float dDrop1 = length(p1) - (13.0 * recoilLife);

        vec2 p2 = vec2(uAlong - halfAlong * 0.31, vOut - recoilDist * 0.76);
        p2 *= vec2(1.26, 0.76);
        float dDrop2 = length(p2) - (9.5 * recoilLife);

        float dDrops = min(dDrop1, dDrop2);
        d = sminOrganic(d, dDrops, 26.0 * recoilLife);
    }

    float fw = clamp(fwidth(d) * 0.65, 0.35, 1.5);
    float fillMask = 1.0 - smoothstep(-fw, fw, d);
    if (fillMask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    // 4. Semi-liquid internal caustic sheen & surface-tension rim lighting
    vec3 bodyRgb = fillColor.rgb;

    if (flex > 0.001 || accentGlow > 0.001) {
        float nu = uAlong / max(halfAlong, 1.0);
        float nv = (vOut - slabCenterV) / max(halfOut, 1.0);

        // Soft silk liquid flow draining through the semi-liquid object (calms to 0 at handoff)
        float c1 = sin(nu * 4.8 + sin(nv * 3.4 - waveTime * 3.8) * 1.15);
        float c2 = cos(nv * 5.6 - waveTime * 4.6 + nu * 2.4);
        float caustic = pow(clamp(0.5 + 0.28 * c1 + 0.22 * c2, 0.0, 1.0), 2.4);
        bodyRgb = mix(bodyRgb, accentColor.rgb, caustic * 0.15 * flex);

        // Directional liquid depth sheen along emergence axis
        float sheen = smoothstep(-1.05, 0.85, -nv) * 0.07 * flex;
        bodyRgb = mix(bodyRgb, accentColor.rgb, sheen);

        // Inner surface-tension glow strongest near the curved liquid perimeter & meniscus
        float neckFocus = 0.55 + 0.45 * smoothstep(slabCenterV, 0.0, vOut);
        float innerGlow = exp(-max(-d, 0.0) * 0.062) * accentGlow * neckFocus * 0.24;
        bodyRgb = mix(bodyRgb, accentColor.rgb, innerGlow);
    }

    // Crisp rim outline blending subtle borderColor with primary tension highlight
    float borderMask = smoothstep(-borderW - fw, -borderW + fw, d);
    // Keep the edge along the bar seam smooth so it melts seamlessly into the bar
    float barSeamFade = smoothstep(0.0, 10.0, vOut);
    vec3 rimRgb = mix(borderColor.rgb, accentColor.rgb, clamp(accentGlow * 0.86, 0.0, 1.0));
    float rimAlpha = mix(borderColor.a * 0.45, max(borderColor.a, 0.90), accentGlow) * barSeamFade;

    float outA = fillColor.a;
    vec3 outRgb = bodyRgb * outA;

    float bA = borderMask * rimAlpha;
    outRgb = rimRgb * bA + outRgb * (1.0 - bA);
    outA = bA + outA * (1.0 - bA);

    float finalMask = fillMask * emergeClip * qt_Opacity;
    fragColor = vec4(outRgb * finalMask, outA * finalMask);
}
