#pragma once

#include <QColor>
#include <QRectF>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QVector4D>

namespace asura::liquid {

struct LiquidUniforms {
    QColor fillColor;
    QColor borderColor;
    float width = 1.0f;
    float height = 1.0f;
    float smoothK = 0.0f;
    float meltStyle = 0.0f; // 0 = organic, 1 = circular
    float borderWidth = 0.0f;
    float wallK = 0.0f;

    float barRect[3][4] = {};
    float barRadii[3][4] = {};
    float cardRect[2][4] = {};
    float cardRadii[2][4] = {};
    float cardInvDeform[2][4] = {{1, 0, 0, 1}, {1, 0, 0, 1}};
    float cardPivot[2][4] = {{0, 0, 1, 0}, {0, 0, 1, 0}};
    float wallRect[3][4] = {};
};

class LiquidMaterialShader : public QSGMaterialShader {
public:
    LiquidMaterialShader();
    bool updateUniformData(RenderState& state, QSGMaterial* newMaterial, QSGMaterial* oldMaterial) override;
};

class LiquidMaterial : public QSGMaterial {
public:
    LiquidMaterial();
    QSGMaterialType* type() const override;
    QSGMaterialShader* createShader(QSGRendererInterface::RenderMode renderMode) const override;
    int compare(const QSGMaterial* other) const override;

    LiquidUniforms uniforms;
};

} // namespace asura::liquid
