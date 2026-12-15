// widgets/lock/LockCornerGears.qml
// Cuatro engranajes decorativos en las esquinas de la pantalla de bloqueo.
// Puramente estético y completamente estático: no reciben input, no giran y
// no repintan (así el lock en reposo no gasta frames). Se desactivan con
// SettingsService.lockCornerGears (Panel de Control → Bloqueo).
import QtQuick
import qs.services

Item {
    id: root

    property real s: 1

    visible: SettingsService.lockCornerGears
    opacity: 0.34

    // Centro de cada engranaje en fracción de la pantalla (parcialmente
    // fuera de cuadro para que solo asome el sector del engranaje).
    readonly property var layout: [
        { r: 210, cx: 0.045, cy: 0.080, teeth: 30, spokes: 8 },
        { r: 150, cx: 0.960, cy: 0.120, teeth: 22, spokes: 6 },
        { r: 130, cx: 0.055, cy: 0.930, teeth: 20, spokes: 6 },
        { r: 185, cx: 0.965, cy: 0.905, teeth: 26, spokes: 8 }
    ]

    Repeater {
        model: root.layout

        delegate: LockGear {
            required property var modelData

            readonly property real gearRadius: modelData.r * root.s

            // Un poco de aire alrededor del engranaje: el halo y la sombra se
            // pintan fuera del radio nominal y no deben quedar recortados.
            width: gearRadius * 2 + toothHeight * 1.6
            height: width
            radius: gearRadius
            toothHeight: radius * 0.16
            holeRadius: radius * 0.46
            teeth: modelData.teeth
            spokes: modelData.spokes

            x: root.width * modelData.cx - width / 2
            y: root.height * modelData.cy - height / 2
        }
    }
}
