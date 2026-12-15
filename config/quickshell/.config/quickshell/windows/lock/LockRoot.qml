// windows/lock/LockRoot.qml
// Raíz permanente del bloqueo. Vive SIEMPRE montada en shell.qml: WlSessionLock
// no puede estar dentro de un Loader que se destruya mientras la sesión está
// bloqueada (el compositor mostraría un lock roto).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import qs.services
import qs.widgets.lock

Scope {
    id: root

    WlSessionLock {
        id: sessionLock
        locked: LockService.locked

        WlSessionLockSurface {
            color: "#000000"

            LockScreen {
                anchors.fill: parent
                interactive: true
            }
        }

        onSecureChanged: LockService.setSecure(sessionLock.secure)
    }

    LockSounds {
        id: sounds
    }

    // Pre-calentado del QML del lock: instancia una copia invisible al arrancar
    // para que la compilación de LockScreen/Canvas y la decodificación del fondo
    // ya estén hechas la primera vez que se bloquea (medido: el primer frame
    // pasa de ~140 ms a ~20-30 ms).
    Loader {
        id: lockWarmup
        active: true
        visible: false
        width: 1
        height: 1

        sourceComponent: Component {
            LockScreen {
                interactive: false
                preview: true
            }
        }
    }

    Connections {
        target: LockService
        function onPlaySound(name) { sounds.play(name) }
    }

    // Solo se puede BLOQUEAR por IPC. Desbloquear es competencia exclusiva de
    // PAM: no existe un método unlock que evite la contraseña.
    IpcHandler {
        target: "lock"

        function lock(): void { LockService.lock() }
        function isLocked(): bool { return LockService.locked }
        function isSecure(): bool { return LockService.secure }
    }
}
