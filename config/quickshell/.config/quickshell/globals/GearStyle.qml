// globals/GearStyle.qml
// Fuente única de la geometría y la paleta del ENGRANAJE (launcher y picker).
//
// Paleta: el metal se deriva de wallust mezclando `color4` (tono dominante del
// fondo) con `accent`, y se le impone un techo de saturación y una luminosidad
// fija por rol (cuerpo, aro, brillo, sombra). Así el engranaje se adapta a
// CUALQUIER wallpaper sin volverse un bloque plano de color ni perder la
// jerarquía claro/oscuro que lo hace leer como metal mecanizado.
//
// Geometría: dientes tipo involuta (flanco curvo, no el arco+rectángulo de
// antes), aro con bisel, ranura de raíz, alma hundida con ranuras de torno y
// tornillos, collar de cubo. Todo en un único Canvas estático: el giro lo hace
// la transformación del Item, no un repintado por frame.
pragma Singleton
import QtQuick
import qs.globals

QtObject {
    id: root

    // ============================================================
    // PALETA (derivada de wallust, reactiva)
    // ============================================================
    readonly property color accent: AppTheme.accent

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t,
                       1);
    }

    // HSL con saturación acotada: el tono viene de la paleta, pero el metal
    // mantiene una saturación de metal (baja) aunque el wallpaper sea chillón.
    function tone(c, l, s) {
        return Qt.hsla(c.hslHue, Math.min(s, c.hslSaturation), l, 1);
    }

    function fade(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // Tono base del metal: mayormente color4 (color dominante del wallpaper)
    // con una pizca de accent. Un 50/50 fundía tonos complementarios (p. ej.
    // magenta + verde) a gris neutro; con 65/35 el metal conserva el carácter
    // del fondo y el acento solo lo matiza.
    readonly property color metalHue: root.mix(AppTheme.color4, root.accent, 0.35)
    readonly property color face: root.tone(root.metalHue, 0.27, 0.18)
    readonly property color faceDark: root.tone(root.metalHue, 0.19, 0.18)
    readonly property color rim: root.tone(root.metalHue, 0.40, 0.18)
    readonly property color rimLight: root.tone(root.metalHue, 0.53, 0.16)
    readonly property color highlight: root.tone(root.mix(root.metalHue, AppTheme.fg, 0.55), 0.64, 0.14)
    readonly property color edge: root.tone(root.mix(root.metalHue, AppTheme.fg, 0.35), 0.60, 0.14)
    readonly property color shadow: root.tone(root.mix(root.metalHue, AppTheme.bg, 0.55), 0.12, 0.16)

    // ============================================================
    // GEOMETRÍA DEL DIENTE
    // ============================================================
    readonly property real addendum: 0.46 // alto del diente sobre el radio de paso
    readonly property real dedendum: 0.54 // profundidad del valle
    readonly property real rootFrac: 0.56 // ancho angular del diente en la raíz
    readonly property real tipFrac: 0.30 // ancho angular de la cresta

    function outerRadius(R, toothH) {
        return R + toothH * root.addendum;
    }

    function baseRadius(R, toothH) {
        return R - toothH * root.dedendum;
    }

    // Silueta completa: un único subcamino continuo (valles + dientes).
    // Sin fill/stroke: cada canvas decide cómo pintarlo.
    function gearPath(ctx, cx, cy, R, toothH, teeth) {
        const pitch = (Math.PI * 2) / teeth;
        const outer = root.outerRadius(R, toothH);
        const base = root.baseRadius(R, toothH);
        const rootHalf = pitch * root.rootFrac / 2;
        const tipHalf = pitch * root.tipFrac / 2;
        ctx.beginPath();
        for (let i = 0; i < teeth; ++i) {
            const a = -Math.PI / 2 + i * pitch;
            // valle hasta el inicio del diente
            if (i === 0)
                ctx.moveTo(cx + Math.cos(a - pitch / 2) * base,
                           cy + Math.sin(a - pitch / 2) * base);
            ctx.arc(cx, cy, base, a - pitch / 2, a - rootHalf, false);
            // flanco ascendente curvado (aproximación de involuta)
            const u0 = a - rootHalf;
            const u1 = a - tipHalf;
            const um = (u0 + u1) / 2;
            ctx.bezierCurveTo(
                cx + Math.cos(um - 0.02) * R * 0.97, cy + Math.sin(um - 0.02) * R * 0.97,
                cx + Math.cos(um - 0.01) * R * 1.01, cy + Math.sin(um - 0.01) * R * 1.01,
                cx + Math.cos(u1) * outer, cy + Math.sin(u1) * outer);
            // cresta
            ctx.arc(cx, cy, outer, a - tipHalf, a + tipHalf, false);
            // flanco descendente
            const d0 = a + tipHalf;
            const d1 = a + rootHalf;
            const dm = (d0 + d1) / 2;
            ctx.bezierCurveTo(
                cx + Math.cos(dm + 0.01) * R * 1.01, cy + Math.sin(dm + 0.01) * R * 1.01,
                cx + Math.cos(dm + 0.02) * R * 0.97, cy + Math.sin(dm + 0.02) * R * 0.97,
                cx + Math.cos(d1) * base, cy + Math.sin(d1) * base);
            // valle hasta el siguiente diente (el último cierra contra el inicio)
            ctx.arc(cx, cy, base, a + rootHalf, a + pitch / 2, false);
        }
        ctx.closePath();
    }

    function annulus(ctx, cx, cy, rOuter, rInner) {
        ctx.beginPath();
        ctx.arc(cx, cy, rOuter, 0, Math.PI * 2, false);
        ctx.arc(cx, cy, rInner, Math.PI * 2, 0, true);
        ctx.closePath();
    }

    function roundRect(ctx, x, y, w, h, r) {
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.lineTo(x + w - r, y);
        ctx.arcTo(x + w, y, x + w, y + r, r);
        ctx.lineTo(x + w, y + h - r);
        ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
        ctx.lineTo(x + r, y + h);
        ctx.arcTo(x, y + h, x, y + h - r, r);
        ctx.lineTo(x, y + r);
        ctx.arcTo(x, y, x + r, y, r);
        ctx.closePath();
    }

    // ============================================================
    // ENGranaje grande del launcher (con cubo/collar/tornillos)
    // ============================================================
    function paintWheel(ctx, w, h, R, toothH, teeth) {
        const cx = w / 2;
        const cy = h / 2;
        const outer = root.outerRadius(R, toothH);
        const base = root.baseRadius(R, toothH);
        const rimInner = base - toothH * 0.5;
        const hubR = AppTheme.launcherCenterSize / 2;
        const collarIn = hubR + 3;
        const collarOut = hubR + 30;
        const webInner = collarOut;
        const webOuter = rimInner;
        // Tornillos del alma entre las tarjetas (la franja visible es
        // collarOut..~tarjeta interior).
        const boltR = webInner + (webOuter - webInner) * 0.28;
        const pitch = (Math.PI * 2) / teeth;

        // --- 1. sombra ambiental (fade a 0 antes del borde del canvas) ---
        let g = ctx.createRadialGradient(cx, cy, R * 0.55, cx, cy, R + toothH * 0.98);
        g.addColorStop(0, root.fade(root.shadow, 0));
        g.addColorStop(0.72, root.fade(root.shadow, 0.30));
        g.addColorStop(0.90, root.fade(root.shadow, 0.18));
        g.addColorStop(1, root.fade(root.shadow, 0));
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.arc(cx, cy, R + toothH * 0.98, 0, Math.PI * 2);
        ctx.fill();

        // sombra proyectada (leve desplazamiento abajo-derecha)
        ctx.save();
        ctx.translate(2, 5);
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        ctx.fillStyle = root.fade(root.shadow, 0.45);
        ctx.fill();
        ctx.restore();

        // --- 2. cuerpo con luz direccional ---
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R * 0.7, cy + R);
        g.addColorStop(0, root.fade(root.tone(root.face, 0.37, 0.18), 0.985));
        g.addColorStop(0.45, root.fade(root.face, 0.985));
        g.addColorStop(1, root.fade(root.faceDark, 0.99));
        ctx.fillStyle = g;
        ctx.fill();
        ctx.lineWidth = 2.2;
        ctx.strokeStyle = root.fade(root.shadow, 0.95);
        ctx.stroke();

        // --- 3. aro/corona (recortado a la silueta: los valles quedan huecos) ---
        ctx.save();
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        ctx.clip();
        root.annulus(ctx, cx, cy, outer + toothH * 0.5, rimInner);
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R, cy + R);
        g.addColorStop(0, root.fade(root.rimLight, 1));
        g.addColorStop(0.45, root.fade(root.rim, 1));
        g.addColorStop(1, root.fade(root.tone(root.rim, 0.30, 0.18), 1));
        ctx.fillStyle = g;
        ctx.fill();

        // ranuras concéntricas del aro
        ctx.lineWidth = 1.2;
        ctx.strokeStyle = root.fade(root.shadow, 0.50);
        ctx.beginPath();
        ctx.arc(cx, cy, (rimInner + base) / 2, 0, Math.PI * 2);
        ctx.stroke();
        ctx.lineWidth = 1.0;
        ctx.strokeStyle = root.fade(root.tone(root.rim, 0.62, 0.16), 0.30);
        ctx.beginPath();
        ctx.arc(cx, cy, (rimInner + base) / 2 + 1.5, 0, Math.PI * 2);
        ctx.stroke();

        // flancos de los dientes + cresta iluminada
        for (let i = 0; i < teeth; ++i) {
            const a = -Math.PI / 2 + i * pitch;
            ctx.lineWidth = 2.0;
            ctx.strokeStyle = root.fade(root.shadow, 0.60);
            for (let s = -1; s <= 1; s += 2) {
                const a0 = a + s * pitch * root.rootFrac / 2;
                const a1 = a + s * pitch * root.tipFrac / 2;
                ctx.beginPath();
                ctx.moveTo(cx + Math.cos(a0) * base, cy + Math.sin(a0) * base);
                ctx.lineTo(cx + Math.cos(a1) * outer, cy + Math.sin(a1) * outer);
                ctx.stroke();
            }
            ctx.lineWidth = 2.2;
            ctx.strokeStyle = root.fade(root.tone(root.highlight, 0.72, 0.14), 0.50);
            ctx.beginPath();
            ctx.arc(cx, cy, outer - 1.5, a - pitch * root.tipFrac / 2, a + pitch * root.tipFrac / 2);
            ctx.stroke();
        }

        // bisel del aro: interior oscuro y exterior iluminado arriba-izquierda
        ctx.lineWidth = 1.6;
        ctx.strokeStyle = root.fade(root.shadow, 0.80);
        ctx.beginPath();
        ctx.arc(cx, cy, rimInner, 0, Math.PI * 2);
        ctx.stroke();
        ctx.lineWidth = 1.0;
        ctx.strokeStyle = root.fade(root.rimLight, 0.35);
        ctx.beginPath();
        ctx.arc(cx, cy, rimInner + 2, 0, Math.PI * 2);
        ctx.stroke();
        ctx.lineWidth = 2.4;
        ctx.strokeStyle = root.fade(root.tone(root.highlight, 0.70, 0.14), 0.50);
        ctx.beginPath();
        ctx.arc(cx, cy, outer - 2, Math.PI * 0.92, Math.PI * 1.95);
        ctx.stroke();
        ctx.strokeStyle = root.fade(root.shadow, 0.55);
        ctx.beginPath();
        ctx.arc(cx, cy, outer - 2, Math.PI * 1.95, Math.PI * 2.92);
        ctx.stroke();
        ctx.restore();

        // --- 4. ranura de raíz (separa dientes del aro) ---
        ctx.lineWidth = 2.2;
        ctx.strokeStyle = root.fade(root.shadow, 0.80);
        ctx.beginPath();
        ctx.arc(cx, cy, base, 0, Math.PI * 2);
        ctx.stroke();
        ctx.lineWidth = 1.1;
        ctx.strokeStyle = root.fade(root.highlight, 0.28);
        ctx.beginPath();
        ctx.arc(cx, cy, base + 2.5, 0, Math.PI * 2);
        ctx.stroke();

        // --- 5. alma hundida: ranuras de torno + tornillos + marcas ---
        root.annulus(ctx, cx, cy, webOuter, webInner);
        g = ctx.createRadialGradient(cx, cy, webInner, cx, cy, webOuter);
        g.addColorStop(0, root.fade(root.tone(root.face, 0.24, 0.18), 0.50));
        g.addColorStop(1, root.fade(root.tone(root.face, 0.16, 0.18), 0.62));
        ctx.fillStyle = g;
        ctx.fill();

        const webSpan = webOuter - webInner;
        for (let k = 1; k <= 5; ++k) {
            const rr = webInner + webSpan * (0.04 + k * 0.16);
            ctx.lineWidth = 1.0;
            ctx.strokeStyle = root.fade(root.shadow, 0.45);
            ctx.beginPath();
            ctx.arc(cx, cy, rr, 0, Math.PI * 2);
            ctx.stroke();
            ctx.strokeStyle = root.fade(root.highlight, 0.05);
            ctx.beginPath();
            ctx.arc(cx, cy, rr + 1.5, 0, Math.PI * 2);
            ctx.stroke();
        }

        // Radios del volante: van en los VALLES (entre tarjetas), así se ven
        // siempre y estructuran el alma en vez de dejarla como un disco plano.
        for (let i = 0; i < teeth; ++i) {
            const a = -Math.PI / 2 + (i + 0.5) * pitch;
            const w = toothH * 0.34;
            const r0 = webInner + 6;
            const r1 = webOuter - 6;
            ctx.save();
            ctx.translate(cx, cy);
            ctx.rotate(a);
            root.roundRect(ctx, -w / 2, -r1, w, r1 - r0, w / 2);
            ctx.fillStyle = root.fade(root.tone(root.face, 0.33, 0.18), 0.55);
            ctx.fill();
            ctx.lineWidth = 1.0;
            ctx.strokeStyle = root.fade(root.shadow, 0.50);
            ctx.stroke();
            ctx.restore();
        }

        for (let i = 0; i < teeth; ++i) {
            const a = -Math.PI / 2 + (i + 0.5) * pitch;
            const bx = cx + Math.cos(a) * boltR;
            const by = cy + Math.sin(a) * boltR;
            ctx.beginPath();
            ctx.arc(bx, by, 6, 0, Math.PI * 2);
            ctx.fillStyle = root.fade(root.tone(root.rim, 0.52, 0.18), 1);
            ctx.fill();
            ctx.lineWidth = 1.6;
            ctx.strokeStyle = root.fade(root.shadow, 0.95);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(bx - 1.4, by - 1.4, 2.1, 0, Math.PI * 2);
            ctx.fillStyle = root.fade(root.tone(root.highlight, 0.78, 0.14), 0.45);
            ctx.fill();
            // ranura del tornillo (detalle de cabeza Phillips)
            ctx.beginPath();
            ctx.moveTo(bx - 2.6, by - 2.6);
            ctx.lineTo(bx + 2.6, by + 2.6);
            ctx.lineWidth = 1.0;
            ctx.strokeStyle = root.fade(root.shadow, 0.75);
            ctx.stroke();

            // marca de acento en el valle (orientación del engranaje)
            ctx.lineWidth = 1.5;
            ctx.strokeStyle = root.fade(root.mix(root.accent, AppTheme.fg, 0.2), 0.45);
            ctx.beginPath();
            ctx.moveTo(cx + Math.cos(a) * (rimInner + 1), cy + Math.sin(a) * (rimInner + 1));
            ctx.lineTo(cx + Math.cos(a) * (base + 3), cy + Math.sin(a) * (base + 3));
            ctx.stroke();
        }

        // --- 6. collar del cubo (enmarca el buscador central) ---
        root.annulus(ctx, cx, cy, collarOut, collarIn);
        g = ctx.createLinearGradient(cx - collarOut, cy - collarOut, cx + collarOut, cy + collarOut);
        g.addColorStop(0, root.fade(root.rimLight, 0.97));
        g.addColorStop(1, root.fade(root.tone(root.rim, 0.24, 0.18), 0.97));
        ctx.fillStyle = g;
        ctx.fill();
        ctx.lineWidth = 1.6;
        ctx.strokeStyle = root.fade(root.shadow, 0.95);
        ctx.stroke();
        ctx.lineWidth = 1.0;
        ctx.strokeStyle = root.fade(root.highlight, 0.25);
        ctx.beginPath();
        ctx.arc(cx, cy, collarIn + 1.5, 0, Math.PI * 2);
        ctx.stroke();

        for (let i = 0; i < 8; ++i) {
            const a = -Math.PI / 2 + i * (Math.PI * 2 / 8);
            const bx = cx + Math.cos(a) * ((collarIn + collarOut) / 2);
            const by = cy + Math.sin(a) * ((collarIn + collarOut) / 2);
            ctx.beginPath();
            ctx.arc(bx, by, 3.4, 0, Math.PI * 2);
            ctx.fillStyle = root.fade(root.tone(root.highlight, 0.78, 0.14), 0.95);
            ctx.fill();
            ctx.lineWidth = 1.0;
            ctx.strokeStyle = root.fade(root.shadow, 0.90);
            ctx.stroke();
        }

        // --- 7. eje central (visible en los satélites; el hub tapa el resto) ---
        ctx.beginPath();
        ctx.arc(cx, cy, hubR * 0.42, 0, Math.PI * 2);
        ctx.fillStyle = root.fade(root.shadow, 0.55);
        ctx.fill();
        ctx.lineWidth = 1.4;
        ctx.strokeStyle = root.fade(root.tone(root.rim, 0.50, 0.18), 0.80);
        ctx.stroke();
        ctx.beginPath();
        ctx.arc(cx, cy, hubR * 0.30, 0, Math.PI * 2);
        ctx.strokeStyle = root.fade(root.highlight, 0.20);
        ctx.stroke();
    }

    // ============================================================
    // Engranaje de fondo del Overview (marca de agua, sin cubo)
    // ============================================================
    // Silueta de baja opacidad + aro + marcas de acento. `t` (0..1) tiñe el
    // metal hacia el acento cuando el workspace está activo/seleccionado.
    function paintWatermark(ctx, w, h, R, toothH, teeth, t) {
        const cx = w / 2;
        const cy = h / 2;
        const outer = root.outerRadius(R, toothH);
        const base = root.baseRadius(R, toothH);
        if (!(R > 0) || !(outer > 1.2) || teeth < 3)
            return;
        const rimInner = base - toothH * 0.58;
        const pitch = (Math.PI * 2) / teeth;
        const tint = root.mix(root.rim, root.accent, 0.35 * t);

        // Halo ambiental
        let g = ctx.createRadialGradient(cx, cy, base * 0.75, cx, cy, outer * 1.08);
        g.addColorStop(0, root.fade(root.shadow, 0));
        g.addColorStop(0.82, root.fade(root.shadow, 0.12 + 0.10 * t));
        g.addColorStop(1, root.fade(root.shadow, 0));
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.arc(cx, cy, outer * 1.08, 0, Math.PI * 2);
        ctx.fill();

        // Silueta tenue
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R, cy + R);
        g.addColorStop(0, root.fade(root.tone(root.face, 0.40, 0.18), 0.14 + 0.10 * t));
        g.addColorStop(1, root.fade(root.shadow, 0.10 + 0.08 * t));
        ctx.fillStyle = g;
        ctx.fill();

        // Aro recortado a la silueta
        ctx.save();
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        ctx.clip();
        root.annulus(ctx, cx, cy, outer + toothH * 0.5, rimInner);
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R, cy + R);
        g.addColorStop(0, root.fade(root.tone(tint, 0.52, 0.18), 0.20 + 0.22 * t));
        g.addColorStop(0.5, root.fade(tint, 0.14 + 0.18 * t));
        g.addColorStop(1, root.fade(root.tone(tint, 0.28, 0.18), 0.12 + 0.16 * t));
        ctx.fillStyle = g;
        ctx.fill();

        // Ranuras concéntricas del aro
        ctx.lineWidth = Math.max(1, toothH * 0.07);
        ctx.strokeStyle = root.fade(root.shadow, 0.26 + 0.10 * t);
        ctx.beginPath();
        ctx.arc(cx, cy, (rimInner + base) / 2, 0, Math.PI * 2);
        ctx.stroke();
        ctx.strokeStyle = root.fade(root.highlight, 0.10 + 0.10 * t);
        ctx.beginPath();
        ctx.arc(cx, cy, (rimInner + base) / 2 + 1.5, 0, Math.PI * 2);
        ctx.stroke();

        // Crestas iluminadas de los dientes
        for (let i = 0; i < teeth; ++i) {
            const a = -Math.PI / 2 + i * pitch;
            ctx.lineWidth = Math.max(1, toothH * 0.08);
            ctx.strokeStyle = root.fade(root.highlight, 0.14 + 0.18 * t);
            ctx.beginPath();
            ctx.arc(cx, cy, outer - 1.5, a - pitch * root.tipFrac / 2, a + pitch * root.tipFrac / 2);
            ctx.stroke();
        }
        ctx.restore();

        // Bisel y ranura de raíz
        ctx.lineWidth = Math.max(1, toothH * 0.08);
        ctx.strokeStyle = root.fade(root.shadow, 0.30);
        ctx.beginPath();
        ctx.arc(cx, cy, rimInner, 0, Math.PI * 2);
        ctx.stroke();
        ctx.lineWidth = Math.max(1, toothH * 0.09);
        ctx.strokeStyle = root.fade(root.shadow, 0.34);
        ctx.beginPath();
        ctx.arc(cx, cy, base, 0, Math.PI * 2);
        ctx.stroke();
        ctx.strokeStyle = root.fade(root.highlight, 0.10 + 0.08 * t);
        ctx.beginPath();
        ctx.arc(cx, cy, base + 2, 0, Math.PI * 2);
        ctx.stroke();

        // Marcas de acento en los valles (orientación del engranaje)
        ctx.lineWidth = Math.max(1, toothH * 0.07);
        ctx.strokeStyle = root.fade(root.mix(root.accent, AppTheme.fg, 0.2), 0.18 + 0.42 * t);
        for (let i = 0; i < teeth; ++i) {
            const a = -Math.PI / 2 + (i + 0.5) * pitch;
            ctx.beginPath();
            ctx.moveTo(cx + Math.cos(a) * (rimInner + 1), cy + Math.sin(a) * (rimInner + 1));
            ctx.lineTo(cx + Math.cos(a) * (base - 1), cy + Math.sin(a) * (base - 1));
            ctx.stroke();
        }
    }

    // ============================================================
    // Mini-engranaje del picker (imagen dentro, sin cubo visible)
    // ============================================================
    // `t` = progreso de foco 0..1 (tiñe el aro y el contorno de accent).
    function paintMini(ctx, w, h, R, toothH, teeth, t, current, hovered) {
        const cx = w / 2;
        const cy = h / 2;
        const outer = root.outerRadius(R, toothH);
        const base = root.baseRadius(R, toothH);
        const rimInner = root.miniInnerRadius(R, toothH);
        const pitch = (Math.PI * 2) / teeth;

        // sombra
        let g = ctx.createRadialGradient(cx, cy, R * 0.6, cx, cy, R + toothH * 0.92);
        g.addColorStop(0, root.fade(root.shadow, 0));
        g.addColorStop(0.75, root.fade(root.shadow, 0.35));
        g.addColorStop(1, root.fade(root.shadow, 0));
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.arc(cx, cy, R + toothH * 0.92, 0, Math.PI * 2);
        ctx.fill();

        // cuerpo
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R * 0.7, cy + R);
        g.addColorStop(0, root.fade(root.tone(root.face, 0.34, 0.18), 0.98));
        g.addColorStop(1, root.fade(root.faceDark, 0.98));
        ctx.fillStyle = g;
        ctx.fill();

        // aro (recortado a la silueta)
        ctx.save();
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        ctx.clip();
        const rimTint = root.mix(root.rim, root.accent, 0.22 * t);
        root.annulus(ctx, cx, cy, outer + toothH * 0.5, rimInner);
        g = ctx.createLinearGradient(cx - R, cy - R, cx + R, cy + R);
        g.addColorStop(0, root.fade(root.tone(rimTint, 0.56, 0.18), 1));
        g.addColorStop(0.45, root.fade(rimTint, 1));
        g.addColorStop(1, root.fade(root.tone(rimTint, 0.30, 0.18), 1));
        ctx.fillStyle = g;
        ctx.fill();

        // bisel interno (junto a la imagen) y ranura de raíz que separa el aro
        // de los dientes; sin ellas el mini-engranaje se lee como un recorte
        // plano en vez de metal mecanizado.
        ctx.lineWidth = 1.0;
        ctx.strokeStyle = root.fade(root.highlight, 0.20);
        ctx.beginPath();
        ctx.arc(cx, cy, rimInner + 1.8, 0, Math.PI * 2);
        ctx.stroke();
        ctx.lineWidth = 1.1;
        ctx.strokeStyle = root.fade(root.shadow, 0.45);
        ctx.beginPath();
        ctx.arc(cx, cy, base, 0, Math.PI * 2);
        ctx.stroke();
        ctx.lineWidth = 0.9;
        ctx.strokeStyle = root.fade(root.highlight, 0.10);
        ctx.beginPath();
        ctx.arc(cx, cy, base + 1.6, 0, Math.PI * 2);
        ctx.stroke();
        // luz direccional sobre el aro (arco superior-izquierdo)
        ctx.lineWidth = 1.4;
        ctx.strokeStyle = root.fade(root.tone(root.highlight, 0.72, 0.14), 0.22);
        ctx.beginPath();
        ctx.arc(cx, cy, (rimInner + base) / 2, Math.PI * 1.05, Math.PI * 1.65);
        ctx.stroke();

        // cresta iluminada + bisel superior
        ctx.lineWidth = 1.6;
        ctx.strokeStyle = root.fade(root.tone(root.highlight, 0.72, 0.14), 0.45 + 0.25 * t);
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        ctx.stroke();
        ctx.lineWidth = 1.0;
        ctx.strokeStyle = root.fade(root.shadow, 0.55);
        ctx.beginPath();
        ctx.arc(cx, cy, rimInner, 0, Math.PI * 2);
        ctx.stroke();

        // marcas en los valles: accent si el engranaje tiene el foco
        ctx.lineWidth = 1.1;
        ctx.strokeStyle = root.fade(t > 0 ? root.accent : root.edge, 0.18 + 0.45 * t);
        for (let i = 0; i < teeth; ++i) {
            const a = -Math.PI / 2 + (i + 0.5) * pitch;
            ctx.beginPath();
            ctx.moveTo(cx + Math.cos(a) * (rimInner + 1.5), cy + Math.sin(a) * (rimInner + 1.5));
            ctx.lineTo(cx + Math.cos(a) * (base - 1), cy + Math.sin(a) * (base - 1));
            ctx.stroke();
        }
        ctx.restore();

        // contorno: foco accent, actual accent tenue, hover accent medio
        let ring;
        let ringW;
        if (t > 0) {
            ring = root.fade(root.accent, 0.60 + 0.40 * t);
            ringW = 2 + 2 * t;
        } else if (current) {
            ring = root.fade(root.accent, 0.35);
            ringW = 1.5;
        } else if (hovered) {
            ring = root.fade(root.accent, 0.55);
            ringW = 1.5;
        } else {
            ring = root.fade(root.edge, 0.55);
            ringW = 1.3;
        }
        ctx.lineWidth = ringW;
        ctx.strokeStyle = ring;
        root.gearPath(ctx, cx, cy, R, toothH, teeth);
        ctx.stroke();
    }

    // Radio interior del aro: la imagen del picker se dibuja justo dentro.
    function miniInnerRadius(R, toothH) {
        return root.baseRadius(R, toothH) - toothH * 0.5;
    }
}
