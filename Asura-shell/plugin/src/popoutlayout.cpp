#include "popoutlayout.hpp"

#include <algorithm>
#include <cmath>

namespace asura::liquid {

namespace {
inline qreal clampVal(qreal v, qreal lo, qreal hi) {
    return std::max(lo, std::min(hi, v));
}

inline bool fuzzyRectEq(const QRectF& a, const QRectF& b) {
    return std::abs(a.x() - b.x()) < 1e-4 &&
           std::abs(a.y() - b.y()) < 1e-4 &&
           std::abs(a.width() - b.width()) < 1e-4 &&
           std::abs(a.height() - b.height()) < 1e-4;
}

inline bool fuzzyVec4Eq(const QVector4D& a, const QVector4D& b) {
    return std::abs(a.x() - b.x()) < 1e-4f &&
           std::abs(a.y() - b.y()) < 1e-4f &&
           std::abs(a.z() - b.z()) < 1e-4f &&
           std::abs(a.w() - b.w()) < 1e-4f;
}
} // namespace

AsuraPopoutLayout::AsuraPopoutLayout(QObject* parent)
    : QObject(parent) {
    recompute();
}

void AsuraPopoutLayout::setEdge(const QString& v) {
    if (m_edge == v) return;
    m_edge = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setSpan(qreal v) {
    if (std::abs(m_span - v) < 1e-4) return;
    m_span = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setDepth(qreal v) {
    if (std::abs(m_depth - v) < 1e-4) return;
    m_depth = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setBarThickness(qreal v) {
    if (std::abs(m_barThickness - v) < 1e-4) return;
    m_barThickness = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setOpenW(qreal v) {
    if (std::abs(m_openW - v) < 1e-4) return;
    m_openW = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setOpenH(qreal v) {
    if (std::abs(m_openH - v) < 1e-4) return;
    m_openH = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setAlongCenter(qreal v) {
    if (std::abs(m_alongCenter - v) < 1e-4) return;
    m_alongCenter = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setProg(qreal v) {
    if (std::abs(m_prog - v) < 1e-6) return;
    m_prog = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setWeldToBar(bool v) {
    if (m_weldToBar == v) return;
    m_weldToBar = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setSmoothK(qreal v) {
    if (std::abs(m_smoothK - v) < 1e-4) return;
    m_smoothK = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setCardRadius(qreal v) {
    if (std::abs(m_cardRadius - v) < 1e-4) return;
    m_cardRadius = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setEdgeGap(qreal v) {
    if (std::abs(m_edgeGap - v) < 1e-4) return;
    m_edgeGap = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setEdgeInset(qreal v) {
    if (std::abs(m_edgeInset - v) < 1e-4) return;
    m_edgeInset = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setMinBound(qreal v) {
    if (std::abs(m_minBound - v) < 1e-4) return;
    m_minBound = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setMaxBound(qreal v) {
    if (std::abs(m_maxBound - v) < 1e-4) return;
    m_maxBound = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setAllowWallHug(bool v) {
    if (m_allowWallHug == v) return;
    m_allowWallHug = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::setTriggerSpan(qreal v) {
    if (std::abs(m_triggerSpan - v) < 1e-4) return;
    m_triggerSpan = v;
    emit inputsChanged();
    recompute();
}

void AsuraPopoutLayout::recompute() {
    const bool vertical = (m_edge == QLatin1String("left") || m_edge == QLatin1String("right"));
    const qreal span = std::max<qreal>(1.0, m_span);
    const qreal depth = std::max<qreal>(1.0, m_depth);
    const qreal barThickness = std::max<qreal>(0.0, m_barThickness);
    const qreal openW = std::max<qreal>(0.0, m_openW);
    const qreal openH = std::max<qreal>(0.0, m_openH);
    const qreal p01 = clampVal(m_prog, 0.0, 1.0);
    const qreal pGrowth = std::max<qreal>(0.0, m_prog);
    const qreal pAlong = p01 + std::max<qreal>(0.0, pGrowth - 1.0) * 0.40;
    const qreal smoothK = m_weldToBar ? std::max<qreal>(0.0, m_smoothK) : 0.0;
    const qreal cardRadius = std::max<qreal>(0.0, m_cardRadius);
    const qreal edgeGap = m_weldToBar ? std::max<qreal>(0.0, m_edgeGap) : std::max<qreal>(6.0, m_edgeGap);
    const qreal edgeInset = std::max<qreal>(0.0, m_edgeInset);
    const qreal minBound = m_minBound;
    const qreal maxBound = (m_maxBound > minBound) ? m_maxBound : span;
    const qreal availSpan = std::max<qreal>(0.0, maxBound - minBound);
    const bool allowWallHug = m_allowWallHug && m_weldToBar;

    const qreal alongSize = vertical ? openH : openW;
    const qreal rawAlong = (m_alongCenter >= 0.0)
        ? (m_alongCenter - alongSize * 0.5)
        : (minBound + (availSpan - alongSize) * 0.5);

    qreal clampedAlong = 0.0;
    if (alongSize >= availSpan - edgeInset * 2.0) {
        clampedAlong = minBound + std::max<qreal>(0.0, (availSpan - alongSize) * 0.5);
    } else {
        clampedAlong = clampVal(rawAlong, minBound + edgeInset, maxBound - alongSize - edgeInset);
    }

    const qreal edgeSnap = allowWallHug ? std::max<qreal>(edgeInset + 2.0, smoothK * 1.5) : 0.0;
    const bool newHugStart = allowWallHug && alongSize > 0.0 && (clampedAlong - minBound <= edgeSnap);
    const bool newHugEnd = allowWallHug && alongSize > 0.0 && !newHugStart && (maxBound - (clampedAlong + alongSize) <= edgeSnap);

    const qreal restAlong = newHugStart
        ? minBound
        : (newHugEnd ? std::max(minBound, maxBound - alongSize) : clampedAlong);

    const qreal defaultTrigger = std::min(alongSize, std::max<qreal>(44.0, alongSize * 0.22));
    const qreal trigSpan = (m_triggerSpan > 0.0)
        ? std::min(alongSize, std::max<qreal>(36.0, m_triggerSpan))
        : defaultTrigger;

    const qreal iconCenter = (m_alongCenter >= 0.0) ? m_alongCenter : (restAlong + alongSize * 0.5);
    const qreal startAlong = clampVal(iconCenter - trigSpan * 0.5, minBound, std::max(minBound, maxBound - trigSpan));
    const qreal endAlong = restAlong;

    const qreal neck = m_weldToBar ? (barThickness + smoothK) : 0.0;
    const qreal burial = m_weldToBar ? ((1.0 - p01) * smoothK) : 0.0;
    const qreal hugRamp = clampVal((p01 - 0.65) / 0.35, 0.0, 1.0);
    const qreal hugNeckStart = (m_weldToBar && newHugStart) ? ((smoothK + 24.0) * hugRamp) : 0.0;
    const qreal hugNeckEnd = (m_weldToBar && newHugEnd) ? ((smoothK + 24.0) * hugRamp) : 0.0;

    qreal curW = 0.0, curH = 0.0, clipX = 0.0, clipY = 0.0;
    qreal maskX = 0.0, maskY = 0.0, maskW = 0.0, maskH = 0.0;
    qreal blobX = 0.0, blobY = 0.0, blobW = 0.0, blobH = 0.0;

    if (!vertical) {
        curW = (openW > 0.0 && pGrowth > 0.001) ? (trigSpan + (openW - trigSpan) * pAlong) : 0.0;
        curH = (openH > 0.0 && pGrowth > 0.001) ? (openH * pGrowth) : 0.0;

        const qreal rawClipX = startAlong + (endAlong - startAlong) * p01;
        const qreal extraW = curW - (trigSpan + (openW - trigSpan) * p01);
        clipX = rawClipX - extraW * 0.5;
        clipY = (m_edge == QLatin1String("top"))
            ? (barThickness + edgeGap * p01)
            : (depth - barThickness - curH - edgeGap * p01);

        maskX = restAlong;
        maskY = (m_edge == QLatin1String("top")) ? (barThickness + edgeGap) : (depth - barThickness - openH - edgeGap);
        maskW = openW;
        maskH = openH;

        blobX = clipX - hugNeckStart;
        blobW = std::max<qreal>(0.0, curW + hugNeckStart + hugNeckEnd);
        if (m_edge == QLatin1String("top")) {
            blobY = clipY - neck;
            blobH = (curH > 0.0 || pGrowth > 0.004) ? std::max<qreal>(0.0, curH + neck - burial) : 0.0;
        } else {
            blobY = clipY + burial;
            blobH = (curH > 0.0 || pGrowth > 0.004) ? std::max<qreal>(0.0, curH + neck - burial) : 0.0;
        }
    } else {
        curW = (openW > 0.0 && pGrowth > 0.001) ? (openW * pGrowth) : 0.0;
        curH = (openH > 0.0 && pGrowth > 0.001) ? (trigSpan + (openH - trigSpan) * pAlong) : 0.0;

        clipX = (m_edge == QLatin1String("left"))
            ? (barThickness + edgeGap * p01)
            : (depth - barThickness - curW - edgeGap * p01);
        const qreal rawClipY = startAlong + (endAlong - startAlong) * p01;
        const qreal extraH = curH - (trigSpan + (openH - trigSpan) * p01);
        clipY = rawClipY - extraH * 0.5;

        maskX = (m_edge == QLatin1String("left")) ? (barThickness + edgeGap) : (depth - barThickness - openW - edgeGap);
        maskY = restAlong;
        maskW = openW;
        maskH = openH;

        blobY = clipY - hugNeckStart;
        blobH = std::max<qreal>(0.0, curH + hugNeckStart + hugNeckEnd);
        if (m_edge == QLatin1String("left")) {
            blobX = clipX - neck;
            blobW = (curW > 0.0 || pGrowth > 0.004) ? std::max<qreal>(0.0, curW + neck - burial) : 0.0;
        } else {
            blobX = clipX + burial;
            blobW = (curW > 0.0 || pGrowth > 0.004) ? std::max<qreal>(0.0, curW + neck - burial) : 0.0;
        }
    }

    const qreal hugStartFactor = (m_weldToBar && newHugStart) ? (1.0 - hugRamp) : 1.0;
    const qreal hugEndFactor = (m_weldToBar && newHugEnd) ? (1.0 - hugRamp) : 1.0;

    const qreal tl = (m_weldToBar && (m_edge == QLatin1String("top") || m_edge == QLatin1String("left"))) ? 0.0 : (cardRadius * hugStartFactor);
    const qreal tr = (m_weldToBar && (m_edge == QLatin1String("top") || m_edge == QLatin1String("right"))) ? 0.0 : (cardRadius * (vertical ? hugStartFactor : hugEndFactor));
    const qreal bl = (m_weldToBar && (m_edge == QLatin1String("bottom") || m_edge == QLatin1String("left"))) ? 0.0 : (cardRadius * (vertical ? hugEndFactor : hugStartFactor));
    const qreal br = (m_weldToBar && (m_edge == QLatin1String("bottom") || m_edge == QLatin1String("right"))) ? 0.0 : (cardRadius * hugEndFactor);

    const bool newVisible = (pGrowth > 0.004 && openW > 0.0 && openH > 0.0);
    const QRectF newClip(clipX, clipY, curW, curH);
    const QRectF newBlob = newVisible ? QRectF(blobX, blobY, blobW, blobH) : QRectF();
    const QRectF newMask(maskX, maskY, maskW, maskH);
    const QVector4D newRadii(static_cast<float>(tr), static_cast<float>(br), static_cast<float>(bl), static_cast<float>(tl));

    if (m_visible == newVisible &&
        m_hugStart == newHugStart &&
        m_hugEnd == newHugEnd &&
        fuzzyRectEq(m_clipRect, newClip) &&
        fuzzyRectEq(m_blobRect, newBlob) &&
        fuzzyRectEq(m_maskRect, newMask) &&
        fuzzyVec4Eq(m_radii, newRadii)) {
        return;
    }

    m_visible = newVisible;
    m_hugStart = newHugStart;
    m_hugEnd = newHugEnd;
    m_clipRect = newClip;
    m_blobRect = newBlob;
    m_maskRect = newMask;
    m_radii = newRadii;
    emit geometryChanged();
}

} // namespace asura::liquid
