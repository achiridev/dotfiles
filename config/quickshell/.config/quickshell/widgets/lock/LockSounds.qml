// widgets/lock/LockSounds.qml
// Sonidos mecánicos del lock. QtMultimedia se carga en un componente aparte
// para que un fallo del backend de audio no tumbe el resto del bloqueo.
import QtQuick
import QtMultimedia
import qs.services

Item {
    id: root

    readonly property bool soundEnabled: SettingsService.lockSoundEnabled
    readonly property real volume: Math.max(0, Math.min(1, SettingsService.lockSoundVolume))

    function play(name) {
        if (!root.soundEnabled)
            return
        let effect = null
        switch (name) {
        case "arm": effect = sArm; break
        case "key": effect = sKey; break
        case "error": effect = sError; break
        case "open": effect = sOpen; break
        }
        if (!effect)
            return
        effect.stop()
        effect.play()
    }

    SoundEffect {
        id: sArm
        source: Qt.resolvedUrl("../../assets/sounds/arm.wav")
        volume: root.volume
    }
    SoundEffect {
        id: sKey
        source: Qt.resolvedUrl("../../assets/sounds/key.wav")
        volume: root.volume
    }
    SoundEffect {
        id: sError
        source: Qt.resolvedUrl("../../assets/sounds/error.wav")
        volume: root.volume
    }
    SoundEffect {
        id: sOpen
        source: Qt.resolvedUrl("../../assets/sounds/open.wav")
        volume: root.volume
    }
}
