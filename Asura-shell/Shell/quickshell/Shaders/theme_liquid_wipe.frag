#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 accentPrimary;
    vec4 accentSecondary;
    // x = width, y = height, z = wipeProgress [0..1], w = timeSec
    vec4 params0;
    // x = originX [0..1], y = originY [0..1], z = reduceMotion [0..1], w = unused
    vec4 params1;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 uv = qt_TexCoord0;
    float prog = clamp(params0.z, 0.0, 1.0);
    float t = params0.w;
    vec2 origin = clamp(params1.xy, vec2(0.0), vec2(1.0));
    float reduceMotion = clamp(params1.z, 0.0, 1.0);

    if (prog >= 0.999) {
        fragColor = vec4(0.0);
        return;
    }

    // Reduce-motion clean crossfade fallback
    if (reduceMotion > 0.5) {
        vec4 texCol = texture(source, uv);
        float a = (1.0 - smoothstep(0.0, 1.0, prog)) * qt_Opacity;
        fragColor = vec4(texCol.rgb * a, texCol.a * a);
        return;
    }

    float aspect = max(0.35, params0.x / max(1.0, params0.y));
    vec2 rel = vec2((uv.x - origin.x) * aspect, uv.y - origin.y);
    float r = length(rel);
    float angle = atan(rel.y, rel.x);

    // Exact farthest corner distance so wipeProgress = 1.0 always clears 100% of any monitor
    float dTL = length(vec2((0.0 - origin.x) * aspect, 0.0 - origin.y));
    float dTR = length(vec2((1.0 - origin.x) * aspect, 0.0 - origin.y));
    float dBL = length(vec2((0.0 - origin.x) * aspect, 1.0 - origin.y));
    float dBR = length(vec2((1.0 - origin.x) * aspect, 1.0 - origin.y));
    float maxR = max(max(dTL, dTR), max(dBL, dBR)) + 0.08;

    // Taper organic ripple smoothly at 0% and 100%
    float edgeFade = smoothstep(0.0, 0.10, prog) * smoothstep(1.0, 0.88, prog);

    float wave = (
        sin(angle * 5.0 + t * 2.6) * 0.020 +
        sin(angle * 9.0 - t * 3.4 + 1.3) * 0.010 +
        cos(angle * 13.0 + t * 1.9) * 0.005
    ) * edgeFade;

    float frontR = mix(-0.02, maxR, prog) + wave;

    // dist > 0 means OLD theme snapshot is still visible; dist < 0 means NEW theme revealed underneath
    float dist = r - frontR;
    float aa = max(0.0025, fwidth(dist) * 1.35);
    float oldMask = smoothstep(-aa, aa, dist);

    // Subtle liquid lens refraction right ahead of the advancing wave front
    vec2 dir = (r > 0.0001) ? (rel / r) : vec2(0.0);
    float refractBand = exp(-max(0.0, dist) / 0.035) * oldMask * edgeFade;
    vec2 uvOffset = vec2(dir.x / aspect, dir.y) * (refractBand * 0.014);
    vec2 sampleUv = clamp(uv - uvOffset, vec2(0.0), vec2(1.0));
    vec4 oldTex = texture(source, sampleUv);

    // Luminous liquid meniscus crest tinted in the NEW theme's primary/secondary accents
    float crestBand = exp(-abs(dist) / 0.012) * edgeFade;
    float innerHalo = exp(-max(0.0, dist) / 0.042) * oldMask * edgeFade;
    vec3 rimCol = mix(accentPrimary.rgb, accentSecondary.rgb, 0.5 + 0.5 * sin(angle * 2.0 + t * 1.6));
    vec3 specCol = mix(rimCol, vec3(1.0), 0.38);

    vec3 outRgb = oldTex.rgb;
    outRgb = mix(outRgb, rimCol, innerHalo * 0.24);

    float baseAlpha = oldMask * oldTex.a;
    float glowAlpha = crestBand * 0.52;
    float finalAlpha = clamp(max(baseAlpha, glowAlpha), 0.0, 1.0) * qt_Opacity;

    // Premultiplied alpha output for Qt6 ShaderEffect
    vec3 premul = outRgb * baseAlpha + specCol * (crestBand * 0.58);
    fragColor = vec4(premul * qt_Opacity, finalAlpha);
}
