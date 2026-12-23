import QtQuick
import qs.Asura
import qs.Services
import "SpectrumWidgetConfig.js" as SpectrumConfig

// Standalone Ryoku-inspired Audio Spectrum Desktop Widget.
// Uses asymmetric one-pole attack/decay easing, gravity peak caps, optional
// center-out mirroring, and a multi-stop Material You color ramp.
Item {
    id: specRoot

    property string widgetMode: "default"
    property var widgetOptions: ({})
    property real widgetScale: 1.0
    property bool previewMode: false

    readonly property var resolvedConfig: SpectrumConfig.normalizeSpectrumOptions(widgetOptions)
    readonly property string specStyle: resolvedConfig.style
    readonly property string edgeMode: resolvedConfig.edge
    readonly property bool isEdgeDocked: edgeMode !== "none" && !isPolar
    readonly property bool growFlipped: edgeMode === "top" || edgeMode === "right"
    readonly property bool isVertical: resolvedConfig.orientation === "vertical"
    readonly property bool isPolar: specStyle === "radial"
    readonly property bool mirror: resolvedConfig.mirror
    readonly property bool peakCaps: resolvedConfig.peakCaps
    readonly property bool hideWhenIdle: resolvedConfig.hideWhenIdle
    readonly property real spectrumOpacity: resolvedConfig.spectrumOpacity
    readonly property real s: isNaN(widgetScale) ? 1.0 : Math.max(0.15, widgetScale)

    readonly property int bandCount: {
        if (resolvedConfig.barCount > 0)
            return resolvedConfig.barCount;
        if (isPolar) return 36;
        if (isEdgeDocked && !previewMode) {
            var span = isVertical ? height : width;
            if (span > 200)
                return Math.max(36, Math.min(72, Math.round(span / (specStyle === "segments" ? 28 : 22))));
        }
        return specStyle === "segments" ? 20 : 28;
    }

    // Coerced Material You mini-palette (driven by widget's chosen colorTone: primary / light / dark)
    readonly property string colorTone: (widgetOptions && widgetOptions.colorTone) ? String(widgetOptions.colorTone) : "primary"
    readonly property var widgetPal: DesktopWidgetService.resolveWidgetPalette(colorTone)
    readonly property color _priCol: widgetPal.inkAccent
    readonly property color _secCol: widgetPal.surfaceContainer
    readonly property color _txtCol: widgetPal.inkPrimary

    readonly property bool audioActive: !previewMode && (CavaService.isPlaying || CavaService.audioSignalActive)
    readonly property bool demoActive: previewMode || (DesktopWidgetService.diyModeActive && !audioActive)
    readonly property bool shouldHide: !previewMode && !DesktopWidgetService.diyModeActive && hideWhenIdle && !audioActive && maxEnergy < 0.015

    opacity: shouldHide ? 0.0 : 1.0
    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

    property var levels: []
    property var peaks: []
    property real maxEnergy: 0
    property real demoPhase: 1.35
    property bool _registeredConsumer: false

    function _ensureArrays(n) {
        if (levels.length === n && peaks.length === n)
            return;
        var lv = [];
        var pk = [];
        var seed = SpectrumConfig.syntheticBands(n, demoPhase, mirror);
        for (var i = 0; i < n; i++) {
            var v = (previewMode || demoActive) ? seed[i] : 0;
            lv.push(v);
            pk.push(Math.min(1.0, v + 0.08));
        }
        levels = lv;
        peaks = pk;
    }

    function _colorAt(t) {
        var u = Math.max(0, Math.min(1, t));
        // Smooth 3-stop Material You ramp: deep primary -> vibrant primary -> luminous pastel highlight
        var c0 = Qt.rgba(_priCol.r * 0.72 + 0.06, _priCol.g * 0.78 + 0.08, _priCol.b * 0.95 + 0.05, 1.0);
        var c1 = _priCol;
        var c2 = Qt.rgba(_priCol.r * 0.42 + _txtCol.r * 0.58, _priCol.g * 0.42 + _txtCol.g * 0.58, _priCol.b * 0.42 + _txtCol.b * 0.58, 1.0);
        var a, b, f;
        if (u < 0.5) {
            a = c0; b = c1; f = u * 2.0;
        } else {
            a = c1; b = c2; f = (u - 0.5) * 2.0;
        }
        return Qt.rgba(
            a.r + (b.r - a.r) * f,
            a.g + (b.g - a.g) * f,
            a.b + (b.b - a.b) * f,
            1.0
        );
    }

    function _stepFrame(dt) {
        var n = bandCount;
        _ensureArrays(n);

        var targets;
        if (demoActive) {
            demoPhase += dt * 1.15;
            targets = SpectrumConfig.syntheticBands(n, demoPhase, mirror);
        } else if (audioActive && CavaService.bars && CavaService.bars.length > 0) {
            var ceil = Math.max(1000, Number(CavaService.normalizationCeiling || 100000));
            var rawNorm = [];
            for (var r = 0; r < CavaService.bars.length; r++) {
                // Gentle perceptual power curve (Ryoku-style punchy mids/lows)
                var lin = Math.max(0, Math.min(1, Number(CavaService.bars[r] || 0) / ceil));
                rawNorm.push(Math.pow(lin, 0.76));
            }
            var resampled = SpectrumConfig.resample(rawNorm, n);
            targets = new Array(n);
            for (var m = 0; m < n; m++) {
                targets[m] = resampled[SpectrumConfig.srcIndex(m, n, mirror)];
            }
        } else {
            targets = new Array(n);
            for (var z = 0; z < n; z++) targets[z] = 0;
        }

        var nextLv = levels.slice();
        var nextPk = peaks.slice();
        var peakMax = 0;
        var attackTau = 0.032;
        var decayTau = 0.16;
        var peakFall = 0.52 * dt;

        for (var i = 0; i < n; i++) {
            var lv = SpectrumConfig.easeLevel(nextLv[i], targets[i], dt, attackTau, decayTau);
            if (lv < 0.002) lv = 0;
            nextLv[i] = lv;
            if (lv > peakMax) peakMax = lv;

            var pk = nextPk[i];
            if (lv >= pk) {
                pk = lv;
            } else {
                pk = Math.max(lv, pk - peakFall);
            }
            nextPk[i] = pk;
        }

        levels = nextLv;
        peaks = nextPk;
        maxEnergy = peakMax;
        specCanvas.requestPaint();
    }

    Component.onCompleted: {
        _ensureArrays(bandCount);
        if (!previewMode) {
            CavaService.registerConsumer();
            _registeredConsumer = true;
        }
        Qt.callLater(function() { specCanvas.requestPaint(); });
    }

    Component.onDestruction: {
        if (_registeredConsumer) {
            CavaService.unregisterConsumer();
            _registeredConsumer = false;
        }
    }

    onBandCountChanged: { _ensureArrays(bandCount); specCanvas.requestPaint(); }
    onSpecStyleChanged: specCanvas.requestPaint()
    onEdgeModeChanged: specCanvas.requestPaint()
    onIsVerticalChanged: specCanvas.requestPaint()
    onMirrorChanged: {
        if (previewMode) {
            levels = SpectrumConfig.syntheticBands(bandCount, demoPhase, mirror);
            var pk = [];
            for (var i = 0; i < levels.length; i++) pk.push(Math.min(1.0, levels[i] + 0.08));
            peaks = pk;
        }
        specCanvas.requestPaint();
    }
    onPeakCapsChanged: specCanvas.requestPaint()
    on_PriColChanged: specCanvas.requestPaint()
    on_TxtColChanged: specCanvas.requestPaint()

    // 60 FPS reactive frame loop (automatically paused when idle or in static tray preview)
    Timer {
        interval: 16
        running: !specRoot.previewMode && specRoot.visible && (specRoot.audioActive || specRoot.demoActive || specRoot.maxEnergy > 0.004)
        repeat: true
        onTriggered: specRoot._stepFrame(0.016)
    }

    Canvas {
        id: specCanvas
        anchors.fill: parent
        opacity: specRoot.spectrumOpacity
        antialiasing: true
        smooth: true
        renderTarget: Canvas.Image
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function _roundRect(ctx, x, y, w, h, r) {
            var rr = Math.max(0, Math.min(r, Math.min(w, h) * 0.5));
            ctx.beginPath();
            ctx.moveTo(x + rr, y);
            ctx.lineTo(x + w - rr, y);
            ctx.quadraticCurveTo(x + w, y, x + w, y + rr);
            ctx.lineTo(x + w, y + h - rr);
            ctx.quadraticCurveTo(x + w, y + h, x + w - rr, y + h);
            ctx.lineTo(x + rr, y + h);
            ctx.quadraticCurveTo(x, y + h, x, y + h - rr);
            ctx.lineTo(x, y + rr);
            ctx.quadraticCurveTo(x, y, x + rr, y);
            ctx.closePath();
        }

        onPaint: {
            var ctx = getContext("2d");
            if (!ctx || width <= 4 || height <= 4)
                return;
            ctx.reset();
            ctx.clearRect(0, 0, width, height);

            var n = specRoot.levels.length;
            if (n <= 0)
                return;

            var style = specRoot.specStyle;
            var vert = specRoot.isVertical;
            var flipped = specRoot.growFlipped;
            var sc = specRoot.s;
            var pad = specRoot.isEdgeDocked ? 0 : Math.max(3, Math.round(6 * sc));
            var innerW = Math.max(8, width - pad * 2);
            var innerH = Math.max(8, height - pad * 2);

            // Mirror canvas across the growth axis when docked to Top (grow down) or Right (grow left)
            if (flipped && style !== "radial") {
                ctx.save();
                if (!vert) {
                    ctx.translate(0, height);
                    ctx.scale(1, -1);
                } else {
                    ctx.translate(width, 0);
                    ctx.scale(-1, 1);
                }
            }

            // -----------------------------------------------------------------
            // STYLE 6: RADIAL — Polar circular spectrum ring
            // -----------------------------------------------------------------
            if (style === "radial") {
                var cx = width * 0.5;
                var cy = height * 0.5;
                var outerR = Math.min(innerW, innerH) * 0.5;
                var innerR = outerR * 0.42;
                var maxRay = Math.max(4, outerR - innerR - Math.max(2, 3 * sc));

                // Subtle inner halo ring
                ctx.beginPath();
                ctx.arc(cx, cy, innerR - Math.max(1, 2 * sc), 0, Math.PI * 2);
                ctx.strokeStyle = Qt.alpha(specRoot._priCol, 0.24).toString();
                ctx.lineWidth = Math.max(1, 1.8 * sc);
                ctx.stroke();

                var barThick = Math.max(1.8, (2 * Math.PI * innerR / n) * 0.56);
                ctx.lineCap = "round";

                for (var ri = 0; ri < n; ri++) {
                    var ang = (ri / n) * Math.PI * 2 - Math.PI * 0.5;
                    var lvR = Math.max(0.05, specRoot.levels[ri] || 0);
                    var rayLen = Math.max(barThick, lvR * maxRay);
                    var colR = specRoot._colorAt(ri / Math.max(1, n - 1));

                    var x0 = cx + Math.cos(ang) * innerR;
                    var y0 = cy + Math.sin(ang) * innerR;
                    var x1 = cx + Math.cos(ang) * (innerR + rayLen);
                    var y1 = cy + Math.sin(ang) * (innerR + rayLen);

                    // Soft glow stroke
                    ctx.beginPath();
                    ctx.moveTo(x0, y0);
                    ctx.lineTo(x1, y1);
                    ctx.strokeStyle = Qt.alpha(colR, 0.24).toString();
                    ctx.lineWidth = barThick * 1.9;
                    ctx.stroke();

                    // Crisp bar stroke
                    ctx.beginPath();
                    ctx.moveTo(x0, y0);
                    ctx.lineTo(x1, y1);
                    ctx.strokeStyle = colR.toString();
                    ctx.lineWidth = barThick;
                    ctx.stroke();

                    if (specRoot.peakCaps) {
                        var pkR = Math.max(lvR, specRoot.peaks[ri] || 0);
                        var pkDist = innerR + Math.max(barThick, pkR * maxRay) + Math.max(2.5, 4 * sc);
                        ctx.beginPath();
                        ctx.arc(cx + Math.cos(ang) * pkDist, cy + Math.sin(ang) * pkDist, Math.max(1.2, barThick * 0.42), 0, Math.PI * 2);
                        ctx.fillStyle = Qt.alpha(specRoot._txtCol, 0.90).toString();
                        ctx.fill();
                    }
                }
                return;
            }

            // -----------------------------------------------------------------
            // STYLE 4: WAVE — Smooth liquid mountain curve + luminous crest
            // -----------------------------------------------------------------
            if (style === "wave") {
                var pts = [];
                for (var wi = 0; wi < n; wi++) {
                    var tW = (n <= 1) ? 0 : wi / (n - 1);
                    var lvW = Math.max(0.03, specRoot.levels[wi] || 0);
                    if (!vert) {
                        pts.push({
                            x: pad + tW * innerW,
                            y: pad + innerH * (1.0 - lvW * 0.92)
                        });
                    } else {
                        pts.push({
                            x: pad + innerW * (lvW * 0.92),
                            y: pad + tW * innerH
                        });
                    }
                }

                // Build smooth quadratic midpoint curve
                ctx.beginPath();
                if (!vert) {
                    ctx.moveTo(pad, pad + innerH);
                    ctx.lineTo(pts[0].x, pts[0].y);
                } else {
                    ctx.moveTo(pad, pad);
                    ctx.lineTo(pts[0].x, pts[0].y);
                }
                for (var pi = 0; pi < pts.length - 1; pi++) {
                    var mx = (pts[pi].x + pts[pi + 1].x) * 0.5;
                    var my = (pts[pi].y + pts[pi + 1].y) * 0.5;
                    ctx.quadraticCurveTo(pts[pi].x, pts[pi].y, mx, my);
                }
                var lastP = pts[pts.length - 1];
                ctx.lineTo(lastP.x, lastP.y);
                if (!vert) {
                    ctx.lineTo(pad + innerW, pad + innerH);
                } else {
                    ctx.lineTo(pad, pad + innerH);
                }
                ctx.closePath();

                var wGrad = !vert
                    ? ctx.createLinearGradient(pad, pad, pad + innerW, pad + innerH)
                    : ctx.createLinearGradient(pad, pad, pad + innerW, pad + innerH);
                wGrad.addColorStop(0.0, Qt.alpha(specRoot._colorAt(0.15), 0.78).toString());
                wGrad.addColorStop(0.5, Qt.alpha(specRoot._colorAt(0.55), 0.58).toString());
                wGrad.addColorStop(1.0, Qt.alpha(specRoot._colorAt(0.95), 0.22).toString());
                ctx.fillStyle = wGrad;
                ctx.fill();

                // Luminous crest stroke
                ctx.beginPath();
                ctx.moveTo(pts[0].x, pts[0].y);
                for (var si = 0; si < pts.length - 1; si++) {
                    var smx = (pts[si].x + pts[si + 1].x) * 0.5;
                    var smy = (pts[si].y + pts[si + 1].y) * 0.5;
                    ctx.quadraticCurveTo(pts[si].x, pts[si].y, smx, smy);
                }
                ctx.lineTo(lastP.x, lastP.y);
                ctx.strokeStyle = Qt.alpha(specRoot._txtCol, 0.88).toString();
                ctx.lineWidth = Math.max(1.5, 2.4 * sc);
                ctx.lineCap = "round";
                ctx.stroke();

                // Subtle peak sparkles along crest when peakCaps enabled
                if (specRoot.peakCaps) {
                    for (var pkW = 1; pkW < n - 1; pkW += 2) {
                        var pv = specRoot.peaks[pkW] || 0;
                        if (pv < 0.14) continue;
                        var px = !vert ? (pad + (pkW / (n - 1)) * innerW) : (pad + innerW * Math.min(0.98, pv * 0.92 + 0.04));
                        var py = !vert ? (pad + innerH * Math.max(0.02, 1.0 - pv * 0.92 - 0.04)) : (pad + (pkW / (n - 1)) * innerH);
                        ctx.beginPath();
                        ctx.arc(px, py, Math.max(1.2, 2.0 * sc), 0, Math.PI * 2);
                        ctx.fillStyle = Qt.alpha(specRoot._txtCol, 0.72).toString();
                        ctx.fill();
                    }
                }
                if (flipped) ctx.restore();
                return;
            }

            // Linear slot geometry for Bars, Split, Segments, Dots
            var along = vert ? innerH : innerW;
            var across = vert ? innerW : innerH;
            var slot = along / n;
            var barW = Math.max(2, slot * (style === "segments" ? 0.72 : 0.60));
            var capR = barW * 0.5;

            for (var i = 0; i < n; i++) {
                var u = (n <= 1) ? 0.5 : i / (n - 1);
                var col = specRoot._colorAt(u);
                var lv = Math.max(0.03, specRoot.levels[i] || 0);
                var pk = Math.max(lv, specRoot.peaks[i] || 0);
                var posAlong = pad + i * slot + (slot - barW) * 0.5;

                // -------------------------------------------------------------
                // STYLE 3: SEGMENTS — Stacked LED / EQ blocks with peak hold
                // -------------------------------------------------------------
                if (style === "segments") {
                    var segN = 9;
                    var segGap = Math.max(1.5, across / segN * 0.24);
                    var segH = Math.max(2, (across - segGap * (segN - 1)) / segN);
                    var activeSegs = Math.max(1, Math.round(lv * segN));
                    var peakSeg = Math.min(segN - 1, Math.floor(pk * segN));

                    for (var sg = 0; sg < segN; sg++) {
                        var isLit = sg < activeSegs;
                        var isPeak = specRoot.peakCaps && (sg === peakSeg) && (pk > 0.08);
                        var segCol = isPeak
                            ? Qt.alpha(specRoot._txtCol, 0.95)
                            : (isLit ? col : Qt.alpha(specRoot._txtCol, 0.09));
                        ctx.fillStyle = segCol.toString();

                        if (!vert) {
                            var sy = pad + innerH - (sg + 1) * segH - sg * segGap;
                            _roundRect(ctx, posAlong, sy, barW, segH, Math.max(1.5, 2.5 * sc));
                            ctx.fill();
                        } else {
                            var sx = pad + sg * (segH + segGap);
                            _roundRect(ctx, sx, posAlong, segH, barW, Math.max(1.5, 2.5 * sc));
                            ctx.fill();
                        }
                    }
                    continue;
                }

                // -------------------------------------------------------------
                // STYLE 5: DOTS — Floating constellation beads & soft trails
                // -------------------------------------------------------------
                if (style === "dots") {
                    var dotR = Math.max(1.6, barW * 0.46);
                    var travel = Math.max(4, across - dotR * 2);
                    var headPos = lv * travel;

                    // Soft vertical trail dots
                    var trailN = 3;
                    for (var tr = 1; tr <= trailN; tr++) {
                        var trFrac = Math.max(0, headPos - tr * (dotR * 2.5));
                        if (trFrac <= 0) break;
                        var trAlpha = 0.34 * (1.0 - tr / (trailN + 1));
                        ctx.fillStyle = Qt.alpha(col, trAlpha).toString();
                        ctx.beginPath();
                        if (!vert)
                            ctx.arc(posAlong + barW * 0.5, pad + innerH - dotR - trFrac, dotR * (1.0 - tr * 0.14), 0, Math.PI * 2);
                        else
                            ctx.arc(pad + dotR + trFrac, posAlong + barW * 0.5, dotR * (1.0 - tr * 0.14), 0, Math.PI * 2);
                        ctx.fill();
                    }

                    // Glow halo + primary bead
                    var hx = !vert ? (posAlong + barW * 0.5) : (pad + dotR + headPos);
                    var hy = !vert ? (pad + innerH - dotR - headPos) : (posAlong + barW * 0.5);
                    ctx.fillStyle = Qt.alpha(col, 0.26).toString();
                    ctx.beginPath();
                    ctx.arc(hx, hy, dotR * 1.75, 0, Math.PI * 2);
                    ctx.fill();

                    ctx.fillStyle = col.toString();
                    ctx.beginPath();
                    ctx.arc(hx, hy, dotR, 0, Math.PI * 2);
                    ctx.fill();

                    if (specRoot.peakCaps) {
                        var pkPos = pk * travel;
                        var pxD = !vert ? (posAlong + barW * 0.5) : (pad + dotR + pkPos);
                        var pyD = !vert ? (pad + innerH - dotR - pkPos) : (posAlong + barW * 0.5);
                        ctx.fillStyle = Qt.alpha(specRoot._txtCol, 0.88).toString();
                        ctx.beginPath();
                        ctx.arc(pxD, pyD, Math.max(1.1, dotR * 0.48), 0, Math.PI * 2);
                        ctx.fill();
                    }
                    continue;
                }

                // -------------------------------------------------------------
                // STYLE 2: SPLIT — Symmetric mirrored bars from glowing midline
                // -------------------------------------------------------------
                if (style === "split") {
                    var halfMax = across * 0.46;
                    var halfLen = Math.max(barW * 0.5, lv * halfMax);
                    var mid = pad + across * 0.5;

                    // Soft outer glow
                    ctx.fillStyle = Qt.alpha(col, 0.22).toString();
                    if (!vert) {
                        _roundRect(ctx, posAlong - 1, mid - halfLen - 1, barW + 2, halfLen * 2 + 2, capR + 1);
                    } else {
                        _roundRect(ctx, mid - halfLen - 1, posAlong - 1, halfLen * 2 + 2, barW + 2, capR + 1);
                    }
                    ctx.fill();

                    // Main symmetric pill bar
                    ctx.fillStyle = col.toString();
                    if (!vert) {
                        _roundRect(ctx, posAlong, mid - halfLen, barW, halfLen * 2, capR);
                    } else {
                        _roundRect(ctx, mid - halfLen, posAlong, halfLen * 2, barW, capR);
                    }
                    ctx.fill();

                    if (specRoot.peakCaps && pk > 0.08) {
                        var pkHalf = Math.max(halfLen, pk * halfMax) + Math.max(2, 3 * sc);
                        var capH = Math.max(1.8, 2.5 * sc);
                        ctx.fillStyle = Qt.alpha(specRoot._txtCol, 0.90).toString();
                        if (!vert) {
                            _roundRect(ctx, posAlong, mid - pkHalf - capH, barW, capH, capH * 0.5);
                            ctx.fill();
                            _roundRect(ctx, posAlong, mid + pkHalf, barW, capH, capH * 0.5);
                            ctx.fill();
                        } else {
                            _roundRect(ctx, mid - pkHalf - capH, posAlong, capH, barW, capH * 0.5);
                            ctx.fill();
                            _roundRect(ctx, mid + pkHalf, posAlong, capH, barW, capH * 0.5);
                            ctx.fill();
                        }
                    }
                    continue;
                }

                // -------------------------------------------------------------
                // STYLE 7: PIXEL ART — 8-bit square-pixel stacked arcade blocks
                // -------------------------------------------------------------
                if (style === "pixelart") {
                    var pxCell = Math.max(3, Math.floor(Math.min(slot * 0.82, across / 8)));
                    var pxStep = pxCell + Math.max(1, Math.floor(pxCell * 0.25));
                    var maxCells = Math.max(2, Math.floor(across / pxStep));
                    var litCells = Math.max(1, Math.round(lv * maxCells));
                    var pkCell = Math.min(maxCells - 1, Math.floor(pk * maxCells));
                    var pxPos = Math.round(pad + i * slot + (slot - pxCell) * 0.5);

                    for (var pc = 0; pc < maxCells; pc++) {
                        var isPxLit = pc < litCells;
                        var isPxPk = specRoot.peakCaps && (pc === pkCell) && (pk > 0.08);
                        if (!isPxLit && !isPxPk) continue;
                        var bxP = !vert ? pxPos : Math.round(pad + pc * pxStep);
                        var byP = !vert ? Math.round(pad + innerH - (pc + 1) * pxStep + (pxStep - pxCell)) : pxPos;

                        // Hard 1-step pixel shadow
                        ctx.fillStyle = "rgba(0,0,0,0.45)";
                        ctx.fillRect(bxP + Math.max(1, Math.floor(pxCell * 0.25)), byP + Math.max(1, Math.floor(pxCell * 0.25)), pxCell, pxCell);

                        // Crisp square pixel block
                        ctx.fillStyle = isPxPk ? specRoot._txtCol.toString() : col.toString();
                        ctx.fillRect(bxP, byP, pxCell, pxCell);

                        // Subtle 8-bit top bevel highlight
                        ctx.fillStyle = "rgba(255,255,255,0.24)";
                        ctx.fillRect(bxP, byP, pxCell, Math.max(1, Math.floor(pxCell * 0.26)));
                    }
                    continue;
                }

                // -------------------------------------------------------------
                // STYLE 8: ASCII — Real-time monospace character columns (# = : .)
                // -------------------------------------------------------------
                if (style === "ascii") {
                    var chSz = Math.max(7, Math.floor(Math.min(slot * 0.95, across / 6.2)));
                    var rowsA = Math.max(2, Math.floor(across / chSz));
                    var litA = Math.max(1, Math.round(lv * rowsA));
                    var pkRowA = Math.min(rowsA - 1, Math.floor(pk * rowsA));
                    ctx.font = "900 " + chSz + "px 'JetBrainsMono Nerd Font', monospace";
                    ctx.textAlign = "center";
                    ctx.textBaseline = "middle";

                    for (var ra = 0; ra < rowsA; ra++) {
                        var isLitA = ra < litA;
                        var isPkA = specRoot.peakCaps && (ra === pkRowA) && (pk > 0.08);
                        if (!isLitA && !isPkA) continue;
                        var glyphA = isPkA ? "^" : (ra === litA - 1 ? "=" : (ra >= litA - 2 ? "+" : "#"));
                        ctx.fillStyle = isPkA ? specRoot._txtCol.toString() : col.toString();
                        var ax = !vert ? (pad + (i + 0.5) * slot) : (pad + (ra + 0.5) * chSz);
                        var ay = !vert ? (pad + innerH - (ra + 0.5) * chSz) : (pad + (i + 0.5) * slot);
                        ctx.fillText(glyphA, ax, ay);
                    }
                    continue;
                }

                // -------------------------------------------------------------
                // STYLE 9: CYBER — Cyber-brutalist slanted razor blades
                // -------------------------------------------------------------
                if (style === "cyber") {
                    var cLen = Math.max(4, lv * (across - (specRoot.isEdgeDocked ? 0 : Math.max(4, 6 * sc))));
                    var skewC = Math.max(2, Math.min(barW * 0.75, 6 * sc));
                    var shC = Math.max(1.5, Math.round(2.5 * sc));

                    ctx.beginPath();
                    if (!vert) {
                        var cyTop = pad + innerH - cLen;
                        var cyBot = pad + innerH;
                        ctx.moveTo(posAlong + skewC + shC, cyTop + shC);
                        ctx.lineTo(posAlong + barW + skewC + shC, cyTop + shC);
                        ctx.lineTo(posAlong + barW + shC, cyBot + shC);
                        ctx.lineTo(posAlong + shC, cyBot + shC);
                    } else {
                        var cxTip = pad + cLen;
                        ctx.moveTo(pad + shC, posAlong + shC);
                        ctx.lineTo(cxTip + shC, posAlong + skewC + shC);
                        ctx.lineTo(cxTip + shC, posAlong + barW + skewC + shC);
                        ctx.lineTo(pad + shC, posAlong + barW + shC);
                    }
                    ctx.closePath();
                    ctx.fillStyle = "rgba(0,0,0,0.45)";
                    ctx.fill();

                    ctx.beginPath();
                    if (!vert) {
                        var cyTop2 = pad + innerH - cLen;
                        var cyBot2 = pad + innerH;
                        ctx.moveTo(posAlong + skewC, cyTop2);
                        ctx.lineTo(posAlong + barW + skewC, cyTop2);
                        ctx.lineTo(posAlong + barW, cyBot2);
                        ctx.lineTo(posAlong, cyBot2);
                    } else {
                        var cxTip2 = pad + cLen;
                        ctx.moveTo(pad, posAlong);
                        ctx.lineTo(cxTip2, posAlong + skewC);
                        ctx.lineTo(cxTip2, posAlong + barW + skewC);
                        ctx.lineTo(pad, posAlong + barW);
                    }
                    ctx.closePath();
                    ctx.fillStyle = col.toString();
                    ctx.fill();

                    // Sharp bright cyber slash tip
                    ctx.fillStyle = specRoot._txtCol.toString();
                    var tipT = Math.max(1.5, 2.5 * sc);
                    if (!vert) {
                        ctx.fillRect(posAlong + skewC, pad + innerH - cLen, barW, tipT);
                    } else {
                        ctx.fillRect(pad + cLen - tipT, posAlong + skewC, tipT, barW);
                    }

                    if (specRoot.peakCaps && pk > 0.08) {
                        var pkC = Math.max(cLen, pk * across) + Math.max(3, 4 * sc);
                        ctx.fillStyle = specRoot._txtCol.toString();
                        if (!vert)
                            ctx.fillRect(posAlong + skewC, Math.max(pad, pad + innerH - pkC), barW, Math.max(1.5, 2.2 * sc));
                        else
                            ctx.fillRect(Math.min(pad + innerW - 2, pad + pkC), posAlong + skewC, Math.max(1.5, 2.2 * sc), barW);
                    }
                    continue;
                }

                // -------------------------------------------------------------
                // STYLE 1: BARS — Classic Ryoku rounded pill bars + peak caps
                // -------------------------------------------------------------
                var barLen = Math.max(barW, lv * (across - (specRoot.isEdgeDocked ? 0 : Math.max(4, 6 * sc))));
                var baseExt = specRoot.isEdgeDocked ? capR : 0;
                ctx.fillStyle = Qt.alpha(col, 0.20).toString();
                if (!vert) {
                    _roundRect(ctx, posAlong - 1, pad + innerH - barLen - 1, barW + 2, barLen + baseExt + 2, capR + 1);
                } else {
                    _roundRect(ctx, pad - baseExt - 1, posAlong - 1, barLen + baseExt + 2, barW + 2, capR + 1);
                }
                ctx.fill();

                ctx.fillStyle = col.toString();
                if (!vert) {
                    _roundRect(ctx, posAlong, pad + innerH - barLen, barW, barLen + baseExt, capR);
                } else {
                    _roundRect(ctx, pad - baseExt, posAlong, barLen + baseExt, barW, capR);
                }
                ctx.fill();

                if (specRoot.peakCaps && pk > 0.08) {
                    var pkLen = Math.max(barLen, pk * (across - Math.max(4, 6 * sc))) + Math.max(2, 3.5 * sc);
                    var capThick = Math.max(2, 2.8 * sc);
                    ctx.fillStyle = Qt.alpha(specRoot._txtCol, 0.92).toString();
                    if (!vert) {
                        _roundRect(ctx, posAlong, Math.max(pad, pad + innerH - pkLen - capThick), barW, capThick, capThick * 0.5);
                    } else {
                        _roundRect(ctx, Math.min(pad + innerW - capThick, pad + pkLen), posAlong, capThick, barW, capThick * 0.5);
                    }
                    ctx.fill();
                }
            }

            if (flipped) ctx.restore();
        }
    }
}
