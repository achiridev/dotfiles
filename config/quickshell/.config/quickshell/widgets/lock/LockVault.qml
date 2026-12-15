// widgets/lock/LockVault.qml
// Bóveda mecánica: marco, pernos, engranajes, puerta central y secuencia de
// apertura. Es puramente visual: el estado llega por propiedades para poder
// reutilizarla como preview en el Panel de Control.
import QtQuick
import qs.globals
import qs.services

Item {
    id: root

    property string stage: "dormant"
    property string password: ""
    property string message: ""
    property int attempts: 0
    property int typedCount: 0
    property int errorPulse: 0
    property bool secure: true

    readonly property real s: Math.min(width / 1920, height / 1080)
    readonly property real scaleFactor: SettingsService.lockVaultScale
    readonly property real unit: 760 * s * scaleFactor
    readonly property real panelScale: s * scaleFactor
    readonly property bool armed: stage !== "dormant"
    readonly property real glow: SettingsService.lockGlow

    // Progreso de activación (0 = reposo, 1 = mecanismo armado).
    property real armProg: 0
    // Retroceso de los engranajes al fallar.
    property real errorShift: 0
    // Sacudida de toda la bóveda al fallar.
    property real shakeX: 0
    // Secuencia de apertura.
    property real openingProgress: 0
    // Giro de los engranajes. Solo activo mientras hay actividad (armar,
    // teclear, error o apertura): si nadie toca nada se detienen y el lock
    // deja de repintar a 60 fps.
    property bool spinActive: false

    Timer {
        id: spinIdle
        interval: 7000
        repeat: false
        onTriggered: root.spinActive = false
    }

    function kickSpin() {
        root.spinActive = true
        spinIdle.restart()
    }

    readonly property real ledLit: Math.min(1, armProg * (0.55 + 0.55 * glow))

    onStageChanged: {
        if (stage === "dormant") {
            armDown.restart()
            openingProgress = 0
            root.spinActive = false
            spinIdle.stop()
        } else {
            armUp.restart()
            root.kickSpin()
            if (stage === "opening")
                openAnim.restart()
        }
    }

    onTypedCountChanged: {
        if (stage !== "dormant")
            root.kickSpin()
    }

    onErrorPulseChanged: {
        if (errorPulse <= 0)
            return
        errSeq.restart()
        shakeSeq.restart()
        root.kickSpin()
    }

    NumberAnimation {
        id: armUp
        target: root
        property: "armProg"
        to: 1
        duration: 780
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: armDown
        target: root
        property: "armProg"
        to: 0
        duration: 420
        easing.type: Easing.InOutCubic
    }
    NumberAnimation {
        id: openAnim
        target: root
        property: "openingProgress"
        from: 0
        to: 1
        duration: 1750
        easing.type: Easing.InOutCubic
    }

    SequentialAnimation {
        id: errSeq
        NumberAnimation {
            target: root
            property: "errorShift"
            to: -16
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "errorShift"
            to: 0
            duration: 560
            easing.type: Easing.OutElastic
        }
    }

    SequentialAnimation {
        id: shakeSeq
        NumberAnimation { target: root; property: "shakeX"; to: -8; duration: 55 }
        NumberAnimation { target: root; property: "shakeX"; to: 8; duration: 55 }
        NumberAnimation { target: root; property: "shakeX"; to: -6; duration: 55 }
        NumberAnimation { target: root; property: "shakeX"; to: 6; duration: 55 }
        NumberAnimation { target: root; property: "shakeX"; to: 0; duration: 120 }
    }

    // ============================================================
    // BÓVEDA
    // ============================================================
    Item {
        id: vault

        width: root.unit
        height: root.unit
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.s * 66
        transform: Translate { x: root.shakeX }

        // Halo ambiental morado detrás del marco.
        Canvas {
            id: ambient
            // Media resolución + escala 2x: mismo degradado, 4x más barato.
            width: root.unit * 0.775
            height: width
            x: (parent.width - width) / 2
            y: (parent.height - height) / 2
            transform: Scale { xScale: 2; yScale: 2 }
            antialiasing: false
            opacity: 0.30 + 0.70 * root.armProg

            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                const cx = width / 2
                const cy = height / 2
                const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, width / 2)
                g.addColorStop(0, LockStyle.a(LockStyle.purple, 0.22))
                g.addColorStop(0.36, LockStyle.a(LockStyle.purple, 0.10))
                g.addColorStop(0.66, LockStyle.a(LockStyle.red, 0.05))
                g.addColorStop(1, LockStyle.a(LockStyle.black, 0))
                ctx.fillStyle = g
                ctx.beginPath()
                ctx.arc(cx, cy, width / 2, 0, Math.PI * 2)
                ctx.fill()
            }

            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
        }

        // Marco exterior.
        Canvas {
            id: frame
            anchors.fill: parent
            antialiasing: true
            opacity: 1 - 0.35 * root.openingProgress

            onPaint: {
                const ctx = getContext("2d")
                LockStyle.paintFrame(ctx, width, height, width / 2 - 9 * root.s)
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            Connections {
                target: AppTheme
                function onPaletteChanged() { frame.requestPaint() }
            }
            Connections {
                target: SettingsService
                function onLockUseWallustChanged() { frame.requestPaint() }
            }
        }

        // LEDs del marco (cascada al armar).
        Repeater {
            model: 12
            delegate: Rectangle {
                required property int index
                readonly property real ang: -Math.PI / 2 + index * (Math.PI * 2 / 12)
                readonly property real orbit: (root.unit / 2 - 9 * root.s) * 0.885
                readonly property real level: Math.max(0, Math.min(1,
                    (root.ledLit - index * 0.035) * 2.0))

                width: Math.max(3, 6 * root.s)
                height: Math.max(7, 16 * root.s)
                radius: width / 2
                x: root.unit / 2 + Math.cos(ang) * orbit - width / 2
                y: root.unit / 2 + Math.sin(ang) * orbit - height / 2
                rotation: ang * 180 / Math.PI + 90
                color: LockStyle.redBright
                opacity: 0.10 + 0.90 * level
                border.width: 1
                border.color: Qt.alpha(LockStyle.black, 0.55)

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 2.6
                    height: width
                    radius: width / 2
                    color: LockStyle.red
                    opacity: level * 0.20
                    z: -1
                }
            }
        }

        // Pernos de seguridad (se retraen al abrir).
        Repeater {
            model: 12
            delegate: LockBolt {
                required property int index
                readonly property real ang: -Math.PI / 2 + index * (Math.PI * 2 / 12)
                readonly property real orbit: (root.unit / 2 - 9 * root.s) * 0.935
                    + 30 * root.s * root.openingProgress

                size: 46 * root.s
                    x: root.unit / 2 + Math.cos(ang) * orbit - width / 2
                y: root.unit / 2 + Math.sin(ang) * orbit - height / 2
                opacity: 1 - root.openingProgress
            }
        }

        // Engranaje central.
        LockGear {
            anchors.centerIn: parent
            radius: 236 * root.s
            toothHeight: 30 * root.s
            teeth: 36
            holeRadius: 168 * root.s
            spokes: 8
            spinning: root.spinActive
            speed: SettingsService.lockGearSpeed * (root.stage === "opening" ? 8 : 1)
            direction: 1
            impulse: root.typedCount * 1.4
            errorShift: root.errorShift
            opacity: 1 - 0.72 * root.openingProgress
        }

        // Engranajes secundarios (dan el paso al teclear).
        Repeater {
            model: 4
            delegate: LockGear {
                required property int index
                readonly property real ang: Math.PI / 4 + index * (Math.PI / 2)
                readonly property real orbit: 238 * root.s

                width: 112 * root.s
                height: width
                radius: 48 * root.s
                toothHeight: 13 * root.s
                holeRadius: 16 * root.s
                teeth: 14
                spokes: 4
                spinning: root.spinActive
                speed: SettingsService.lockGearSpeed * 0.55
                direction: index % 2 === 0 ? -1 : 1
                impulse: root.typedCount * (4 + index) * (index % 2 === 0 ? -1 : 1)
                errorShift: root.errorShift
                    opacity: 1 - 0.55 * root.openingProgress

                x: root.unit / 2 + Math.cos(ang) * orbit - width / 2
                y: root.unit / 2 + Math.sin(ang) * orbit - height / 2
            }
        }

        // Núcleo de luz (detrás de la puerta; emerge al abrir).
        Canvas {
            id: core
            width: root.unit * 0.78
            height: width
            anchors.centerIn: parent
            opacity: root.openingProgress <= 0 ? 0
                   : Math.min(1, root.openingProgress * 2.4)
            scale: 0.16 + 2.6 * root.openingProgress

            onPaint: {
                const ctx = getContext("2d")
                LockStyle.paintCore(ctx, width, height, width / 2)
            }
        }

        // Puerta central.
        Canvas {
            id: door
            width: 334 * root.s
            height: width
            anchors.centerIn: parent
            // Se desvanece rápido: el núcleo de luz debe ocupar su lugar sin
            // dejar un disco oscuro flotando sobre el brillo.
            opacity: Math.max(0, 1 - root.openingProgress * 2.2)
            scale: 1 - 0.7 * root.openingProgress

            onPaint: {
                const ctx = getContext("2d")
                LockStyle.paintDoor(ctx, width, height, width / 2)
            }
            onWidthChanged: requestPaint()

            Connections {
                target: AppTheme
                function onPaletteChanged() { door.requestPaint() }
            }
        }

        // Panel de autenticación.
        LockAuthPanel {
            anchors.centerIn: parent
            s: root.panelScale
            stage: root.stage
            password: root.password
            message: root.message
            attempts: root.attempts
            opacity: root.armed ? (1 - root.openingProgress) : 0
        }

        // Indicador de reposo.
        Column {
            anchors.centerIn: parent
            spacing: 8 * root.s
            opacity: root.armed ? 0 : 1
            scale: root.armed ? 0.94 : 1

            Behavior on opacity { NumberAnimation { duration: 260 } }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String.fromCodePoint(0xf023) // candado
                font.family: AppTheme.fontMono
                font.pixelSize: 46 * root.s
                color: LockStyle.textDim
                opacity: 0.85
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "MECANISMO EN REPOSO"
                font.family: AppTheme.fontMono
                font.pixelSize: 10 * root.s
                font.bold: true
                font.letterSpacing: 2.6 * root.s
                color: LockStyle.textFaint
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "PULSA UNA TECLA"
                font.family: AppTheme.fontMono
                font.pixelSize: 8 * root.s
                font.letterSpacing: 2 * root.s
                color: LockStyle.redBright
                opacity: 0.55
            }
        }
    }
}
