#pragma once

#include <QObject>
#include <QRectF>
#include <QString>
#include <QVector4D>
#include <QtQml/qqmlregistration.h>

namespace asura::liquid {

class AsuraPopoutLayout : public QObject {
    Q_OBJECT
    QML_ELEMENT

    // Inputs
    Q_PROPERTY(QString edge READ edge WRITE setEdge NOTIFY inputsChanged)
    Q_PROPERTY(qreal span READ span WRITE setSpan NOTIFY inputsChanged)
    Q_PROPERTY(qreal depth READ depth WRITE setDepth NOTIFY inputsChanged)
    Q_PROPERTY(qreal barThickness READ barThickness WRITE setBarThickness NOTIFY inputsChanged)
    Q_PROPERTY(qreal openW READ openW WRITE setOpenW NOTIFY inputsChanged)
    Q_PROPERTY(qreal openH READ openH WRITE setOpenH NOTIFY inputsChanged)
    Q_PROPERTY(qreal alongCenter READ alongCenter WRITE setAlongCenter NOTIFY inputsChanged)
    Q_PROPERTY(qreal prog READ prog WRITE setProg NOTIFY inputsChanged)
    Q_PROPERTY(bool weldToBar READ weldToBar WRITE setWeldToBar NOTIFY inputsChanged)
    Q_PROPERTY(qreal smoothK READ smoothK WRITE setSmoothK NOTIFY inputsChanged)
    Q_PROPERTY(qreal cardRadius READ cardRadius WRITE setCardRadius NOTIFY inputsChanged)
    Q_PROPERTY(qreal edgeGap READ edgeGap WRITE setEdgeGap NOTIFY inputsChanged)
    Q_PROPERTY(qreal edgeInset READ edgeInset WRITE setEdgeInset NOTIFY inputsChanged)
    Q_PROPERTY(qreal minBound READ minBound WRITE setMinBound NOTIFY inputsChanged)
    Q_PROPERTY(qreal maxBound READ maxBound WRITE setMaxBound NOTIFY inputsChanged)
    Q_PROPERTY(bool allowWallHug READ allowWallHug WRITE setAllowWallHug NOTIFY inputsChanged)
    Q_PROPERTY(qreal triggerSpan READ triggerSpan WRITE setTriggerSpan NOTIFY inputsChanged)

    // Outputs (zero-allocation direct C++ properties)
    Q_PROPERTY(bool visible READ visible NOTIFY geometryChanged)
    Q_PROPERTY(bool hugStart READ hugStart NOTIFY geometryChanged)
    Q_PROPERTY(bool hugEnd READ hugEnd NOTIFY geometryChanged)
    Q_PROPERTY(QRectF clipRect READ clipRect NOTIFY geometryChanged)
    Q_PROPERTY(QRectF blobRect READ blobRect NOTIFY geometryChanged)
    Q_PROPERTY(QRectF maskRect READ maskRect NOTIFY geometryChanged)
    Q_PROPERTY(QVector4D radii READ radii NOTIFY geometryChanged)

public:
    explicit AsuraPopoutLayout(QObject* parent = nullptr);

    QString edge() const { return m_edge; }
    void setEdge(const QString& v);

    qreal span() const { return m_span; }
    void setSpan(qreal v);

    qreal depth() const { return m_depth; }
    void setDepth(qreal v);

    qreal barThickness() const { return m_barThickness; }
    void setBarThickness(qreal v);

    qreal openW() const { return m_openW; }
    void setOpenW(qreal v);

    qreal openH() const { return m_openH; }
    void setOpenH(qreal v);

    qreal alongCenter() const { return m_alongCenter; }
    void setAlongCenter(qreal v);

    qreal prog() const { return m_prog; }
    void setProg(qreal v);

    bool weldToBar() const { return m_weldToBar; }
    void setWeldToBar(bool v);

    qreal smoothK() const { return m_smoothK; }
    void setSmoothK(qreal v);

    qreal cardRadius() const { return m_cardRadius; }
    void setCardRadius(qreal v);

    qreal edgeGap() const { return m_edgeGap; }
    void setEdgeGap(qreal v);

    qreal edgeInset() const { return m_edgeInset; }
    void setEdgeInset(qreal v);

    qreal minBound() const { return m_minBound; }
    void setMinBound(qreal v);

    qreal maxBound() const { return m_maxBound; }
    void setMaxBound(qreal v);

    bool allowWallHug() const { return m_allowWallHug; }
    void setAllowWallHug(bool v);

    qreal triggerSpan() const { return m_triggerSpan; }
    void setTriggerSpan(qreal v);

    bool visible() const { return m_visible; }
    bool hugStart() const { return m_hugStart; }
    bool hugEnd() const { return m_hugEnd; }
    QRectF clipRect() const { return m_clipRect; }
    QRectF blobRect() const { return m_blobRect; }
    QRectF maskRect() const { return m_maskRect; }
    QVector4D radii() const { return m_radii; }

    void recompute();

signals:
    void inputsChanged();
    void geometryChanged();

private:
    QString m_edge = QStringLiteral("top");
    qreal m_span = 1920.0;
    qreal m_depth = 1080.0;
    qreal m_barThickness = 36.0;
    qreal m_openW = 360.0;
    qreal m_openH = 360.0;
    qreal m_alongCenter = -1.0;
    qreal m_prog = 0.0;
    bool m_weldToBar = true;
    qreal m_smoothK = 16.0;
    qreal m_cardRadius = 24.0;
    qreal m_edgeGap = 0.0;
    qreal m_edgeInset = 12.0;
    qreal m_minBound = 0.0;
    qreal m_maxBound = 1920.0;
    bool m_allowWallHug = true;
    qreal m_triggerSpan = 96.0;

    bool m_visible = false;
    bool m_hugStart = false;
    bool m_hugEnd = false;
    QRectF m_clipRect;
    QRectF m_blobRect;
    QRectF m_maskRect;
    QVector4D m_radii;
};

} // namespace asura::liquid
