#include "liquidsurfaceitem.hpp"

#include <QMetaObject>
#include <QSGGeometry>
#include <QSGGeometryNode>
#include <algorithm>
#include <cmath>

#include "liquidmaterial.hpp"

namespace asura::liquid {

namespace {
inline void writeLocalRect(const QRectF& r, float ox, float oy, float out[4]) {
    if (r.width() <= 0.5 || r.height() <= 0.5) {
        out[0] = out[1] = out[2] = out[3] = 0.0f;
        return;
    }
    out[0] = static_cast<float>(r.x()) - ox;
    out[1] = static_cast<float>(r.y()) - oy;
    out[2] = static_cast<float>(r.width());
    out[3] = static_cast<float>(r.height());
}

inline void writeVec4(const QVector4D& v, float out[4]) {
    out[0] = v.x();
    out[1] = v.y();
    out[2] = v.z();
    out[3] = v.w();
}
} // namespace

AsuraLiquidSurface::AsuraLiquidSurface(QQuickItem* parent)
    : QQuickItem(parent) {
    setFlag(ItemHasContents, true);
}

void AsuraLiquidSurface::markDirty() {
    emit changed();
    update();
}

void AsuraLiquidSurface::setFillColor(const QColor& c) { if (m_fillColor != c) { m_fillColor = c; markDirty(); } }
void AsuraLiquidSurface::setSurfaceOpacity(qreal v) { if (std::abs(m_surfaceOpacity - v) > 1e-4) { m_surfaceOpacity = v; markDirty(); } }
void AsuraLiquidSurface::setBorderColor(const QColor& c) { if (m_borderColor != c) { m_borderColor = c; markDirty(); } }
void AsuraLiquidSurface::setBorderWidth(qreal v) { if (std::abs(m_borderWidth - v) > 1e-4) { m_borderWidth = v; markDirty(); } }
void AsuraLiquidSurface::setBarThickness(qreal v) { if (std::abs(m_barThickness - v) > 1e-4) { m_barThickness = v; markDirty(); } }
void AsuraLiquidSurface::setMeltEnabled(bool v) { if (m_meltEnabled != v) { m_meltEnabled = v; markDirty(); } }
void AsuraLiquidSurface::setSmoothK(qreal v) { if (std::abs(m_smoothK - v) > 1e-4) { m_smoothK = v; markDirty(); } }
void AsuraLiquidSurface::setMeltStyle(const QString& v) { if (m_meltStyle != v) { m_meltStyle = v; markDirty(); } }

void AsuraLiquidSurface::setPhysicsEnabled(bool v) { if (m_physicsEnabled != v) { m_physicsEnabled = v; markDirty(); } }
void AsuraLiquidSurface::setDeformAmount(qreal v) { if (std::abs(m_deformAmount - v) > 1e-4) { m_deformAmount = v; markDirty(); } }
void AsuraLiquidSurface::setStiffness(qreal v) { if (std::abs(m_stiffness - v) > 1e-4) { m_stiffness = v; markDirty(); } }
void AsuraLiquidSurface::setDamping(qreal v) { if (std::abs(m_damping - v) > 1e-4) { m_damping = v; markDirty(); } }

void AsuraLiquidSurface::setBar0Rect(const QRectF& r) { if (m_barRect[0] != r) { m_barRect[0] = r; markDirty(); } }
void AsuraLiquidSurface::setBar0Radii(const QVector4D& v) { if (m_barRadii[0] != v) { m_barRadii[0] = v; markDirty(); } }
void AsuraLiquidSurface::setBar1Rect(const QRectF& r) { if (m_barRect[1] != r) { m_barRect[1] = r; markDirty(); } }
void AsuraLiquidSurface::setBar1Radii(const QVector4D& v) { if (m_barRadii[1] != v) { m_barRadii[1] = v; markDirty(); } }
void AsuraLiquidSurface::setBar2Rect(const QRectF& r) { if (m_barRect[2] != r) { m_barRect[2] = r; markDirty(); } }
void AsuraLiquidSurface::setBar2Radii(const QVector4D& v) { if (m_barRadii[2] != v) { m_barRadii[2] = v; markDirty(); } }

void AsuraLiquidSurface::setCard0Rect(const QRectF& r) { if (m_cardRect[0] != r) { m_cardRect[0] = r; markDirty(); } }
void AsuraLiquidSurface::setCard0Radii(const QVector4D& v) { if (m_cardRadii[0] != v) { m_cardRadii[0] = v; markDirty(); } }
void AsuraLiquidSurface::setCard1Rect(const QRectF& r) { if (m_cardRect[1] != r) { m_cardRect[1] = r; markDirty(); } }
void AsuraLiquidSurface::setCard1Radii(const QVector4D& v) { if (m_cardRadii[1] != v) { m_cardRadii[1] = v; markDirty(); } }

void AsuraLiquidSurface::setWall0Rect(const QRectF& r) { if (m_wallRect[0] != r) { m_wallRect[0] = r; markDirty(); } }
void AsuraLiquidSurface::setWall1Rect(const QRectF& r) { if (m_wallRect[1] != r) { m_wallRect[1] = r; markDirty(); } }
void AsuraLiquidSurface::setWall2Rect(const QRectF& r) { if (m_wallRect[2] != r) { m_wallRect[2] = r; markDirty(); } }

QSGNode* AsuraLiquidSurface::updatePaintNode(QSGNode* oldNode, UpdatePaintNodeData*) {
    auto* node = static_cast<QSGGeometryNode*>(oldNode);
    LiquidMaterial* material = nullptr;

    if (!node) {
        node = new QSGGeometryNode();
        auto* geom = new QSGGeometry(QSGGeometry::defaultAttributes_TexturedPoint2D(), 4);
        geom->setDrawingMode(QSGGeometry::DrawTriangleStrip);
        node->setGeometry(geom);
        node->setFlag(QSGNode::OwnsGeometry);

        material = new LiquidMaterial();
        node->setMaterial(material);
        node->setFlag(QSGNode::OwnsMaterial);
    } else {
        material = static_cast<LiquidMaterial*>(node->material());
    }

    const float itemW = std::max(1.0f, static_cast<float>(width()));
    const float itemH = std::max(1.0f, static_cast<float>(height()));
    const float ox = static_cast<float>(x());
    const float oy = static_cast<float>(y());
    const float smoothK = m_meltEnabled ? std::max(0.0f, static_cast<float>(m_smoothK)) : 0.0f;
    const float wallK = m_meltEnabled
        ? std::min(smoothK, std::max(4.0f, static_cast<float>(m_barThickness) - 2.0f))
        : 0.0f;
    const float op = std::clamp(static_cast<float>(m_surfaceOpacity), 0.0f, 1.0f);

    auto& u = material->uniforms;
    u.fillColor = QColor::fromRgbF(m_fillColor.redF(), m_fillColor.greenF(), m_fillColor.blueF(), op);
    u.borderColor = QColor::fromRgbF(m_borderColor.redF(), m_borderColor.greenF(), m_borderColor.blueF(), m_borderColor.alphaF() * op);
    u.width = itemW;
    u.height = itemH;
    u.smoothK = smoothK;
    u.meltStyle = (m_meltStyle == QLatin1String("circular")) ? 1.0f : 0.0f;
    u.borderWidth = std::max(0.0f, static_cast<float>(m_borderWidth));
    u.wallK = wallK;

    for (int i = 0; i < 3; ++i) {
        writeLocalRect(m_barRect[i], ox, oy, u.barRect[i]);
        writeVec4(m_barRadii[i], u.barRadii[i]);
        writeLocalRect(m_wallRect[i], ox, oy, u.wallRect[i]);
    }

    // Step render-thread spring tensor physics for card0 & card1 (deforms ONLY the SDF liquid blob!)
    bool anySpringActive = false;
    const float deformAmt = m_physicsEnabled ? static_cast<float>(m_deformAmount) : 0.0f;
    const float stiff = static_cast<float>(m_stiffness);
    const float damp = static_cast<float>(m_damping);

    for (int i = 0; i < 2; ++i) {
        writeLocalRect(m_cardRect[i], ox, oy, u.cardRect[i]);
        writeVec4(m_cardRadii[i], u.cardRadii[i]);

        auto& tr = m_cardSprings[i];
        const bool cardVisible = (u.cardRect[i][2] > 0.5f && u.cardRect[i][3] > 0.5f);
        if (!cardVisible || deformAmt <= 0.0005f) {
            tr.tensor.reset();
            tr.hasPrev = false;
            u.cardInvDeform[i][0] = 1.0f;
            u.cardInvDeform[i][1] = 0.0f;
            u.cardInvDeform[i][2] = 0.0f;
            u.cardInvDeform[i][3] = 1.0f;
            u.cardPivot[i][0] = 0.0f;
            u.cardPivot[i][1] = 0.0f;
            u.cardPivot[i][2] = 1.0f;
            u.cardPivot[i][3] = 0.0f;
            continue;
        }

        const float cx = u.cardRect[i][0] + u.cardRect[i][2] * 0.5f;
        const float cy = u.cardRect[i][1] + u.cardRect[i][3] * 0.5f;
        const float cw = u.cardRect[i][2];
        const float ch = u.cardRect[i][3];

        if (!tr.hasPrev) {
            tr.prevCx = cx;
            tr.prevCy = cy;
            tr.prevW = cw;
            tr.prevH = ch;
            tr.hasPrev = true;
            tr.timer.start();
        } else {
            const float dt = std::clamp(static_cast<float>(tr.timer.restart()) * 0.001f, 0.001f, 0.1f);
            const float rawVx = (cx - tr.prevCx) / dt;
            const float rawVy = (cy - tr.prevCy) / dt;
            const float expVx = ((cw - tr.prevW) / dt) * 0.30f;
            const float expVy = ((ch - tr.prevH) / dt) * 0.30f;
            const float velX = rawVx + (std::abs(rawVx) > 20.0f ? 0.0f : expVx);
            const float velY = rawVy + (std::abs(rawVy) > 20.0f ? 0.0f : expVy);

            tr.prevCx = cx;
            tr.prevCy = cy;
            tr.prevW = cw;
            tr.prevH = ch;

            if (tr.tensor.step(velX, velY, dt, deformAmt, stiff, damp)) {
                anySpringActive = true;
            }
        }

        const float minEig = tr.tensor.computeInverse(u.cardInvDeform[i]);
        u.cardPivot[i][0] = cx;
        u.cardPivot[i][1] = cy;
        u.cardPivot[i][2] = minEig;
        u.cardPivot[i][3] = tr.tensor.active ? 1.0f : 0.0f;
    }

    // Build a single tight padded union quad around all active shapes (zero double-blending, minimal GPU pixels!)
    float minX = itemW, minY = itemH, maxX = 0.0f, maxY = 0.0f;
    bool hasAny = false;
    const float pad = smoothK + 12.0f;

    auto includeRect = [&](const float r[4]) {
        if (r[2] <= 0.5f || r[3] <= 0.5f) return;
        hasAny = true;
        minX = std::min(minX, r[0] - pad);
        minY = std::min(minY, r[1] - pad);
        maxX = std::max(maxX, r[0] + r[2] + pad);
        maxY = std::max(maxY, r[1] + r[3] + pad);
    };

    for (int i = 0; i < 3; ++i) includeRect(u.barRect[i]);
    for (int i = 0; i < 2; ++i) includeRect(u.cardRect[i]);

    if (!hasAny) {
        minX = minY = maxX = maxY = 0.0f;
    } else {
        minX = std::clamp(minX, 0.0f, itemW);
        minY = std::clamp(minY, 0.0f, itemH);
        maxX = std::clamp(maxX, 0.0f, itemW);
        maxY = std::clamp(maxY, 0.0f, itemH);
    }

    auto* verts = node->geometry()->vertexDataAsTexturedPoint2D();
    verts[0].set(minX, minY, 0.0f, 0.0f);
    verts[1].set(minX, maxY, 0.0f, 1.0f);
    verts[2].set(maxX, minY, 1.0f, 0.0f);
    verts[3].set(maxX, maxY, 1.0f, 1.0f);

    node->markDirty(QSGNode::DirtyGeometry | QSGNode::DirtyMaterial);

    if (anySpringActive) {
        QMetaObject::invokeMethod(this, &QQuickItem::update, Qt::QueuedConnection);
    }

    return node;
}

} // namespace asura::liquid
