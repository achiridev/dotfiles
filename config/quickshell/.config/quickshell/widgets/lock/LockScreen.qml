// widgets/lock/LockScreen.qml
// Composición completa del lock para una pantalla. Reutilizable como preview
// en el Panel de Control inyectando un `ctx` de prueba.
import QtQuick
import qs.globals
import qs.services

Item {
    id: root

    // ctx expone: stage, password, message, attempts, typedCount, errorPulse,
    // secure y (solo el real) arm/setPassword/submit/cancel.
    property var ctx: LockService
    property bool interactive: false
    property bool preview: false
    property string backgroundPath: LockService.backgroundPath

    readonly property real s: Math.min(width / 1920, height / 1080)

    focus: root.interactive

    LockBackground {
        anchors.fill: parent
        path: root.backgroundPath
        vignette: SettingsService.lockVignette
    }

    // Engranajes decorativos de esquina (desactivables desde el panel).
    LockCornerGears {
        anchors.fill: parent
        s: root.s
    }

    LockClock {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 60 * root.s
        s: root.s
        showTime: SettingsService.lockShowClock
        showDate: SettingsService.lockShowDate
        visible: SettingsService.lockShowClock || SettingsService.lockShowDate
    }

    LockVault {
        anchors.fill: parent
        stage: root.ctx ? root.ctx.stage : "dormant"
        password: root.ctx ? root.ctx.password : ""
        message: root.ctx ? root.ctx.message : ""
        attempts: root.ctx ? root.ctx.attempts : 0
        typedCount: root.ctx ? root.ctx.typedCount : 0
        errorPulse: root.ctx ? root.ctx.errorPulse : 0
        secure: root.ctx ? root.ctx.secure : true
    }

    LockStatus {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 42 * root.s
        s: root.s
        showSystem: SettingsService.lockShowSystem
        secure: root.ctx ? root.ctx.secure : true
        // El warmup invisible no debe animar el parpadeo de "BLOQUEADO".
        active: root.interactive || root.ctx !== LockService
        stage: root.ctx ? root.ctx.stage : "dormant"
    }

    // Destello final de la apertura: bloom radial desde el centro (a 1/4 de
    // resolución; es un degradado suave).
    Canvas {
        id: flash
        width: Math.max(2, Math.ceil(parent.width / 4))
        height: Math.max(2, Math.ceil(parent.height / 4))
        transform: Scale { xScale: 4; yScale: 4 }
        opacity: 0

        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const cx = width / 2
            const cy = height / 2
            const r = Math.max(width, height) * 0.40
            const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r)
            g.addColorStop(0, LockStyle.a(LockStyle.purpleBright, 0.85))
            g.addColorStop(0.38, LockStyle.a(LockStyle.purple, 0.30))
            g.addColorStop(0.75, LockStyle.a(LockStyle.purple, 0.07))
            g.addColorStop(1, LockStyle.a(LockStyle.purple, 0))
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, height)
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    SequentialAnimation {
        id: flashSeq
        PauseAnimation { duration: 900 }
        NumberAnimation { target: flash; property: "opacity"; to: 0.88; duration: 240; easing.type: Easing.OutCubic }
        NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 720; easing.type: Easing.InCubic }
    }

    Connections {
        target: root.ctx
        function onStageChanged() {
            root.syncFocus()
            if (root.ctx && root.ctx.stage === "opening")
                flashSeq.restart()
        }
        function onPasswordChanged() {
            if (input.text !== root.ctx.password)
                input.text = root.ctx.password
        }
    }

    Component.onCompleted: root.syncFocus()

    function syncFocus() {
        if (!root.interactive || !root.ctx)
            return
        if (root.ctx.stage === "armed" || root.ctx.stage === "error")
            input.forceActiveFocus()
        else
            root.forceActiveFocus()
    }

    Keys.onPressed: function(event) {
        if (!root.interactive || !root.ctx)
            return
        if (root.ctx.stage === "dormant") {
            // Cualquier tecla arma el mecanismo (la primera no se escribe).
            if (event.key !== Qt.Key_Escape) {
                if (typeof root.ctx.arm === "function")
                    root.ctx.arm()
            }
            event.accepted = true
        } else if (root.ctx.stage === "error" && event.key === Qt.Key_Escape) {
            if (typeof root.ctx.cancel === "function")
                root.ctx.cancel()
            event.accepted = true
        }
    }

    // ── Despertar ──
    // El repintado tras suspender/DPMS lo fuerza hypridle (after_sleep_cmd y
    // el on-resume del listener DPMS). Aquí solo se recupera el foco: un clic
    // arma el mecanismo si estaba en reposo.
    MouseArea {
        anchors.fill: parent
        enabled: root.interactive && !root.preview
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons

        onClicked: {
            if (!root.ctx)
                return
            if (root.ctx.stage === "dormant" && typeof root.ctx.arm === "function")
                root.ctx.arm()
            root.syncFocus()
        }
    }

    // Entrada real de contraseña. Invisible: los puntos los pinta el panel.
    TextInput {
        id: input
        width: 1
        height: 1
        visible: false

        enabled: root.interactive
            && root.ctx !== null
            && (root.ctx.stage === "armed" || root.ctx.stage === "error")
        focus: enabled
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhHiddenText
        autoScroll: false

        onTextChanged: {
            if (root.interactive && root.ctx
                    && typeof root.ctx.setPassword === "function"
                    && text !== root.ctx.password)
                root.ctx.setPassword(text)
        }

        onAccepted: {
            if (root.interactive && root.ctx && typeof root.ctx.submit === "function")
                root.ctx.submit()
        }

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                if (root.ctx && typeof root.ctx.cancel === "function")
                    root.ctx.cancel()
                event.accepted = true
                return
            }
            // Sin pegar, sin atajos y sin Tab (nada de filtrar secretos).
            if (event.key === Qt.Key_Tab
                    || event.modifiers & Qt.ControlModifier
                    || event.modifiers & Qt.AltModifier
                    || event.modifiers & Qt.MetaModifier) {
                event.accepted = true
            }
        }
    }

    // El input nace con el lock: se enfoca al completarse y cuando toca.
    Timer {
        interval: 60
        repeat: false
        running: root.interactive
        onTriggered: root.syncFocus()
    }
}
