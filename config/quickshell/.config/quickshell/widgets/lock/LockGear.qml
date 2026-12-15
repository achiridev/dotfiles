// widgets/lock/LockGear.qml
// Engranaje Canvas del lock. La geometría se pinta una sola vez (o al cambiar
// tamaño/paleta); el giro lo hace la rotación del Item, no un repintado.
import QtQuick
import qs.globals
import qs.services

Item {
    id: root

    property real radius: 120
    property int teeth: 24
    property real toothHeight: Math.max(4, radius * 0.14)
    property real holeRadius: radius * 0.44
    property int spokes: 6

    property bool spinning: false
    property real speed: 1
    property int direction: 1

    // Impulso por tecla (grados) y retroceso por error; los anima el padre.
    property real impulse: 0
    property real errorShift: 0

    implicitWidth: radius * 2 + toothHeight * 1.4
    implicitHeight: implicitWidth

    rotation: angle + impulse + errorShift

    property real angle: 0

    NumberAnimation on angle {
        id: spin
        from: 0
        to: 360 * root.direction
        duration: Math.max(900, 44000 / Math.max(0.08, root.speed))
        loops: Animation.Infinite
        running: root.spinning
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            LockStyle.paintGear(ctx, width, height,
                                root.radius, root.toothHeight, root.teeth,
                                root.holeRadius, root.spokes)
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        Connections {
            target: AppTheme
            function onPaletteChanged() { canvas.requestPaint() }
        }
        Connections {
            target: SettingsService
            function onLockUseWallustChanged() { canvas.requestPaint() }
        }
    }

    onRadiusChanged: canvas.requestPaint()
    onToothHeightChanged: canvas.requestPaint()
    onHoleRadiusChanged: canvas.requestPaint()
    onTeethChanged: canvas.requestPaint()
    onSpokesChanged: canvas.requestPaint()
}
