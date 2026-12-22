#include "liquidmaterial.hpp"

#include <cstring>

namespace asura::liquid {

LiquidMaterial::LiquidMaterial() {
    setFlag(Blending, true);
}

QSGMaterialType* LiquidMaterial::type() const {
    static QSGMaterialType s_type;
    return &s_type;
}

QSGMaterialShader* LiquidMaterial::createShader(QSGRendererInterface::RenderMode renderMode) const {
    Q_UNUSED(renderMode);
    return new LiquidMaterialShader();
}

int LiquidMaterial::compare(const QSGMaterial* other) const {
    if (this < other) return -1;
    if (this > other) return 1;
    return 0;
}

LiquidMaterialShader::LiquidMaterialShader() {
    setShaderFileName(VertexStage, QStringLiteral(":/shaders/liquid_blob.vert.qsb"));
    setShaderFileName(FragmentStage, QStringLiteral(":/shaders/liquid_blob.frag.qsb"));
}

bool LiquidMaterialShader::updateUniformData(RenderState& state, QSGMaterial* newMaterial, QSGMaterial* oldMaterial) {
    Q_UNUSED(oldMaterial);
    auto* mat = static_cast<LiquidMaterial*>(newMaterial);
    const auto& u = mat->uniforms;
    QByteArray* buf = state.uniformData();
    if (!buf || buf->size() < 416)
        return false;

    char* dst = buf->data();

    if (state.isMatrixDirty()) {
        const QMatrix4x4 m = state.combinedMatrix();
        std::memcpy(dst + 0, m.constData(), 64);
    }
    if (state.isOpacityDirty()) {
        const float op = state.opacity();
        std::memcpy(dst + 64, &op, 4);
    }

    const float fill[4] = {
        static_cast<float>(u.fillColor.redF()),
        static_cast<float>(u.fillColor.greenF()),
        static_cast<float>(u.fillColor.blueF()),
        static_cast<float>(u.fillColor.alphaF()),
    };
    const float border[4] = {
        static_cast<float>(u.borderColor.redF()),
        static_cast<float>(u.borderColor.greenF()),
        static_cast<float>(u.borderColor.blueF()),
        static_cast<float>(u.borderColor.alphaF()),
    };
    const float surfParams[4] = { u.width, u.height, u.smoothK, u.meltStyle };
    const float bordParams[4] = { u.borderWidth, u.wallK, 0.0f, 0.0f };

    std::memcpy(dst + 80, fill, 16);
    std::memcpy(dst + 96, border, 16);
    std::memcpy(dst + 112, surfParams, 16);
    std::memcpy(dst + 128, bordParams, 16);

    std::memcpy(dst + 144, u.barRect[0], 16);
    std::memcpy(dst + 160, u.barRadii[0], 16);
    std::memcpy(dst + 176, u.barRect[1], 16);
    std::memcpy(dst + 192, u.barRadii[1], 16);
    std::memcpy(dst + 208, u.barRect[2], 16);
    std::memcpy(dst + 224, u.barRadii[2], 16);

    std::memcpy(dst + 240, u.cardRect[0], 16);
    std::memcpy(dst + 256, u.cardRadii[0], 16);
    std::memcpy(dst + 272, u.cardInvDeform[0], 16);
    std::memcpy(dst + 288, u.cardPivot[0], 16);

    std::memcpy(dst + 304, u.cardRect[1], 16);
    std::memcpy(dst + 320, u.cardRadii[1], 16);
    std::memcpy(dst + 336, u.cardInvDeform[1], 16);
    std::memcpy(dst + 352, u.cardPivot[1], 16);

    std::memcpy(dst + 368, u.wallRect[0], 16);
    std::memcpy(dst + 384, u.wallRect[1], 16);
    std::memcpy(dst + 400, u.wallRect[2], 16);

    return true;
}

} // namespace asura::liquid
