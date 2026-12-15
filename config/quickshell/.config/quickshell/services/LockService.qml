// services/LockService.qml
// Máquina de estados del bloqueo de Quickshell + autenticación PAM.
//
// Estados:
//   dormant  → bóveda en reposo (reloj + estado). Cualquier tecla arma.
//   armed    → engranajes girando y panel de contraseña visible.
//   checking → PAM verificando.
//   error    → fallo: retroceso de engranajes y mensaje; vuelve a armed.
//   opening  → secuencia de apertura; al terminar unlocked.
//
// Seguridad:
//   - No existe unlock por IPC: solo PAM decide.
//   - La contraseña vive en memoria y se vacía tras cada intento.
//   - Si el compositor no confirma el lock (ext-session-lock), se cae a
//     hyprlock para no dejar la sesión sin bloquear.
//   - Un marcador en $XDG_RUNTIME_DIR vuelve a bloquear si Quickshell se
//     reinicia/reload mientras estaba bloqueado (fail-closed).
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

Singleton {
    id: root

    // ============================================================
    // ESTADO
    // ============================================================
    property bool locked: false
    property string stage: "dormant"
    property string password: ""
    property int typedCount: 0
    property int errorPulse: 0
    property string message: ""
    property int attempts: 0
    property bool secure: false

    // Fondo generado por lock-background.sh (ruta absoluta).
    property string backgroundPath: ""

    property bool _fallingBack: false

    signal playSound(string name)

    // ============================================================
    // RUTAS
    // ============================================================
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string markerPath: root.runtimeDir + "/qs-session-locked"
    readonly property string backgroundScript: root.homeDir + "/.local/bin/lock-background.sh"

    // ============================================================
    // MARKER DE BLOQUEO (fail-closed ante reinicios del shell)
    // Lectura con FileView (si no existe, no hay bloqueo pendiente) y
    // escritura con execDetached: crear/vaciar el archivo es trivial y no
    // depende del ciclo async de FileView en mitad de un bloqueo.
    // ============================================================
    property FileView markerFile: FileView {
        path: "file://" + root.markerPath
        blockLoading: true
        preload: true
        printErrors: false

        onLoaded: {
            if (root.markerFile.text().trim() === "1") {
                root.locked = true
                secureTimer.restart()
            }
        }
    }

    function writeMarker(value) {
        const cmd = "printf %s " + JSON.stringify(value) + " > " + JSON.stringify(root.markerPath)
        Quickshell.execDetached(["sh", "-c", cmd])
    }

    // ============================================================
    // ACCIONES PÚBLICAS
    // ============================================================
    function lock() {
        if (root.locked)
            return
        root._fallingBack = false
        root.password = ""
        root.typedCount = 0
        root.attempts = 0
        root.message = ""
        root.stage = "dormant"
        root.errorPulse = 0
        root.secure = false
        root.locked = true
        root.writeMarker("1")
        secureTimer.restart()
        root.refreshBackground(0, 0, false)
    }

    function arm() {
        if (!root.locked)
            return
        if (root.stage === "checking" || root.stage === "opening")
            return
        const wasDormant = root.stage === "dormant"
        if (wasDormant)
            root.playSound("arm")
        root.stage = "armed"
        root.message = ""
    }

    function setPassword(text) {
        if (!root.locked)
            return
        if (root.stage === "checking" || root.stage === "opening")
            return
        if (root.stage === "dormant" || root.stage === "error") {
            root.stage = "armed"
            root.message = ""
        }
        const grew = text.length > root.password.length
        root.password = text
        if (grew) {
            root.typedCount += 1
            root.playSound("key")
        }
    }

    function submit() {
        if (!root.locked || root.stage !== "armed")
            return
        if (root.password.length === 0) {
            root.message = "Introduce la contraseña"
            return
        }

        root.stage = "checking"
        root.message = ""
        root.attempts += 1

        if (pam.active)
            pam.abort()

        if (!pam.start()) {
            root.stage = "error"
            root.message = "PAM no disponible"
            root.errorPulse += 1
            root.playSound("error")
            fallbackTimer.restart()
        }
    }

    function cancel() {
        if (root.stage === "checking" || root.stage === "opening")
            return
        root.stage = "dormant"
        root.password = ""
        root.typedCount = 0
        root.message = ""
    }

    function setSecure(value) {
        if (root.secure === value)
            return
        root.secure = value
        if (value) {
            secureTimer.stop()
        } else if (root.locked) {
            secureTimer.restart()
        }
    }

    function finishUnlock() {
        root.locked = false
        root.secure = false
        root.stage = "dormant"
        root.password = ""
        root.typedCount = 0
        root.attempts = 0
        root.message = ""
        root._fallingBack = false
        root.writeMarker("")
    }

    // ============================================================
    // FALLOS
    // ============================================================
    function _fail(msg) {
        root.stage = "error"
        root.message = msg
        root.password = ""
        root.typedCount = 0
        root.errorPulse += 1
        root.playSound("error")
        errorTimer.restart()
    }

    // Respaldo a hyprlock. Dos escenarios:
    //   release = true  → el compositor nunca confirmó nuestro lock: no hay
    //                     nada en pantalla, así que se suelta y hyprlock toma
    //                     el relevo (el marcador sigue puesto).
    //   release = false → nuestro lock SÍ está activo pero PAM no arranca: no
    //                     se suelta nada (no destapamos la sesión); hyprlock
    //                     será rechazado por el compositor y seguimos aquí.
    function fallbackToHyprlock(release) {
        if (root._fallingBack)
            return
        root._fallingBack = true
        root.stage = "dormant"
        root.password = ""
        root.typedCount = 0
        root.message = "Respaldo: hyprlock"
        secureTimer.stop()
        if (release === true)
            root.locked = false
        hyprlockProcess.running = true
    }

    Timer {
        id: secureTimer
        interval: 4500
        repeat: false
        onTriggered: {
            if (root.locked && !root.secure)
                root.fallbackToHyprlock()
        }
    }

    Timer {
        id: errorTimer
        interval: 1250
        repeat: false
        onTriggered: {
            if (root.locked && root.stage === "error")
                root.stage = "armed"
        }
    }

    Timer {
        id: fallbackTimer
        interval: 1200
        repeat: false
        onTriggered: root.fallbackToHyprlock()
    }

    Timer {
        id: unlockTimer
        interval: 2150
        repeat: false
        onTriggered: root.finishUnlock()
    }

    onLockedChanged: {
        if (!root.locked) {
            secureTimer.stop()
            if (pam.active)
                pam.abort()
        }
    }

    // ============================================================
    // PAM
    // ============================================================
    // Se usa el stack estándar del sistema (equivalente al include login que
    // usa hyprlock). Solo se responde al prompt de contraseña.
    PamContext {
        id: pam
        config: "login"

        onPamMessage: {
            if (root.stage !== "checking")
                return
            if (pam.responseRequired) {
                const secret = root.password
                root.password = ""
                pam.respond(secret)
            }
        }

        onCompleted: function(result) {
            if (root.stage !== "checking")
                return
            if (result === PamResult.Success) {
                root.password = ""
                root.typedCount = 0
                root.message = ""
                root.stage = "opening"
                root.playSound("open")
                unlockTimer.restart()
            } else if (result === PamResult.MaxTries) {
                root._fail("Demasiados intentos · espera")
            } else if (result === PamResult.Error) {
                root._fail("Error de autenticación")
            } else {
                root._fail("Contraseña incorrecta")
            }
        }

        onError: function(error) {
            if (root.stage !== "checking")
                return
            if (error === PamError.StartFailed) {
                root.stage = "error"
                root.message = "PAM no disponible"
                root.errorPulse += 1
                root.playSound("error")
                fallbackTimer.restart()
            } else {
                root._fail("Error de autenticación")
            }
        }
    }

    // ============================================================
    // FALLBACK A HYPRLOCK
    // ============================================================
    property Process hyprlockProcess: Process {
        command: ["sh", "-c",
            "if command -v hyprlock >/dev/null 2>&1 && ! pidof hyprlock >/dev/null 2>&1; then exec hyprlock; fi"]
        running: false

        onExited: function(code) {
            if (!root._fallingBack)
                return
            root._fallingBack = false
            if (code === 0) {
                // hyprlock tomó el relevo (y ya se desbloqueó) o ya estaba
                // corriendo: la sesión deja de estar bloqueada por nosotros.
                root.finishUnlock()
            } else if (root.locked) {
                // El compositor rechazó hyprlock porque nuestra superficie
                // sigue ocupando la sesión. No se reintenta el watchdog (sería
                // un bucle de procesos): PAM sigue disponible aquí.
                root.message = "hyprlock no disponible · usa tu contraseña"
            } else {
                // Nuestro lock no llegó a mostrarse y hyprlock tampoco: se
                // vuelve a bloquear para no dejar la sesión al descubierto.
                root.locked = true
                root.message = "Recuperando bloqueo…"
                secureTimer.restart()
            }
        }
    }

    // ============================================================
    // FONDO DESENFOCADO (lock-background.sh, cacheado)
    // ============================================================
    property var _pendingBg: null
    property string _bgOut: ""

    function refreshBackground(width, height, force) {
        if (!width || width <= 0 || !height || height <= 0) {
            const screen = Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
            width = screen ? screen.width : 1920
            height = screen ? screen.height : 1080
        }
        if (width <= 0 || height <= 0)
            return

        if (bgProcess.running) {
            root._pendingBg = { w: width, h: height, force: force === true }
            return
        }

        const args = ["bash", root.backgroundScript,
                      "--width", String(Math.round(width)),
                      "--height", String(Math.round(height)),
                      "--blur", String(SettingsService.lockBlur),
                      "--dim", String(SettingsService.lockDim)]
        if (force === true)
            args.push("--force")

        root._bgOut = ""
        bgProcess.command = args
        bgProcess.running = true
    }

    property Process bgProcess: Process {
        stdout: StdioCollector {
            id: bgCollector
            onStreamFinished: root._bgOut = bgCollector.text
        }
        onExited: function(code) {
            if (code === 0) {
                const lines = root._bgOut.trim().split("\n")
                const path = lines.length > 0 ? lines[lines.length - 1].trim() : ""
                if (path !== "")
                    root.backgroundPath = path
            }
            if (root._pendingBg) {
                const pending = root._pendingBg
                root._pendingBg = null
                root.refreshBackground(pending.w, pending.h, pending.force)
            }
        }
    }

    // ============================================================
    // PRE-CALENTADO
    // El fondo desenfocado se genera fuera del bloqueo: al arrancar el shell,
    // al desbloquear y (con debounce) al cambiar desenfoque/oscurecido. Así
    // al bloquear se usa un JPEG ya cacheado y no hay tirón de ImageMagick ni
    // de decodificación.
    // ============================================================
    Timer {
        id: warmTimer
        interval: 3000
        repeat: false
        running: !root.locked
        onTriggered: root.refreshBackground(0, 0, false)
    }

    Timer {
        id: bgDebounce
        interval: 1600
        repeat: false
        onTriggered: {
            if (!root.locked)
                root.refreshBackground(0, 0, false)
        }
    }

    Connections {
        target: SettingsService
        function onLockBlurChanged() { bgDebounce.restart() }
        function onLockDimChanged() { bgDebounce.restart() }
    }
}
