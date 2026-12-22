#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 fillColor;
    vec4 borderColor;
    vec4 screenParams; // (width, height, dockThickness, dockRadius)
    vec4 spanParams;   // (fromSpan, toSpan, fromInset, toInset)
    vec4 edgeParams;   // (fromEdge: 0=top 1=right 2=bottom 3=left, toEdge, meltStyleCircular, 0.0)
    vec4 styleParams;  // (borderWidth, baseSmoothK, 0.0, 0.0)
    vec4 animParams;   // (progress [0..1], waveClock, 0.0, 0.0)
};

const float PI = 3.14159265359;

float easeInOutCubic(float t) {
    t = clamp(t, 0.0, 1.0);
    return (t < 0.5) ? (4.0 * t * t * t) : (1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5);
}

// Per-corner rounded box SDF: r = (TR, BR, BL, TL)
float sdRoundedBox4(vec2 p, vec2 b, vec4 r) {
    vec2 rr = (p.x > 0.0) ? r.xy : r.wz;
    float rad = (p.y > 0.0) ? rr.y : rr.x;
    rad = min(rad, min(b.x, b.y));
    vec2 q = abs(p) - b + rad;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - rad;
}

float evalRect(vec2 p, vec4 rect, vec4 radii) {
    if (rect.z <= 0.5 || rect.w <= 0.5)
        return 1e5;
    vec2 halfSize = rect.zw * 0.5;
    vec2 center = rect.xy + halfSize;
    return sdRoundedBox4(p - center, halfSize, radii);
}

float sminLiquid(float a, float b, float k, float mode) {
    if (k <= 0.001 || max(a, b) >= k)
        return min(a, b);
    vec2 u = max(vec2(k) - vec2(a, b), vec2(0.0));
    if (u.x <= 0.0 && u.y <= 0.0)
        return min(a, b);
    if (mode > 0.5)
        return max(k, min(a, b)) - length(u);
    const float p = 2.45;
    float norm = pow(pow(u.x, p) + pow(u.y, p), 1.0 / p);
    return max(k, min(a, b)) - norm;
}

// Weld wall placed 1px behind the contact line (screen edge if inset=0, or Bar inner edge if inset=barThickness)
vec4 wallForEdge(int e, float inset, float W, float H) {
    if (e == 0) return vec4(0.0, inset - 33.0, W, 32.0);
    if (e == 2) return vec4(0.0, H - inset + 1.0, W, 32.0);
    if (e == 3) return vec4(inset - 33.0, 0.0, 32.0, H);
    return vec4(W - inset + 1.0, 0.0, 32.0, H);
}

bool insideBarExclusion(vec2 pixel, int e, float inset, float W, float H) {
    if (inset <= 0.5)
        return false;
    if (e == 0) return pixel.y < inset;
    if (e == 2) return pixel.y > (H - inset);
    if (e == 3) return pixel.x < inset;
    return pixel.x > (W - inset);
}

// Dock leg along edge `e` at `inset`, spanning [d0, d1] measured away from shared corner
vec4 cornerLegRect(int e, float cornerX, float cornerY, float d0, float d1, float inset, float thickness, float W, float H) {
    float len = d1 - d0;
    if (len <= 0.5)
        return vec4(0.0);
    float pad = 3.0;
    if (e == 0 || e == 2) {
        float y = (e == 0) ? (inset - pad) : (H - inset - thickness);
        float x = (cornerX <= 0.5) ? d0 : (W - d1);
        return vec4(x, y, len, thickness + pad);
    }
    float x2 = (e == 3) ? (inset - pad) : (W - inset - thickness);
    float y2 = (cornerY <= 0.5) ? d0 : (H - d1);
    return vec4(x2, y2, thickness + pad, len);
}

vec4 attachedRadii(int e, float r) {
    if (e == 2) return vec4(r, 0.0, 0.0, r); // bottom: TR, TL rounded
    if (e == 0) return vec4(0.0, r, r, 0.0); // top: BR, BL rounded
    if (e == 3) return vec4(r, r, 0.0, 0.0); // left: TR, BR rounded
    return vec4(0.0, 0.0, r, r);             // right: BL, TL rounded
}

void main() {
    float W = max(1.0, screenParams.x);
    float H = max(1.0, screenParams.y);
    float T = max(28.0, screenParams.z);
    float baseR = min(T * 0.5, max(4.0, screenParams.w));

    float fromSpan = max(T, spanParams.x);
    float toSpan = max(T, spanParams.y);
    float fromInset = max(0.0, spanParams.z);
    float toInset = max(0.0, spanParams.w);

    int fromE = int(edgeParams.x + 0.5);
    int toE = int(edgeParams.y + 0.5);
    float meltCirc = edgeParams.z;

    float bw = styleParams.x;
    float baseK = max(0.0, styleParams.y);

    float p = clamp(animParams.x, 0.0, 1.0);
    float waveClock = animParams.y;
    vec2 pixel = qt_TexCoord0 * vec2(W, H);

    // Never paint over the Bar itself when welding off/onto the Bar's edge (prevents double-alpha seam)
    if (insideBarExclusion(pixel, fromE, fromInset, W, H) || insideBarExclusion(pixel, toE, toInset, W, H)) {
        fragColor = vec4(0.0);
        return;
    }

    bool isOpposite = (abs(fromE - toE) == 2);
    vec4 wallA = wallForEdge(fromE, fromInset, W, H);
    vec4 wallB = wallForEdge(toE, toInset, W, H);

    vec4 segA = vec4(0.0);
    vec4 radA = vec4(baseR);
    vec4 segB = vec4(0.0);
    vec4 radB = vec4(baseR);
    float kAB = 0.0;
    float kWallA = 0.0;
    float kWallB = 0.0;
    float rippleAmp = 0.0;

    if (!isOpposite) {
        // === SINGLE CONTINUOUS 1D RIBBON CRAWLING FLUSH AROUND THE SHARED CORNER ===
        float cornerX = (fromE == 3 || toE == 3) ? 0.0 : W;
        float cornerY = (fromE == 0 || toE == 0) ? 0.0 : H;

        float lenFromAxis = (fromE == 0 || fromE == 2) ? W : H;
        float lenToAxis = (toE == 0 || toE == 2) ? W : H;

        float bendFrom = toInset;
        float bendTo = fromInset;

        float fromStart0 = (lenFromAxis - fromSpan) * 0.5;
        float toStart1 = (lenToAxis - toSpan) * 0.5;

        float s0Head = -(fromStart0 - bendFrom);
        float s0Tail = -(fromStart0 + fromSpan - bendFrom);
        float s1Tail = (toStart1 - bendTo);
        float s1Head = (toStart1 + toSpan - bendTo);

        float pHead = easeInOutCubic(clamp(p * 1.05, 0.0, 1.0));
        float pTail = easeInOutCubic(clamp((p - 0.05) / 0.95, 0.0, 1.0));

        float sHead = mix(s0Head, s1Head, pHead);
        float sTail = mix(s0Tail, s1Tail, pTail);

        float bell = sin(PI * p);
        float thick = T * (1.0 + 0.08 * bell);
        float curR = mix(baseR, thick * 0.5, bell * 0.45);

        if (sTail < -0.5) {
            float d0A = bendFrom + max(0.0, -sHead);
            float d1A = bendFrom + (-sTail);
            segA = cornerLegRect(fromE, cornerX, cornerY, d0A, d1A, fromInset, thick, W, H);
            radA = attachedRadii(fromE, curR);
        }

        if (sHead > 0.5) {
            float d0B = bendTo + max(0.0, sTail);
            float d1B = bendTo + sHead;
            segB = cornerLegRect(toE, cornerX, cornerY, d0B, d1B, toInset, thick, W, H);
            radB = attachedRadii(toE, curR);
        }

        float wrapA = smoothstep(0.0, thick * 1.15, -sTail);
        float wrapB = smoothstep(0.0, thick * 1.15, sHead);
        kAB = (thick * 0.90) * wrapA * wrapB;

        kWallA = baseK * smoothstep(0.0, 6.0, -sTail);
        kWallB = baseK * smoothstep(0.0, 6.0, sHead);
        rippleAmp = 1.6 * bell;
    } else {
        // === EDGE-ATTACHED / BAR-WELDED CENTER FLING ===
        bool isVertFling = (fromE == 0 || fromE == 2);
        float dir = (fromE == 0 || fromE == 3) ? 1.0 : -1.0;
        float axisTravel = isVertFling ? H : W;

        float gather = smoothstep(0.0, 0.24, p);
        float flyRaw = clamp((p - 0.20) / 0.54, 0.0, 1.0);
        float flyPos = easeInOutCubic(flyRaw);
        float speedBell = sin(PI * flyRaw);
        float splash = smoothstep(0.70, 1.0, p);

        float cStart = (dir > 0.0) ? (fromInset + T * 0.5) : (axisTravel - fromInset - T * 0.5);
        float cEnd = (dir > 0.0) ? (axisTravel - toInset - T * 0.5) : (toInset + T * 0.5);
        float cPeel = cStart + dir * (T * 0.55 * gather);
        float cLand = cEnd - dir * (T * 0.50 * (1.0 - splash));
        float centerTravel = mix(cPeel, cLand, flyPos);

        float compactSpan = min(max(T * 1.45, fromSpan * 0.42), 180.0);
        float spanA = mix(fromSpan, compactSpan, gather);
        spanA = mix(spanA, compactSpan * 0.78, speedBell);
        spanA = mix(spanA, toSpan, splash);

        float thickA = mix(T, T * 1.32, gather) + T * 0.78 * speedBell;
        thickA = mix(thickA, T, splash);

        float pillR = min(spanA, thickA) * 0.5;
        float flightRound = smoothstep(0.04, 0.20, p) * (1.0 - smoothstep(0.84, 1.0, p));
        vec4 rRest = (p < 0.5) ? attachedRadii(fromE, baseR) : attachedRadii(toE, baseR);
        radA = mix(rRest, vec4(pillR), flightRound);

        float tailVis = speedBell * smoothstep(0.16, 0.30, p) * (1.0 - smoothstep(0.70, 0.84, p));
        float spanB = spanA * 0.56 * tailVis;
        float thickB = thickA * 0.58 * tailVis;
        float centerTravelB = centerTravel - dir * (thickA * 0.46 + 14.0 * speedBell);
        radB = vec4(min(spanB, thickB) * 0.5);

        if (isVertFling) {
            float yA = centerTravel - thickA * 0.5;
            float hA = thickA;
            if (p < 0.05) {
                yA = (fromE == 0) ? (fromInset - 3.0) : (H - fromInset - T);
                hA = T + 3.0;
            } else if (p > 0.95) {
                yA = (toE == 0) ? (toInset - 3.0) : (H - toInset - T);
                hA = T + 3.0;
            }
            segA = vec4((W - spanA) * 0.5, yA, spanA, hA);
            if (tailVis > 0.02)
                segB = vec4((W - spanB) * 0.5, centerTravelB - thickB * 0.5, spanB, thickB);
        } else {
            float xA = centerTravel - thickA * 0.5;
            float wA = thickA;
            if (p < 0.05) {
                xA = (fromE == 3) ? (fromInset - 3.0) : (W - fromInset - T);
                wA = T + 3.0;
            } else if (p > 0.95) {
                xA = (toE == 3) ? (toInset - 3.0) : (W - toInset - T);
                wA = T + 3.0;
            }
            segA = vec4(xA, (H - spanA) * 0.5, wA, spanA);
            if (tailVis > 0.02)
                segB = vec4(centerTravelB - thickB * 0.5, (H - spanB) * 0.5, thickB, spanB);
        }

        float peelNeck = sin(PI * clamp(p / 0.28, 0.0, 1.0));
        float impactNeck = sin(PI * clamp((p - 0.66) / 0.30, 0.0, 1.0));
        kWallA = baseK * (1.0 - smoothstep(0.18, 0.28, p)) + 40.0 * peelNeck;
        kWallB = baseK * smoothstep(0.68, 0.82, p) + 38.0 * impactNeck;
        kAB = 30.0 * tailVis;
        rippleAmp = 2.4 * sin(PI * p);
    }

    float dA = evalRect(pixel, segA, radA);
    float dB = evalRect(pixel, segB, radB);
    float dBody = min(dA, dB);
    if (dA < 1e4 && dB < 1e4 && kAB > 0.001) {
        dBody = min(dBody, sminLiquid(dA, dB, kAB, meltCirc));
    }

    if (rippleAmp > 0.001 && abs(dBody) < 40.0) {
        float w1 = sin(pixel.x * 0.024 + pixel.y * 0.020 - waveClock * 8.5);
        float w2 = cos(pixel.x * 0.016 - pixel.y * 0.026 + waveClock * 6.2);
        dBody += (w1 * 0.65 + w2 * 0.35) * rippleAmp;
    }

    float dWallA = evalRect(pixel, wallA, vec4(0.0));
    float dWallB = evalRect(pixel, wallB, vec4(0.0));
    float d = min(dBody, min(dWallA, dWallB));
    if (dWallA < 1e4 && kWallA > 0.001) {
        d = min(d, sminLiquid(dBody, dWallA, kWallA, meltCirc));
    }
    if (dWallB < 1e4 && kWallB > 0.001) {
        d = min(d, sminLiquid(dBody, dWallB, kWallB, meltCirc));
    }

    float fw = clamp(fwidth(d) * 0.65, 0.35, 1.5);
    float alpha = 1.0 - smoothstep(-fw, fw, d);
    if (alpha <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec3 bodyRgb = fillColor.rgb;
    float bodyA = fillColor.a * alpha;
    if (bw > 0.01 && borderColor.a > 0.001) {
        float rim = smoothstep(-bw - fw, -bw + fw, d);
        float rimStrength = borderColor.a * rim;
        bodyRgb = mix(bodyRgb, borderColor.rgb, rimStrength);
        bodyA = max(bodyA, rimStrength * alpha);
    }

    float outAlpha = bodyA * qt_Opacity;
    fragColor = vec4(bodyRgb * outAlpha, outAlpha);
}
