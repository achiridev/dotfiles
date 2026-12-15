// globals/LockStyle.qml
// Estética del bloqueo de Quickshell: bóveda mecánica industrial.
//
// Paleta fija negro/rojo/morado (no depende del wallpaper para conservar el
// carácter industrial), con opción de heredar rojo/morado de Wallust mediante
// SettingsService.lockUseWallust.
//
// Aquí viven SOLO colores y painters de Canvas. La geometría de los dientes
// se reutiliza de GearStyle (misma silueta de involuta que el launcher/picker),
// pero el metal, los LEDs y los brillos son propios del lock.
pragma Singleton

import QtQuick
import qs.services

QtObject {
    id: root

    // ============================================================
    // PALETA
    // ============================================================
    readonly property color black: "#050507"
    readonly property color ink: "#08080C"
    readonly property color panel: "#0C0C12"
    readonly property color steelDark: "#101017"
    readonly property color steel: "#1A1A23"
    readonly property color steelMid: "#2A2A36"
    readonly property color steelLight: "#4C4C5C"
    readonly property color steelEdge: "#6A6A7C"

    readonly property color red: SettingsService.lockUseWallust ? Qt.lighter(AppTheme.color1, 1.05) : "#E01B2E"
    readonly property color redBright: SettingsService.lockUseWallust ? Qt.lighter(AppTheme.color9, 1.25) : "#FF3045"
    readonly property color purple: SettingsService.lockUseWallust ? Qt.lighter(AppTheme.color5, 1.02) : "#7B3FF2"
    readonly property color purpleBright: SettingsService.lockUseWallust ? Qt.lighter(AppTheme.color13, 1.2) : "#B07CFF"

    readonly property color text: "#EDE8F6"
    readonly property color textDim: "#A39CB4"
    readonly property color textFaint: "#6D6679"
    readonly property color shadow: "#000000"

    // ============================================================
    // HELPERS
    // ============================================================
    function a(c, alpha) {
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, alpha)))
    }

    function mix(x, y, t) {
        return Qt.rgba(x.r + (y.r - x.r) * t,
                       x.g + (y.g - x.g) * t,
                       x.b + (y.b - x.b) * t,
                       1)
    }

    function roundRect(ctx, x, y, w, h, r) {
        ctx.beginPath()
        ctx.moveTo(x + r, y)
        ctx.lineTo(x + w - r, y)
        ctx.arcTo(x + w, y, x + w, y + r, r)
        ctx.lineTo(x + w, y + h - r)
        ctx.arcTo(x + w, y + h, x + w - r, y + h, r)
        ctx.lineTo(x + r, y + h)
        ctx.arcTo(x, y + h, x, y + h - r, r)
        ctx.lineTo(x, y + r)
        ctx.arcTo(x, y, x + r, y, r)
        ctx.closePath()
    }

    // ============================================================
    // ENGRANAJE INDUSTRIAL
    // ============================================================
    // R = radio de paso, toothH = altura del diente, holeR = radio del hueco
    // central. El engranaje se pinta una sola vez: sin LEDs animados ni
    // repintados por frame (eran el tirón al armar).
    function paintGear(ctx, w, h, R, toothH, teeth, holeR, spokes) {
        const cx = w / 2
        const cy = h / 2
        const outer = GearStyle.outerRadius(R, toothH)

        // Tamaños degenerados (primer frame de un preview a 0 px): el Canvas
        // no admite radios negativos; se deja limpio hasta que haya layout.
        if (!(R > 0) || !(outer > 1.2) || !(toothH >= 0) || teeth < 3) {
            ctx.clearRect(0, 0, w, h)
            return
        }

        const base = GearStyle.baseRadius(R, toothH)
        const ringIn = base - toothH * 0.02
        const pitch = (Math.PI * 2) / teeth

        ctx.clearRect(0, 0, w, h)

        // Halo rojo fijo detrás del engranaje (antes respiraba con `lit`).
        let g = ctx.createRadialGradient(cx, cy, R * 0.30, cx, cy, outer * 1.30)
        g.addColorStop(0, root.a(root.red, 0.02))
        g.addColorStop(0.62, root.a(root.red, 0.01))
        g.addColorStop(1, root.a(root.red, 0))
        ctx.fillStyle = g
        ctx.beginPath()
        ctx.arc(cx, cy, outer * 1.30, 0, Math.PI * 2)
        ctx.fill()

        // Sombra proyectada.
        ctx.save()
        ctx.translate(3, 7)
        GearStyle.gearPath(ctx, cx, cy, R, toothH, teeth)
        ctx.fillStyle = root.a(root.shadow, 0.55)
        ctx.fill()
        ctx.restore()

        // Cuerpo con el hueco central recortado (winding inverso).
        GearStyle.gearPath(ctx, cx, cy, R, toothH, teeth)
        if (holeR > 0) {
            ctx.moveTo(cx + holeR, cy)
            ctx.arc(cx, cy, holeR, 0, Math.PI * 2, true)
        }
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R * 0.8, cy + R)
        g.addColorStop(0, root.a(root.mix(root.steelMid, root.steelLight, 0.38), 1))
        g.addColorStop(0.42, root.a(root.steel, 1))
        g.addColorStop(1, root.a(root.steelDark, 1))
        ctx.fillStyle = g
        ctx.fill()
        ctx.lineWidth = Math.max(1.5, R * 0.008)
        ctx.strokeStyle = root.a(root.shadow, 0.95)
        ctx.stroke()

        // Corona / aro (recortado a la silueta del engranaje).
        ctx.save()
        GearStyle.gearPath(ctx, cx, cy, R, toothH, teeth)
        ctx.clip()

        GearStyle.annulus(ctx, cx, cy, outer + toothH * 0.55, ringIn)
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R, cy + R)
        g.addColorStop(0, root.a(root.steelEdge, 0.95))
        g.addColorStop(0.34, root.a(root.steelMid, 1))
        g.addColorStop(0.70, root.a(root.steel, 1))
        g.addColorStop(1, root.a(root.steelDark, 1))
        ctx.fillStyle = g
        ctx.fill()

        // Ranuras concéntricas del aro (torneado).
        ctx.lineWidth = Math.max(1, R * 0.004)
        ctx.strokeStyle = root.a(root.shadow, 0.55)
        let rr = ringIn + (outer - ringIn) * 0.26
        ctx.beginPath()
        ctx.arc(cx, cy, rr, 0, Math.PI * 2)
        ctx.stroke()
        ctx.strokeStyle = root.a(root.steelEdge, 0.22)
        ctx.beginPath()
        ctx.arc(cx, cy, rr + Math.max(1, R * 0.004), 0, Math.PI * 2)
        ctx.stroke()

        // Ranura de raíz que separa los dientes del aro.
        ctx.lineWidth = Math.max(1.5, R * 0.009)
        ctx.strokeStyle = root.a(root.shadow, 0.85)
        ctx.beginPath()
        ctx.arc(cx, cy, base, 0, Math.PI * 2)
        ctx.stroke()

        // Crestas iluminadas de los dientes.
        for (let i = 0; i < teeth; ++i) {
            const ang = -Math.PI / 2 + i * pitch
            ctx.lineWidth = Math.max(1, R * 0.005)
            ctx.strokeStyle = root.a(root.steelEdge, 0.35)
            ctx.beginPath()
            ctx.arc(cx, cy, outer - Math.max(1, R * 0.006),
                    ang - pitch * GearStyle.tipFrac / 2,
                    ang + pitch * GearStyle.tipFrac / 2)
            ctx.stroke()
        }

        // Bisel interior del aro.
        ctx.lineWidth = Math.max(1.2, R * 0.006)
        ctx.strokeStyle = root.a(root.steelEdge, 0.30)
        ctx.beginPath()
        ctx.arc(cx, cy, ringIn + 1, 0, Math.PI * 2)
        ctx.stroke()

        ctx.restore()

        // --------------------------------------------------------
        // Alma: radios desde el cubo hasta el aro.
        // --------------------------------------------------------
        const r0 = Math.max(holeR + (base - holeR) * 0.18, holeR + toothH * 0.25)
        const r1 = base - toothH * 0.16
        const sw = Math.max(3, toothH * 0.48)
        for (let k = 0; k < spokes; ++k) {
            const ang = -Math.PI / 2 + (k + 0.12) * (Math.PI * 2 / spokes)
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(ang)
            root.roundRect(ctx, -sw / 2, -r1, sw, r1 - r0, sw / 2)
            g = ctx.createLinearGradient(-sw / 2, 0, sw / 2, 0)
            g.addColorStop(0, root.a(root.steelDark, 1))
            g.addColorStop(0.45, root.a(root.steelMid, 1))
            g.addColorStop(1, root.a(root.steelDark, 1))
            ctx.fillStyle = g
            ctx.fill()
            ctx.lineWidth = Math.max(1, R * 0.004)
            ctx.strokeStyle = root.a(root.shadow, 0.85)
            ctx.stroke()
            // Luz de arista.
            ctx.beginPath()
            ctx.moveTo(-sw * 0.18, -r1 + 2)
            ctx.lineTo(-sw * 0.18, -r0 - 2)
            ctx.strokeStyle = root.a(root.steelEdge, 0.35)
            ctx.stroke()
            ctx.restore()
        }

        // --------------------------------------------------------
        // Cubo alrededor del hueco central.
        // --------------------------------------------------------
        if (holeR > 0) {
            const hubOut = holeR + Math.max(8, R * 0.055)
            GearStyle.annulus(ctx, cx, cy, hubOut, holeR)
            g = ctx.createLinearGradient(cx - hubOut, cy - hubOut, cx + hubOut, cy + hubOut)
            g.addColorStop(0, root.a(root.steelMid, 1))
            g.addColorStop(0.5, root.a(root.steel, 1))
            g.addColorStop(1, root.a(root.steelDark, 1))
            ctx.fillStyle = g
            ctx.fill()
            ctx.lineWidth = Math.max(1.2, R * 0.006)
            ctx.strokeStyle = root.a(root.shadow, 0.95)
            ctx.beginPath()
            ctx.arc(cx, cy, hubOut, 0, Math.PI * 2)
            ctx.stroke()
            ctx.strokeStyle = root.a(root.steelEdge, 0.30)
            ctx.beginPath()
            ctx.arc(cx, cy, holeR + 1, 0, Math.PI * 2)
            ctx.stroke()

            // Aro morado: firma visual del mecanismo.
            ctx.lineWidth = Math.max(1.4, R * 0.007)
            ctx.strokeStyle = root.a(root.purple, 0.35)
            ctx.beginPath()
            ctx.arc(cx, cy, holeR - 1, 0, Math.PI * 2)
            ctx.stroke()

            // Tornillos del cubo.
            const boltN = 8
            const br = (hubOut + holeR) / 2
            const bs = Math.max(1.4, R * 0.012)
            for (let i = 0; i < boltN; ++i) {
                const ang = -Math.PI / 2 + i * (Math.PI * 2 / boltN)
                const bx = cx + Math.cos(ang) * br
                const by = cy + Math.sin(ang) * br
                ctx.beginPath()
                ctx.arc(bx, by, bs, 0, Math.PI * 2)
                ctx.fillStyle = root.a(root.steelEdge, 0.55)
                ctx.fill()
                ctx.lineWidth = 1
                ctx.strokeStyle = root.a(root.shadow, 0.9)
                ctx.stroke()
            }
        }

        // Sombra interior del hueco: da profundidad al panel.
        if (holeR > 0) {
            g = ctx.createRadialGradient(cx, cy, holeR * 0.6, cx, cy, holeR)
            g.addColorStop(0, root.a(root.shadow, 0.55))
            g.addColorStop(1, root.a(root.shadow, 0))
            ctx.fillStyle = g
            ctx.beginPath()
            ctx.arc(cx, cy, holeR, 0, Math.PI * 2)
            ctx.fill()
        }
    }

    // ============================================================
    // MARCO EXTERIOR DE LA BÓVEDA
    // ============================================================
        function paintFrame(ctx, w, h, R) {
        if (!(R > 2)) {
            ctx.clearRect(0, 0, w, h)
            return
        }

        const cx = w / 2
        const cy = h / 2
        const inner = R * 0.835

        ctx.clearRect(0, 0, w, h)

        // Sombra ambiental.
        let g = ctx.createRadialGradient(cx, cy, R * 0.62, cx, cy, R * 1.10)
        g.addColorStop(0, root.a(root.shadow, 0))
        g.addColorStop(0.80, root.a(root.shadow, 0.60))
        g.addColorStop(1, root.a(root.shadow, 0))
        ctx.fillStyle = g
        ctx.beginPath()
        ctx.arc(cx, cy, R * 1.10, 0, Math.PI * 2)
        ctx.fill()

        // Aro principal.
        GearStyle.annulus(ctx, cx, cy, R, inner)
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R, cy + R)
        g.addColorStop(0, root.a(root.steelEdge, 0.95))
        g.addColorStop(0.22, root.a(root.steelMid, 1))
        g.addColorStop(0.55, root.a(root.steel, 1))
        g.addColorStop(0.84, root.a(root.steelDark, 1))
        g.addColorStop(1, root.a(root.ink, 1))
        ctx.fillStyle = g
        ctx.fill()
        ctx.lineWidth = Math.max(2, R * 0.009)
        ctx.strokeStyle = root.a(root.shadow, 0.98)
        ctx.stroke()

        // Biseles exterior/interior.
        ctx.lineWidth = Math.max(1.4, R * 0.006)
        ctx.strokeStyle = root.a(root.steelEdge, 0.35)
        ctx.beginPath()
        ctx.arc(cx, cy, R - 2, Math.PI * 0.88, Math.PI * 1.92)
        ctx.stroke()
        ctx.strokeStyle = root.a(root.shadow, 0.75)
        ctx.beginPath()
        ctx.arc(cx, cy, R - 2, Math.PI * 1.94, Math.PI * 2.86)
        ctx.stroke()

        // Muescas radiales del aro.
        const notchN = 24
        for (let i = 0; i < notchN; ++i) {
            const ang = -Math.PI / 2 + i * (Math.PI * 2 / notchN)
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(ang)
            const nw = Math.max(2, R * 0.011)
            root.roundRect(ctx, -nw / 2, -R + R * 0.012, nw, (R - inner) * 0.62, nw / 2)
            ctx.fillStyle = root.a(root.shadow, 0.68)
            ctx.fill()
            ctx.strokeStyle = root.a(root.steelEdge, 0.10)
            ctx.lineWidth = 1
            ctx.stroke()
            ctx.restore()
        }

        // Marcas rojas: 12 radios cortos sobre el aro.
        for (let i = 0; i < 12; ++i) {
            const ang = -Math.PI / 2 + i * (Math.PI * 2 / 12) + 0.12
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(ang)
            const mw = Math.max(1.5, R * 0.007)
            root.roundRect(ctx, -mw / 2, -R + (R - inner) * 0.20, mw, (R - inner) * 0.46, mw / 2)
            ctx.fillStyle = root.a(root.red, 0.45)
            ctx.fill()
            ctx.restore()
        }

        // Aro morado interior (luz de estado).
        ctx.lineWidth = Math.max(1.5, R * 0.005)
        ctx.strokeStyle = root.a(root.purple, 0.42)
        ctx.beginPath()
        ctx.arc(cx, cy, inner + 1, 0, Math.PI * 2)
        ctx.stroke()
        ctx.lineWidth = Math.max(1, R * 0.003)
        ctx.strokeStyle = root.a(root.steelEdge, 0.25)
        ctx.beginPath()
        ctx.arc(cx, cy, inner + 4, 0, Math.PI * 2)
        ctx.stroke()
    }

    // ============================================================
    // PUERTA / TAPA CENTRAL
    // ============================================================
        function paintDoor(ctx, w, h, R) {
        if (!(R > 2)) {
            ctx.clearRect(0, 0, w, h)
            return
        }

        const cx = w / 2
        const cy = h / 2
        ctx.clearRect(0, 0, w, h)

        let g = ctx.createRadialGradient(cx, cy, R * 0.10, cx, cy, R)
        g.addColorStop(0, root.a(root.steelMid, 1))
        g.addColorStop(0.55, root.a(root.steel, 1))
        g.addColorStop(1, root.a(root.steelDark, 1))
        ctx.fillStyle = g
        ctx.beginPath()
        ctx.arc(cx, cy, R, 0, Math.PI * 2)
        ctx.fill()
        ctx.lineWidth = Math.max(1.5, R * 0.012)
        ctx.strokeStyle = root.a(root.shadow, 0.95)
        ctx.stroke()

        // Anillos concéntricos.
        for (let k = 1; k <= 4; ++k) {
            const rr = R * (0.24 + k * 0.17)
            ctx.lineWidth = Math.max(1, R * 0.005)
            ctx.strokeStyle = root.a(k % 2 === 0 ? root.steelEdge : root.shadow,
                                     k % 2 === 0 ? 0.18 : 0.55)
            ctx.beginPath()
            ctx.arc(cx, cy, rr, 0, Math.PI * 2)
            ctx.stroke()
        }

        // Nervios radiales.
        for (let i = 0; i < 8; ++i) {
            const ang = -Math.PI / 2 + i * (Math.PI * 2 / 8)
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(ang)
            root.roundRect(ctx, -Math.max(1.5, R * 0.008), -R * 0.94,
                           Math.max(1.5, R * 0.008) * 2, R * 0.52,
                           Math.max(1.5, R * 0.008))
            ctx.fillStyle = root.a(root.shadow, 0.35)
            ctx.fill()
            ctx.restore()
        }

        // Ocho tornillos.
        for (let i = 0; i < 8; ++i) {
            const ang = -Math.PI / 2 + (i + 0.5) * (Math.PI * 2 / 8)
            const bx = cx + Math.cos(ang) * R * 0.86
            const by = cy + Math.sin(ang) * R * 0.86
            ctx.beginPath()
            ctx.arc(bx, by, Math.max(2, R * 0.028), 0, Math.PI * 2)
            ctx.fillStyle = root.a(root.steelMid, 1)
            ctx.fill()
            ctx.lineWidth = Math.max(1, R * 0.008)
            ctx.strokeStyle = root.a(root.shadow, 0.9)
            ctx.stroke()
            ctx.beginPath()
            ctx.arc(bx - R * 0.008, by - R * 0.008, Math.max(1, R * 0.010), 0, Math.PI * 2)
            ctx.fillStyle = root.a(root.steelEdge, 0.5)
            ctx.fill()
        }

        // Lámpara central.
        g = ctx.createRadialGradient(cx, cy, 0, cx, cy, R * 0.20)
        g.addColorStop(0, root.a(root.purpleBright, 0.85))
        g.addColorStop(0.35, root.a(root.purple, 0.45))
        g.addColorStop(1, root.a(root.purple, 0))
        ctx.fillStyle = g
        ctx.beginPath()
        ctx.arc(cx, cy, R * 0.20, 0, Math.PI * 2)
        ctx.fill()
    }

    // Núcleo de luz que aparece al abrir la puerta.
        function paintCore(ctx, w, h, R) {
        if (!(R > 2)) {
            ctx.clearRect(0, 0, w, h)
            return
        }

        const cx = w / 2
        const cy = h / 2
        ctx.clearRect(0, 0, w, h)
        let g = ctx.createRadialGradient(cx, cy, 0, cx, cy, R)
        g.addColorStop(0, Qt.rgba(1, 1, 1, 0.98))
        g.addColorStop(0.12, root.a(root.purpleBright, 0.92))
        g.addColorStop(0.42, root.a(root.purple, 0.55))
        g.addColorStop(0.78, root.a(root.purple, 0.14))
        g.addColorStop(1, root.a(root.purple, 0))
        ctx.fillStyle = g
        ctx.beginPath()
        ctx.arc(cx, cy, R, 0, Math.PI * 2)
        ctx.fill()
    }

    // Fondo: viñeta, halos de color y scanlines.
    function paintVignette(ctx, w, h, strength) {
        if (!(strength > 0)) {
            ctx.clearRect(0, 0, w, h)
            return
        }

        ctx.clearRect(0, 0, w, h)

        // Halos de color detrás de la bóveda.
        let g = ctx.createRadialGradient(w * 0.5, h * 0.50, 0,
                                         w * 0.5, h * 0.50, Math.max(w, h) * 0.55)
        g.addColorStop(0, root.a(root.purple, 0.16 * strength))
        g.addColorStop(0.55, root.a(root.red, 0.05 * strength))
        g.addColorStop(1, root.a(root.black, 0))
        ctx.fillStyle = g
        ctx.fillRect(0, 0, w, h)

        // Viñeta.
        g = ctx.createRadialGradient(w / 2, h * 0.48, Math.min(w, h) * 0.20,
                                     w / 2, h * 0.48, Math.max(w, h) * 0.78)
        g.addColorStop(0, root.a(root.black, 0))
        g.addColorStop(0.62, root.a(root.black, 0.16 * strength))
        g.addColorStop(1, root.a(root.black, 0.88 * strength))
        ctx.fillStyle = g
        ctx.fillRect(0, 0, w, h)

        // Barrido superior/inferior para integrar reloj y estado.
        g = ctx.createLinearGradient(0, 0, 0, h * 0.24)
        g.addColorStop(0, root.a(root.black, 0.62 * strength))
        g.addColorStop(1, root.a(root.black, 0))
        ctx.fillStyle = g
        ctx.fillRect(0, 0, w, h * 0.24)

        g = ctx.createLinearGradient(0, h * 0.76, 0, h)
        g.addColorStop(0, root.a(root.black, 0))
        g.addColorStop(1, root.a(root.black, 0.68 * strength))
        ctx.fillStyle = g
        ctx.fillRect(0, h * 0.76, w, h * 0.24)

        // Scanlines muy tenues.
        ctx.fillStyle = root.a(root.black, 0.045)
        for (let y = 0; y < h; y += 3)
            ctx.fillRect(0, y, w, 1)
    }
}
