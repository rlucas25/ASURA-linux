#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 fillColor;
    vec4 borderColor;
    vec4 screenParams; // (width, height, barThickness, baseSmoothK)
    vec4 edgeParams;   // (fromEdge: 0=top 1=right 2=bottom 3=left, toEdge, barMode, widthStages)
    vec4 styleParams;  // (borderWidth, meltStyleCircular, islR, 0.0)
    vec4 animParams;   // (progress [0..1], waveClock, 0.0, 0.0)
};

const float PI = 3.14159265359;

float easeInOutCubic(float t) {
    t = clamp(t, 0.0, 1.0);
    return (t < 0.5) ? (4.0 * t * t * t) : (1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5);
}

float easeOutCubic(float t) {
    t = clamp(t, 0.0, 1.0);
    float u = 1.0 - t;
    return 1.0 - u * u * u;
}

float easeInOutQuart(float t) {
    t = clamp(t, 0.0, 1.0);
    return (t < 0.5) ? (8.0 * t * t * t * t) : (1.0 - pow(-2.0 * t + 2.0, 4.0) * 0.5);
}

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

vec4 wallForEdge(int e, float W, float H) {
    if (e == 0) return vec4(0.0, -33.0, W, 32.0);
    if (e == 2) return vec4(0.0, H + 1.0, W, 32.0);
    if (e == 3) return vec4(-33.0, 0.0, 32.0, H);
    return vec4(W + 1.0, 0.0, 32.0, H);
}

vec4 cornerLegRect(int e, float cornerX, float cornerY, float d0, float d1, float thickness, float W, float H) {
    float len = d1 - d0;
    if (len <= 0.5)
        return vec4(0.0);
    if (e == 0 || e == 2) {
        float y = (e == 0) ? -3.0 : (H - thickness);
        float h = thickness + 3.0;
        float pad0 = (d0 <= 0.5) ? 3.0 : 0.0;
        float pad1 = (d1 >= W - 0.5) ? 3.0 : 0.0;
        float x = (cornerX <= 0.5) ? (d0 - pad0) : (W - d1 - pad1);
        return vec4(x, y, len + pad0 + pad1, h);
    }
    float x2 = (e == 3) ? -3.0 : (W - thickness);
    float w2 = thickness + 3.0;
    float pad0v = (d0 <= 0.5) ? 3.0 : 0.0;
    float pad1v = (d1 >= H - 0.5) ? 3.0 : 0.0;
    float y2 = (cornerY <= 0.5) ? (d0 - pad0v) : (H - d1 - pad1v);
    return vec4(x2, y2, w2, len + pad0v + pad1v);
}

vec4 cornerLegRadii(int e, float cornerX, float cornerY, float rNear, float rFar) {
    if (e == 0)
        return (cornerX <= 0.5) ? vec4(0.0, rFar, rNear, 0.0) : vec4(0.0, rNear, rFar, 0.0);
    if (e == 2)
        return (cornerX <= 0.5) ? vec4(rFar, 0.0, 0.0, rNear) : vec4(rNear, 0.0, 0.0, rFar);
    if (e == 3)
        return (cornerY <= 0.5) ? vec4(rNear, rFar, 0.0, 0.0) : vec4(rFar, rNear, 0.0, 0.0);
    return (cornerY <= 0.5) ? vec4(0.0, 0.0, rFar, rNear) : vec4(0.0, 0.0, rNear, rFar);
}

void main() {
    float W = max(1.0, screenParams.x);
    float H = max(1.0, screenParams.y);
    float T = max(24.0, screenParams.z);
    float baseK = max(0.0, screenParams.w);

    int fromE = int(edgeParams.x + 0.5);
    int toE = int(edgeParams.y + 0.5);
    int barMode = int(edgeParams.z + 0.5);
    float widthStages = clamp(edgeParams.w, 0.25, 1.0);

    float bw = styleParams.x;
    float meltCirc = styleParams.y;
    float islR = styleParams.z;

    float p = clamp(animParams.x, 0.0, 1.0);
    float waveClock = animParams.y;
    vec2 pixel = qt_TexCoord0 * vec2(W, H);

    bool isOpposite = (abs(fromE - toE) == 2);
    vec4 wallA = wallForEdge(fromE, W, H);
    vec4 wallB = wallForEdge(toE, W, H);

    vec4 segA = vec4(0.0);
    vec4 radA = vec4(0.0);
    vec4 segB = vec4(0.0);
    vec4 radB = vec4(0.0);
    float kAB = 0.0;
    float kWallA = 0.0;
    float kWallB = 0.0;
    float rippleAmp = 0.0;

    if (!isOpposite) {
        // === CORNER CRAWL (Horizontal <-> Vertical around shared corner) ===
        float cornerX = (fromE == 3 || toE == 3) ? 0.0 : W;
        float cornerY = (fromE == 0 || toE == 0) ? 0.0 : H;

        float lenFrom = (fromE == 0 || fromE == 2) ? W : H;
        float lenTo = (toE == 0 || toE == 2) ? W : H;
        float span0 = (barMode == 0) ? max(140.0, lenFrom * widthStages) : lenFrom;
        float span1 = (barMode == 0) ? max(140.0, lenTo * widthStages) : lenTo;

        float fromStart0 = (lenFrom - span0) * 0.5;
        float fromEnd0 = fromStart0 + span0;
        float toStart1 = (lenTo - span1) * 0.5;
        float toEnd1 = toStart1 + span1;

        float pM = clamp(p, 0.0, 1.0);
        float bell = sin(PI * pM);
        float pTail = easeInOutQuart(clamp(pM / 0.88, 0.0, 1.0));
        float pHead = easeOutCubic(clamp((pM - 0.06) / 0.94, 0.0, 1.0));

        float nearA = mix(fromStart0, 0.0, smoothstep(0.0, 0.22, pM));
        float farA = mix(fromEnd0, 0.0, pTail);
        float nearB = mix(0.0, toStart1, smoothstep(0.70, 1.0, pM));
        float farB = mix(0.0, toEnd1, pHead);

        float thick = T * (1.0 + 0.16 * bell);
        float endR = (barMode == 0) ? islR : 0.0;
        float rTip = min(T * 0.5, mix(endR, T * 0.5, smoothstep(0.0, 0.16, pM)));
        float rHead = min(T * 0.5, mix(T * 0.5, endR, smoothstep(0.80, 1.0, pM)));

        segA = cornerLegRect(fromE, cornerX, cornerY, nearA, farA, thick, W, H);
        radA = cornerLegRadii(fromE, cornerX, cornerY, 0.0, rTip);

        segB = cornerLegRect(toE, cornerX, cornerY, nearB, farB, thick, W, H);
        radB = cornerLegRadii(toE, cornerX, cornerY, endR * smoothstep(0.72, 1.0, pM), rHead);

        kAB = (baseK + T * 1.55) * bell + baseK * 0.35;
        kWallA = baseK * (1.0 - smoothstep(0.75, 0.96, pM));
        kWallB = baseK * smoothstep(0.05, 0.24, pM);
        rippleAmp = 2.2 * bell;
    } else {
        // === CENTER FLING (Opposite edges: top <-> bottom or left <-> right) ===
        bool isVertFling = (fromE == 0 || fromE == 2);
        float dir = (fromE == 0 || fromE == 3) ? 1.0 : -1.0;
        float axisTravel = isVertFling ? H : W;
        float axisCross = isVertFling ? W : H;
        float restSpan = (barMode == 0) ? max(140.0, axisCross * widthStages) : axisCross;
        float blobSpanMin = min(200.0, max(110.0, restSpan * 0.14));

        float pM = clamp(p, 0.0, 1.0);
        float gather = smoothstep(0.0, 0.25, pM);
        float flyRaw = clamp((pM - 0.22) / 0.50, 0.0, 1.0);
        float flyPos = easeInOutCubic(flyRaw);
        float speedBell = sin(PI * flyRaw);
        float splash = smoothstep(0.70, 1.0, pM);

        float cStart = (dir > 0.0) ? (T * 0.5) : (axisTravel - T * 0.5);
        float cEnd = (dir > 0.0) ? (axisTravel - T * 0.5) : (T * 0.5);
        float cPeel = cStart + dir * (T * 0.85 * gather);
        float cLand = cEnd - dir * (T * 0.70 * (1.0 - splash));
        float centerTravel = mix(cPeel, cLand, flyPos);

        float spanA = mix(restSpan, blobSpanMin, gather);
        spanA = mix(spanA, blobSpanMin * 0.76, speedBell);
        spanA = mix(spanA, restSpan, splash);

        float thickA = mix(T, T * 1.55, gather) + T * 1.15 * speedBell;
        thickA = mix(thickA, T, splash);

        float pillR = min(spanA, thickA) * 0.5;
        float flightRound = smoothstep(0.03, 0.18, pM) * (1.0 - smoothstep(0.84, 1.0, pM));
        float endR = (barMode == 0) ? islR : 0.0;
        float curR = mix(endR, pillR, flightRound);

        float tailVis = speedBell * smoothstep(0.18, 0.32, pM) * (1.0 - smoothstep(0.68, 0.82, pM));
        float spanB = spanA * 0.54 * tailVis;
        float thickB = thickA * 0.56 * tailVis;
        float centerTravelB = centerTravel - dir * (thickA * 0.46 + 14.0 * speedBell);
        float radBVal = min(spanB, thickB) * 0.5;

        if (isVertFling) {
            float xA = (W - spanA) * 0.5;
            float yA = centerTravel - thickA * 0.5;
            if (pM < 0.04) {
                yA = (fromE == 0) ? -3.0 : (H - T);
                thickA = T + 3.0;
            } else if (pM > 0.96) {
                yA = (toE == 0) ? -3.0 : (H - T);
                thickA = T + 3.0;
            }
            float padX = (spanA >= W - 1.0) ? 3.0 : 0.0;
            segA = vec4(xA - padX, yA, spanA + padX * 2.0, thickA);
            radA = vec4(curR);
            if (tailVis > 0.02) {
                segB = vec4((W - spanB) * 0.5, centerTravelB - thickB * 0.5, spanB, thickB);
                radB = vec4(radBVal);
            }
        } else {
            float yA = (H - spanA) * 0.5;
            float xA = centerTravel - thickA * 0.5;
            if (pM < 0.04) {
                xA = (fromE == 3) ? -3.0 : (W - T);
                thickA = T + 3.0;
            } else if (pM > 0.96) {
                xA = (toE == 3) ? -3.0 : (W - T);
                thickA = T + 3.0;
            }
            float padY = (spanA >= H - 1.0) ? 3.0 : 0.0;
            segA = vec4(xA, yA - padY, thickA, spanA + padY * 2.0);
            radA = vec4(curR);
            if (tailVis > 0.02) {
                segB = vec4(centerTravelB - thickB * 0.5, (H - spanB) * 0.5, thickB, spanB);
                radB = vec4(radBVal);
            }
        }

        float peelNeck = sin(PI * clamp(pM / 0.28, 0.0, 1.0));
        float impactNeck = sin(PI * clamp((pM - 0.66) / 0.30, 0.0, 1.0));
        kWallA = baseK * (1.0 - smoothstep(0.20, 0.30, pM)) + 44.0 * peelNeck;
        kWallB = baseK * smoothstep(0.68, 0.82, pM) + 42.0 * impactNeck;
        kAB = 32.0 * tailVis;
        rippleAmp = 2.8 * sin(PI * pM);
    }

    float dA = evalRect(pixel, segA, radA);
    float dB = evalRect(pixel, segB, radB);
    float dBody = min(dA, dB);
    if (dA < 1e4 && dB < 1e4 && kAB > 0.001) {
        dBody = min(dBody, sminLiquid(dA, dB, kAB, meltCirc));
    }

    if (rippleAmp > 0.001 && abs(dBody) < 40.0) {
        float w1 = sin(pixel.x * 0.022 + pixel.y * 0.018 - waveClock * 8.5);
        float w2 = cos(pixel.x * 0.014 - pixel.y * 0.025 + waveClock * 6.2);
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
