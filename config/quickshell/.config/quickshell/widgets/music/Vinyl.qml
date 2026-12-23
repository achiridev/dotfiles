// widgets/music/Vinyl.qml
import QtQuick
import QtQuick.Effects

import qs.globals
import qs.services

// Disco de vinilo para el reproductor del popup.
//  - El plato gira SOLO mientras hay reproducción (giro lento por defecto).
//  - La carátula se recorta en círculo y hace crossfade al cambiar de pista.
//  - La rotación nunca se reinicia: pausa/resume conservan el ángulo actual.
//  - Surcos y brillo se pintan una vez; la animación es solo transform.
Item {
    id: root

    property string source: ""
    property bool playing: false
    property int size: 128
    property bool showTonearm: true
    // Giro calmado (~6 s/vuelta) en lugar del 33⅓ RPM realista.
    property real rpm: 10

    property bool showA: true
    property string artA: ""
    property string artB: ""

    readonly property int labelSize: Math.round(root.size * 0.38)
    readonly property int spinMs: Math.max(200, Math.round(60000 / root.rpm))
    readonly property real armRestAngle: 22
    readonly property real armPlayingAngle: -10
    readonly property bool hovered: hover.hovered
    readonly property bool artReady: (root.showA ? imageA : imageB).status === Image.Ready
    readonly property bool hasArt: root.source.length > 0 && root.artReady
    readonly property color grooveColor: Qt.alpha(AppTheme.fg, 0.11)

    implicitWidth: root.size
    implicitHeight: root.size

    scale: root.hovered ? 1.04 : 1.0
    Behavior on scale {
        NumberAnimation { duration: AppState.musicAnimBase; easing.type: Easing.OutCubic }
    }

    onSourceChanged: {
        if (root.showA) {
            root.artB = root.source
            root.showA = false
        } else {
            root.artA = root.source
            root.showA = true
        }
        pulseAnim.restart()
    }

    onPlayingChanged: {
        if (root.playing) {
            if (spin.paused) spin.resume()
            else if (!spin.running) spin.start()
        } else if (spin.running) {
            spin.pause()
        }
    }

    Component.onCompleted: {
        // Si se instancia ya reproduciendo (p. ej. tras carga perezosa del
        // popup), onPlayingChanged no llega a dispararse.
        if (root.playing) {
            if (spin.paused) spin.resume()
            else if (!spin.running) spin.start()
        }
    }

    // Halo que late al cambiar de pista.
    Rectangle {
        id: halo
        anchors.centerIn: parent
        width: root.size + 12
        height: root.size + 12
        radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(AppTheme.musicAccent, 0.55)
        opacity: 0.35
        scale: 1.0
        z: 1
    }

    SequentialAnimation {
        id: pulseAnim
        ParallelAnimation {
            NumberAnimation {
                target: halo; property: "scale"; to: 1.14
                duration: AppState.musicAnimBase; easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: halo; property: "opacity"; to: 0.9
                duration: AppState.musicAnimBase; easing.type: Easing.OutCubic
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: halo; property: "scale"; to: 1.0
                duration: AppState.musicAnimSlow * 2; easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: halo; property: "opacity"; to: 0.35
                duration: AppState.musicAnimSlow * 2; easing.type: Easing.OutCubic
            }
        }
    }

    // Anillo de hover (separado del halo para que el pulso no pise el binding).
    Rectangle {
        anchors.centerIn: parent
        width: root.size + 6
        height: root.size + 6
        radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(AppTheme.musicAccentBright, 0.8)
        opacity: root.hovered ? 0.8 : 0
        z: 2
        Behavior on opacity { NumberAnimation { duration: AppState.musicAnimFast } }
    }

    // Máscara circular para la etiqueta (patrón MultiEffect del repo).
    Item {
        id: labelMask
        width: root.labelSize
        height: root.labelSize
        visible: false
        layer.enabled: true
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            radius: parent.width / 2
        }
    }

    // ============ PLATO (único elemento animado) ============
    Item {
        id: platter
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Qt.alpha(AppTheme.color0, 0.98)
            border.width: 1
            border.color: Qt.alpha(AppTheme.fg, 0.12)
        }

        // Surcos: se pintan una sola vez (Canvas.Static).
        Canvas {
            id: grooves
            anchors.fill: parent
            renderStrategy: Canvas.Immediate
            antialiasing: true

            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                const cx = width / 2
                const cy = height / 2
                const outer = width / 2 - 2
                const inner = root.labelSize / 2 + 3
                ctx.lineWidth = 1
                ctx.strokeStyle = root.grooveColor
                let ring = 0
                for (let r = outer; r > inner; r -= 3) {
                    ctx.globalAlpha = ring % 3 === 0 ? 1.0 : 0.5
                    ctx.beginPath()
                    ctx.arc(cx, cy, r, 0, Math.PI * 2)
                    ctx.stroke()
                    ring++
                }
                ctx.globalAlpha = 1.0
            }

            Connections {
                target: root
                function onGrooveColorChanged() { grooves.requestPaint() }
                function onLabelSizeChanged() { grooves.requestPaint() }
            }
        }

        // Etiqueta central con la carátula en círculo y crossfade.
        Item {
            id: label
            width: root.labelSize
            height: root.labelSize
            anchors.centerIn: parent
            layer.enabled: true
            layer.smooth: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: labelMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.alpha(AppTheme.musicAccent, 0.5) }
                    GradientStop { position: 1.0; color: Qt.alpha(AppTheme.color4, 0.3) }
                }
            }

            Image {
                id: imageA
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                source: root.artA
                sourceSize: Qt.size(root.labelSize * 2, root.labelSize * 2)
                asynchronous: true
                smooth: true
                cache: true
                opacity: root.showA ? 1 : 0
                visible: opacity > 0
                Behavior on opacity {
                    NumberAnimation { duration: AppState.musicAnimSlow; easing.type: Easing.OutCubic }
                }
            }

            Image {
                id: imageB
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                source: root.artB
                sourceSize: Qt.size(root.labelSize * 2, root.labelSize * 2)
                asynchronous: true
                smooth: true
                cache: true
                opacity: root.showA ? 0 : 1
                visible: opacity > 0
                Behavior on opacity {
                    NumberAnimation { duration: AppState.musicAnimSlow; easing.type: Easing.OutCubic }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: !root.hasArt
                text: "󰎆"
                font.family: AppTheme.fontMono
                font.pixelSize: Math.max(12, root.labelSize * 0.42)
                color: Qt.alpha(AppTheme.fg, 0.8)
            }
        }

        // Agujero del eje.
        Rectangle {
            width: Math.max(4, root.size * 0.045)
            height: width
            radius: width / 2
            anchors.centerIn: parent
            color: AppTheme.bg
            border.width: 1
            border.color: Qt.alpha(AppTheme.fg, 0.35)
            z: 1
        }
    }

    // Giro continuo: 33⅓ RPM. pause()/resume() conservan el ángulo.
    NumberAnimation {
        id: spin
        target: platter
        property: "rotation"
        from: 0
        to: 360
        duration: root.spinMs
        loops: Animation.Infinite
        easing.type: Easing.Linear
        running: false
    }

    // Reflejo fijo: la luz no gira con el disco.
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(AppTheme.fg, 0.14) }
            GradientStop { position: 0.35; color: "transparent" }
            GradientStop { position: 0.7; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.alpha(AppTheme.bg, 0.3) }
        }
        z: 3
    }

    // ============ BRAZO DEL TOCADISCOS ============
    Item {
        id: tonearm
        anchors.fill: parent
        visible: root.showTonearm
        z: 5

        Rectangle {
            x: root.size * 0.82
            y: root.size * 0.06
            width: 14
            height: 14
            radius: 7
            color: Qt.alpha(AppTheme.bg, 0.95)
            border.width: 1
            border.color: Qt.alpha(AppTheme.musicAccent, 0.75)
        }

        Item {
            id: arm
            x: root.size * 0.82 + 7
            y: root.size * 0.06 + 7
            width: 0
            height: 0
            rotation: root.playing ? root.armPlayingAngle : root.armRestAngle

            Behavior on rotation {
                NumberAnimation {
                    duration: AppState.musicAnimSlow
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                x: -root.size * 0.56
                y: -2
                width: root.size * 0.56
                height: 4
                radius: 2
                color: Qt.alpha(AppTheme.fg, 0.55)
            }

            Rectangle {
                x: -root.size * 0.56 - 6
                y: -5
                width: 12
                height: 10
                radius: 2
                color: AppTheme.musicAccent
                border.width: 1
                border.color: Qt.alpha(AppTheme.bg, 0.5)
            }

            Rectangle {
                x: -root.size * 0.56 - 2
                y: 4
                width: 2
                height: 5
                color: AppTheme.musicAccentBright
            }
        }
    }

    HoverHandler { id: hover }

    Connections {
        target: MprisService
        function onTrackChanged(reverse) { pulseAnim.restart() }
    }
}
