import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Effects
import qs.Asura

// Native Edit Mode card surround inspired by ii-p3drovfx/EditModeCard.qml:
// Draws the blurred live wallpaper backdrop + subtle M3 dim + outer drop shadow
// and cuts out the shrunk desktop's exact rounded rectangle via an inverted OpacityMask.
Item {
    id: cardRoot

    property Item wallpaperLayer: null
    property rect card: Qt.rect(0, 0, cardRoot.width, cardRoot.height)
    property real cardRadius: 0

    // Half-pixel inward mask bleed eliminates subpixel bright seams along fractional scaled edges
    readonly property real maskBleed: -0.5

    Item {
        id: surround
        anchors.fill: parent

        layer.enabled: true
        layer.smooth: true
        layer.mipmap: true
        layer.effect: OpacityMask {
            maskSource: cardShapeMask
            invert: true
        }

        Loader {
            anchors.fill: parent
            active: cardRoot.wallpaperLayer !== null
            sourceComponent: MultiEffect {
                source: cardRoot.wallpaperLayer
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 64
                blur: 0.88
            }
        }

        // Subtle dark M3 veil so the desktop card reads clearly as the lit surface
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Colors.m3SurfaceContainerLowest, 0.62)
        }

        // Shadow reference geometry (not painted directly)
        Rectangle {
            id: cardShape
            x: cardRoot.card.x
            y: cardRoot.card.y
            width: cardRoot.card.width
            height: cardRoot.card.height
            radius: cardRoot.cardRadius
            color: "transparent"
            visible: false
        }

        // Soft ambient lift shadow around the shrunk desktop card (interior removed by inverted mask)
        RectangularShadow {
            anchors.fill: cardShape
            radius: cardShape.radius
            blur: 42
            spread: 4
            offset: Qt.vector2d(0, 0)
            color: Qt.rgba(0, 0, 0, 0.56)
            cached: true
        }
    }

    Item {
        id: cardShapeMask
        anchors.fill: parent
        visible: false

        Rectangle {
            x: cardRoot.card.x - cardRoot.maskBleed
            y: cardRoot.card.y - cardRoot.maskBleed
            width: cardRoot.card.width + cardRoot.maskBleed * 2
            height: cardRoot.card.height + cardRoot.maskBleed * 2
            radius: cardRoot.cardRadius
            color: "white"
            antialiasing: true
        }
    }
}

