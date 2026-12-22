#pragma once

#include <QColor>
#include <QElapsedTimer>
#include <QQuickItem>
#include <QRectF>
#include <QString>
#include <QVector4D>
#include <QtQml/qqmlregistration.h>

#include "springtensor.hpp"

namespace asura::liquid {

class AsuraLiquidSurface : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QColor fillColor READ fillColor WRITE setFillColor NOTIFY changed)
    Q_PROPERTY(qreal surfaceOpacity READ surfaceOpacity WRITE setSurfaceOpacity NOTIFY changed)
    Q_PROPERTY(QColor borderColor READ borderColor WRITE setBorderColor NOTIFY changed)
    Q_PROPERTY(qreal borderWidth READ borderWidth WRITE setBorderWidth NOTIFY changed)
    Q_PROPERTY(qreal barThickness READ barThickness WRITE setBarThickness NOTIFY changed)
    Q_PROPERTY(bool meltEnabled READ meltEnabled WRITE setMeltEnabled NOTIFY changed)
    Q_PROPERTY(qreal smoothK READ smoothK WRITE setSmoothK NOTIFY changed)
    Q_PROPERTY(QString meltStyle READ meltStyle WRITE setMeltStyle NOTIFY changed)

    Q_PROPERTY(bool physicsEnabled READ physicsEnabled WRITE setPhysicsEnabled NOTIFY changed)
    Q_PROPERTY(qreal deformAmount READ deformAmount WRITE setDeformAmount NOTIFY changed)
    Q_PROPERTY(qreal stiffness READ stiffness WRITE setStiffness NOTIFY changed)
    Q_PROPERTY(qreal damping READ damping WRITE setDamping NOTIFY changed)

    Q_PROPERTY(QRectF bar0Rect READ bar0Rect WRITE setBar0Rect NOTIFY changed)
    Q_PROPERTY(QVector4D bar0Radii READ bar0Radii WRITE setBar0Radii NOTIFY changed)
    Q_PROPERTY(QRectF bar1Rect READ bar1Rect WRITE setBar1Rect NOTIFY changed)
    Q_PROPERTY(QVector4D bar1Radii READ bar1Radii WRITE setBar1Radii NOTIFY changed)
    Q_PROPERTY(QRectF bar2Rect READ bar2Rect WRITE setBar2Rect NOTIFY changed)
    Q_PROPERTY(QVector4D bar2Radii READ bar2Radii WRITE setBar2Radii NOTIFY changed)

    Q_PROPERTY(QRectF card0Rect READ card0Rect WRITE setCard0Rect NOTIFY changed)
    Q_PROPERTY(QVector4D card0Radii READ card0Radii WRITE setCard0Radii NOTIFY changed)
    Q_PROPERTY(QRectF card1Rect READ card1Rect WRITE setCard1Rect NOTIFY changed)
    Q_PROPERTY(QVector4D card1Radii READ card1Radii WRITE setCard1Radii NOTIFY changed)

    Q_PROPERTY(QRectF wall0Rect READ wall0Rect WRITE setWall0Rect NOTIFY changed)
    Q_PROPERTY(QRectF wall1Rect READ wall1Rect WRITE setWall1Rect NOTIFY changed)
    Q_PROPERTY(QRectF wall2Rect READ wall2Rect WRITE setWall2Rect NOTIFY changed)

public:
    explicit AsuraLiquidSurface(QQuickItem* parent = nullptr);

    QColor fillColor() const { return m_fillColor; }
    void setFillColor(const QColor& c);
    qreal surfaceOpacity() const { return m_surfaceOpacity; }
    void setSurfaceOpacity(qreal v);
    QColor borderColor() const { return m_borderColor; }
    void setBorderColor(const QColor& c);
    qreal borderWidth() const { return m_borderWidth; }
    void setBorderWidth(qreal v);
    qreal barThickness() const { return m_barThickness; }
    void setBarThickness(qreal v);
    bool meltEnabled() const { return m_meltEnabled; }
    void setMeltEnabled(bool v);
    qreal smoothK() const { return m_smoothK; }
    void setSmoothK(qreal v);
    QString meltStyle() const { return m_meltStyle; }
    void setMeltStyle(const QString& v);

    bool physicsEnabled() const { return m_physicsEnabled; }
    void setPhysicsEnabled(bool v);
    qreal deformAmount() const { return m_deformAmount; }
    void setDeformAmount(qreal v);
    qreal stiffness() const { return m_stiffness; }
    void setStiffness(qreal v);
    qreal damping() const { return m_damping; }
    void setDamping(qreal v);

    QRectF bar0Rect() const { return m_barRect[0]; }
    void setBar0Rect(const QRectF& r);
    QVector4D bar0Radii() const { return m_barRadii[0]; }
    void setBar0Radii(const QVector4D& v);
    QRectF bar1Rect() const { return m_barRect[1]; }
    void setBar1Rect(const QRectF& r);
    QVector4D bar1Radii() const { return m_barRadii[1]; }
    void setBar1Radii(const QVector4D& v);
    QRectF bar2Rect() const { return m_barRect[2]; }
    void setBar2Rect(const QRectF& r);
    QVector4D bar2Radii() const { return m_barRadii[2]; }
    void setBar2Radii(const QVector4D& v);

    QRectF card0Rect() const { return m_cardRect[0]; }
    void setCard0Rect(const QRectF& r);
    QVector4D card0Radii() const { return m_cardRadii[0]; }
    void setCard0Radii(const QVector4D& v);
    QRectF card1Rect() const { return m_cardRect[1]; }
    void setCard1Rect(const QRectF& r);
    QVector4D card1Radii() const { return m_cardRadii[1]; }
    void setCard1Radii(const QVector4D& v);

    QRectF wall0Rect() const { return m_wallRect[0]; }
    void setWall0Rect(const QRectF& r);
    QRectF wall1Rect() const { return m_wallRect[1]; }
    void setWall1Rect(const QRectF& r);
    QRectF wall2Rect() const { return m_wallRect[2]; }
    void setWall2Rect(const QRectF& r);

signals:
    void changed();

protected:
    QSGNode* updatePaintNode(QSGNode* oldNode, UpdatePaintNodeData* data) override;

private:
    struct CardSpringTracker {
        SpringTensor tensor;
        QElapsedTimer timer;
        bool hasPrev = false;
        float prevCx = 0.0f;
        float prevCy = 0.0f;
        float prevW = 0.0f;
        float prevH = 0.0f;
    };

    void markDirty();

    QColor m_fillColor = Qt::black;
    qreal m_surfaceOpacity = 1.0;
    QColor m_borderColor = QColor(255, 255, 255, 70);
    qreal m_borderWidth = 1.0;
    qreal m_barThickness = 36.0;
    bool m_meltEnabled = true;
    qreal m_smoothK = 16.0;
    QString m_meltStyle = QStringLiteral("organic");

    bool m_physicsEnabled = true;
    qreal m_deformAmount = 0.06;
    qreal m_stiffness = 280.0;
    qreal m_damping = 18.0;

    QRectF m_barRect[3];
    QVector4D m_barRadii[3];
    QRectF m_cardRect[2];
    QVector4D m_cardRadii[2];
    QRectF m_wallRect[3];

    CardSpringTracker m_cardSprings[2];
};

} // namespace asura::liquid
