// widgets/control/GearDial.qml
// Dial circular con forma de engranaje para mostrar el volumen maestro de
// Audio. Es solo visual (no interactivo): el valor se ajusta con los botones
// −/+ y el deslizador de la tarjeta.
// La corona es un engranaje real dibujado en Canvas: los dientes se encienden
// con el nivel actual y solo se repinta cuando cambia el valor o el color.
import QtQuick
import qs.globals

Item {
    id: root

    property real from: 0
    property real to: 1.5
    property real value: 0
    property bool enabled: true
    property color accentColor: AppTheme.accent
    property int dialSize: 132
    property int toothCount: 16

    implicitWidth: root.dialSize
    implicitHeight: root.dialSize

    readonly property real ratio: root.to > root.from
        ? Math.max(0, Math.min(1, (root.value - root.from) / (root.to - root.from)))
        : 0
    readonly property int percent: Math.round(Math.max(0, root.value) * 100)
    readonly property int litTeeth: Math.round(root.ratio * root.toothCount)

    opacity: root.enabled ? 1 : 0.45

    Behavior on opacity { NumberAnimation { duration: 150 } }

    // Halo exterior redondo.
    Rectangle {
        anchors.centerIn: parent
        width: root.dialSize
        height: root.dialSize
        radius: width / 2
        color: Qt.alpha(root.accentColor, 0.04)
        border.width: 1
        border.color: Qt.alpha(root.accentColor, 0.16)
    }

    // Corona de engranaje + aro interior. Se repinta solo cuando cambia el
    // nivel o el color; sin animaciones continuas para no gastar CPU.
    Canvas {
        id: gear

        anchors.fill: parent
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        Connections {
            target: root
            function onRatioChanged() { gear.requestPaint() }
            function onAccentColorChanged() { gear.requestPaint() }
            function onLitTeethChanged() { gear.requestPaint() }
        }

        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            const s = Math.min(width, height)
            ctx.clearRect(0, 0, width, height)
            if (s <= 0) return

            const cx = width / 2
            const cy = height / 2
            const outer = s / 2 - 5          // punta de los dientes
            const base = outer - 10          // raíz de los dientes
            const inner = s * 0.30           // disco central

            const accent = root.accentColor
            const dim = Qt.rgba(accent.r, accent.g, accent.b, 0.14)
            const bright = Qt.rgba(accent.r, accent.g, accent.b, 0.90)
            const ring = Qt.rgba(accent.r, accent.g, accent.b, 0.13)

            // Aro del cuerpo del engranaje.
            ctx.beginPath()
            ctx.lineWidth = Math.max(4, base - inner)
            ctx.strokeStyle = ring
            ctx.arc(cx, cy, (base + inner) / 2, 0, Math.PI * 2)
            ctx.stroke()

            // Dientes trapezoidales repartidos uniformemente.
            const pitch = Math.PI * 2 / root.toothCount
            const halfBase = pitch * 0.24
            const halfTip = pitch * 0.15
            for (let i = 0; i < root.toothCount; ++i) {
                const a = -Math.PI / 2 + i * pitch
                ctx.beginPath()
                ctx.moveTo(cx + Math.cos(a - halfBase) * base, cy + Math.sin(a - halfBase) * base)
                ctx.lineTo(cx + Math.cos(a - halfTip) * outer, cy + Math.sin(a - halfTip) * outer)
                ctx.lineTo(cx + Math.cos(a + halfTip) * outer, cy + Math.sin(a + halfTip) * outer)
                ctx.lineTo(cx + Math.cos(a + halfBase) * base, cy + Math.sin(a + halfBase) * base)
                ctx.closePath()
                ctx.fillStyle = i < root.litTeeth ? bright : dim
                ctx.fill()
            }

            // Disco central oscuro con borde de acento.
            ctx.beginPath()
            ctx.arc(cx, cy, inner, 0, Math.PI * 2)
            ctx.fillStyle = Qt.rgba(AppTheme.bg.r, AppTheme.bg.g, AppTheme.bg.b, 0.92)
            ctx.fill()
            ctx.lineWidth = 1.5
            ctx.strokeStyle = Qt.rgba(accent.r, accent.g, accent.b, 0.42)
            ctx.stroke()

            // Anillo fino decorativo interior.
            ctx.beginPath()
            ctx.arc(cx, cy, inner - 5, 0, Math.PI * 2)
            ctx.lineWidth = 1
            ctx.strokeStyle = Qt.rgba(accent.r, accent.g, accent.b, 0.10)
            ctx.stroke()
        }
    }

    // Núcleo central con el porcentaje.
    Column {
        anchors.centerIn: parent
        spacing: 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.percent + "%"
            font.family: AppTheme.fontLayout
            font.pixelSize: Math.round(root.dialSize * 0.19)
            font.weight: Font.Bold
            color: root.accentColor
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "VOLUMEN"
            font.family: AppTheme.fontLayout
            font.pixelSize: AppTheme.fontTiny
            font.weight: Font.Bold
            font.letterSpacing: 1.2
            color: AppTheme.textTertiary
        }
    }
}
