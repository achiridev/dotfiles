// widgets/overview/OverviewCornerGears.qml
// Decoración mecánica del panel del Overview: un engranaje grande de fondo
// detrás de la cuadrícula y cuatro engranajes en las esquinas. Todo estático
// (se pinta una vez) y sin input. Se desactiva con overviewShowCornerGears.
import QtQuick
import qs.globals

Item {
    id: root

    anchors.fill: parent
    enabled: false
    visible: AppTheme.overviewShowCornerGears

    // Engranaje grande de fondo
    Canvas {
        id: bigGear
        anchors.centerIn: parent
        width: Math.max(parent.width, parent.height) * 1.02
        height: width
        antialiasing: true
        opacity: AppTheme.overviewBackdropGearOpacity

        readonly property real toothH: Math.max(10, width * 0.034)
        readonly property real gearR: Math.max(10, width / 2 - toothH)

        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            GearStyle.paintMini(ctx, width, height, gearR, toothH, 36, 0, false, false);
        }

        Connections {
            target: AppTheme
            function onPaletteChanged() { bigGear.requestPaint() }
        }
    }

    // Engranajes de esquina (parcialmente fuera del panel)
    Repeater {
        model: [
            { cx: 0.02, cy: 0.04, frac: 0.42, teeth: 26, rot: -18 },
            { cx: 0.985, cy: 0.08, frac: 0.34, teeth: 22, rot: 12 },
            { cx: 0.035, cy: 0.965, frac: 0.32, teeth: 20, rot: 9 },
            { cx: 0.97, cy: 0.94, frac: 0.38, teeth: 24, rot: -14 }
        ]

        delegate: Item {
            id: corner
            required property var modelData

            readonly property real s: Math.max(140, Math.min(root.width, root.height) * modelData.frac)
            readonly property real toothH: Math.max(6, s * 0.075)
            readonly property real gearR: Math.max(8, s / 2 - toothH)

            width: s
            height: s
            x: root.width * modelData.cx - s / 2
            y: root.height * modelData.cy - s / 2
            rotation: modelData.rot
            opacity: AppTheme.overviewCornerGearOpacity

            Canvas {
                anchors.fill: parent
                antialiasing: true
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    GearStyle.paintMini(ctx, width, height, corner.gearR, corner.toothH,
                                        corner.modelData.teeth, 0, false, false);
                }
                Connections {
                    target: AppTheme
                    function onPaletteChanged() { requestPaint() }
                }
            }
        }
    }
}
