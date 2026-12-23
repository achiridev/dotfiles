// services/BrightnessService.qml
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

import qs.globals
import qs.services

// Brillo de pantalla (brightnessctl / sysfs) y teclado Acer RGB
// (facer_rgb.py del módulo acer-predator-turbo-and-rgb-keyboard-linux-module).
//
// Escalable:
//   - Pantalla: lectura reactiva por poll de sysfs + escritura con brightnessctl.
//   - Teclado: control vía facer_rgb.py (brillo 0-100, modos, RGB, velocidad, zonas).
//   - Retroiluminaciones extra (clase 'backlight', ej. teclado) se auto-detectan
//     en `extraDevices` y aparecen en el popup sin tocar el widget.
Singleton {
    id: root

    // ============================== PANTALLA ==============================
    readonly property real screenStep: 0.01 // 1% por notch de rueda
    readonly property string screenDevice: AppState.brightnessDevice

    readonly property real screenBrightness: root.screenMax > 0 ? root.screenCurrent / root.screenMax : 0
    readonly property int screenPercent: Math.round(root.screenBrightness * 100)
    readonly property bool screenReady: root.screenMax > 0

    // sysfs no emite eventos inotify (FileView.fileChanged usa QFileSystemWatcher),
    // así que la lectura se enlaza a text() —que sí emite textChanged tras cada
    // re-lectura— y un Timer fuerza reload() periódico. Mismo patrón que AppTheme.
    property FileView maxFile: FileView {
        id: maxFile
        path: Qt.resolvedUrl("file:///sys/class/backlight/" + AppState.brightnessDevice + "/max_brightness")
        blockLoading: false
        watchChanges: true
    }

    property FileView actualFile: FileView {
        id: actualFile
        path: Qt.resolvedUrl("file:///sys/class/backlight/" + AppState.brightnessDevice + "/actual_brightness")
        blockLoading: false
        watchChanges: true
    }

    property int screenMax: parseInt(maxFile.text()) || 0
    property int screenCurrent: parseInt(actualFile.text()) || 0

    // Trigger instantáneo: los binds de hyprland tocan este archivo tras cada
    // brightnessctl (sysfs no emite inotify, así que es el puente para que la
    // barra se entere al momento de Fn+→ / Fn+←). En /tmp inotify sí funciona.
    property FileView triggerFile: FileView {
        path: Qt.resolvedUrl("file:///tmp/qs-brightness-changed")
        blockLoading: true
        watchChanges: true
        // El archivo solo existe tras el primer Fn+brillo; su ausencia no es
        // un error (el watch sigue activo para detectar su creación).
        printErrors: false
        onFileChanged: {
            root.maxFile.reload()
            root.actualFile.reload()
        }
    }

    // Poll como red de seguridad para cambios hechos fuera de los binds
    // (ej. slider del popup lo hace por onExited; otras apps caen aquí).
    // La vía rápida es el triggerFile (inotify en /tmp), así que el poll solo
    // necesita correr mientras el popup está abierto (detailMode): 5s en vez
    // de 1s y solo bajo demanda evita re-lecturas sysfs 24/7.
    property bool detailMode: false

    Timer {
        interval: 5000
        repeat: true
        running: root.detailMode
        onTriggered: {
            root.maxFile.reload()
            root.actualFile.reload()
        }
    }

    // Re-lectura inmediata al terminar la escritura (onExited), además del poll.
    property Process setProcess: Process {
        running: false
        onExited: (code, status) => {
            root.actualFile.reload()
        }
    }

    function setScreen(realValue) {
        if (!root.screenReady) return
        const pct = Math.max(1, Math.min(100, Math.round(realValue * 100)))
        root.setProcess.running = false
        root.setProcess.command = ["brightnessctl", "-d", root.screenDevice, "set", pct + "%"]
        root.setProcess.running = true
    }

    function increaseScreen(step) {
        root.setScreen(root.screenBrightness + (step !== undefined ? step : root.screenStep))
    }

    function decreaseScreen(step) {
        root.setScreen(root.screenBrightness - (step !== undefined ? step : root.screenStep))
    }

    function screenGlyph() {
        if (root.screenPercent < 30) return "󰃞"
        if (root.screenPercent < 70) return "󰃟"
        return "󰃠"
    }

    // ======================= OTROS DISPOSITIVOS ============================
    // Retroiluminaciones adicionales de `brightnessctl -l` (ej. teclados con
    // clase backlight). Cada entry: { name, percent }. Se renderizan en el popup.
    property var extraDevices: []

    function __parseDevices(output) {
        const devices = []
        const re = /Device '([^']+)' of class '([^']+)':/g
        let m
        while ((m = re.exec(output)) !== null) {
            const name = m[1]
            const cls = m[2]
            if (name === root.screenDevice) continue
            if (cls === "backlight") devices.push({ name: name, percent: 0 })
            else if (cls === "leds" && /kbd|keyboard|backlight/i.test(name)) devices.push({ name: name, percent: 0 })
        }
        root.extraDevices = devices
    }

    property Process listProcess: Process {
        id: listProcess
        stdout: StdioCollector {
            id: listCollector
            onStreamFinished: root.__parseDevices(listCollector.text)
        }
    }

    function setExtraDevice(name, percent) {
        const pct = Math.max(0, Math.min(100, Math.round(percent)))
        root.extraDevices = root.extraDevices.map(d => d.name === name ? { name: name, percent: pct } : { name: d.name, percent: d.percent })
        root.setProcess.running = false
        root.setProcess.command = ["brightnessctl", "-d", name, "set", pct + "%"]
        root.setProcess.running = true
    }

    // ====================== TECLADO (Acer RGB) =============================
    readonly property string rgbScript: AppState.keyboardRgbScriptPath
    readonly property bool keyboardAvailable: root.__kbdAvailable

    property bool __kbdAvailable: false

    // Estado local: no hay read-back del módulo, así que el último valor
    // aplicado es la fuente de verdad para los controles del popup.
    property int keyboardBrightness: 100
    property int keyboardMode: 0
    property int keyboardSpeed: 4
    property int keyboardZone: 1
    property int keyboardRed: 120
    property int keyboardGreen: 150
    property int keyboardBlue: 255

    // En modo estático cada zona conserva su propio color (el módulo solo
    // escribe la zona indicada con -z). keyed por índice 0..3 = zonas 1..4.
    property var keyboardZoneColors: [
        { r: 120, g: 150, b: 255 },
        { r: 120, g: 150, b: 255 },
        { r: 120, g: 150, b: 255 },
        { r: 120, g: 150, b: 255 },
    ]

    // ---- Persistencia y sincronización con Wallust ----
    // SettingsService guarda la última configuración aplicada (el módulo no
    // tiene read-back). El archivo de Wallust se vigila para reflejar los
    // colores cuando un tema recolorea el teclado desde el pipeline externo.
    property bool __kbdStateRestored: false
    property bool __kbdWallustPrimed: false

    property FileView wallustKeyboardFile: FileView {
        path: "file://" + Quickshell.env("HOME") + "/.cache/wallust/keyboard-colors"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            // La primera carga es la foto inicial: no debe pisar el estado
            // restaurado desde SettingsService. Las siguientes sí son
            // escrituras de Wallust (aplicar tema/fondo).
            if (!root.__kbdWallustPrimed) {
                root.__kbdWallustPrimed = true
                return
            }
            root._syncKeyboardFromWallust()
        }
    }

    function __clampInt(value, min, max, fallback) {
        const n = Number(value)
        if (!Number.isFinite(n)) return fallback
        return Math.max(min, Math.min(max, Math.round(n)))
    }

    function __cloneColor(c) {
        return { r: c.r, g: c.g, b: c.b }
    }

    function _restoreKeyboardState() {
        if (root.__kbdStateRestored || !SettingsService.ready) return
        root.__kbdStateRestored = true

        root.keyboardBrightness = root.__clampInt(SettingsService.keyboardBrightness, 0, 100, 100)
        root.keyboardMode = root.__clampInt(SettingsService.keyboardMode, 0, 5, 0)
        root.keyboardSpeed = root.__clampInt(SettingsService.keyboardSpeed, 0, 255, 4)
        root.keyboardZone = root.__clampInt(SettingsService.keyboardZone, 1, 4, 1)
        root.keyboardRed = root.__clampInt(SettingsService.keyboardRed, 0, 255, 120)
        root.keyboardGreen = root.__clampInt(SettingsService.keyboardGreen, 0, 255, 150)
        root.keyboardBlue = root.__clampInt(SettingsService.keyboardBlue, 0, 255, 255)

        const stored = SettingsService.keyboardZoneColors
        const defaults = [
            { r: 120, g: 150, b: 255 },
            { r: 120, g: 150, b: 255 },
            { r: 120, g: 150, b: 255 },
            { r: 120, g: 150, b: 255 },
        ]
        const colors = []
        for (let i = 0; i < 4; ++i) {
            const c = stored && stored[i] ? stored[i] : defaults[i]
            colors.push({
                r: root.__clampInt(c.r, 0, 255, defaults[i].r),
                g: root.__clampInt(c.g, 0, 255, defaults[i].g),
                b: root.__clampInt(c.b, 0, 255, defaults[i].b),
            })
        }
        root.keyboardZoneColors = colors
    }

    function _persistKeyboard() {
        if (!SettingsService.ready) return
        SettingsService.keyboardBrightness = root.keyboardBrightness
        SettingsService.keyboardMode = root.keyboardMode
        SettingsService.keyboardSpeed = root.keyboardSpeed
        SettingsService.keyboardZone = root.keyboardZone
        SettingsService.keyboardRed = root.keyboardRed
        SettingsService.keyboardGreen = root.keyboardGreen
        SettingsService.keyboardBlue = root.keyboardBlue
        SettingsService.keyboardZoneColors = root.keyboardZoneColors.map(c => ({
            r: c.r, g: c.g, b: c.b
        }))
        SettingsService.scheduleSave()
    }

    function _syncKeyboardFromWallust() {
        const text = root.wallustKeyboardFile.text()
        const matches = text.match(/#[0-9a-fA-F]{6}/g) || []
        if (matches.length < 4) return

        const colors = matches.slice(0, 4).map(hex => ({
            r: parseInt(hex.slice(1, 3), 16),
            g: parseInt(hex.slice(3, 5), 16),
            b: parseInt(hex.slice(5, 7), 16),
        }))
        // wallust-keyboard.sh aplica siempre modo estático (-m 0).
        root.keyboardMode = 0
        root.keyboardZoneColors = colors
        const idx = Math.max(0, Math.min(3, root.keyboardZone - 1))
        const c = colors[idx]
        root.keyboardRed = c.r
        root.keyboardGreen = c.g
        root.keyboardBlue = c.b
        root._persistKeyboard()
    }

    readonly property var keyboardModeNames: [
        "Estático", "Respiración", "Neón", "Ola", "Shifting", "Zoom"
    ]
    readonly property string keyboardModeName: root.keyboardModeNames[Math.min(root.keyboardMode, root.keyboardModeNames.length - 1)]

    property Process probeProcess: Process {
        id: probeProcess
        onExited: (code, status) => {
            root.__kbdAvailable = code === 0
        }
    }

    property Process keyboardProcess: Process {
        running: false
        onExited: (code, status) => {
            // Solo descarta la entrada que realmente terminó (por si se canceló
            // en marcha y la cola ya fue sustituida por un apply más reciente).
            if (root.__kbdQueue.length > 0 && root.__kbdQueue[0] === root.__lastKbdCommand) {
                root.__kbdQueue.shift()
            }
            if (root.__kbdQueue.length > 0) root.__runKbdCommand()
        }
    }

    property var __kbdQueue: []
    property var __lastKbdCommand: null

    // Debounce: durante un drag continuo del slider se cancela el spawn previo
    // y solo se aplica el último valor.
    Timer {
        id: kbdApplyTimer
        interval: 40
        repeat: false
        onTriggered: {
            root.__kbdQueue = [root.__kbdCommandArgs()]
            root.__runKbdCommand()
        }
    }

    function __kbdCommandArgs(zone, r, g, b) {
        const cr = r !== undefined ? r : root.keyboardRed
        const cg = g !== undefined ? g : root.keyboardGreen
        const cb = b !== undefined ? b : root.keyboardBlue
        return [
            "python3",
            root.__expand(root.rgbScript),
            "-m", String(root.keyboardMode),
            "-s", String(root.keyboardSpeed),
            "-b", String(root.keyboardBrightness),
            "-z", String(zone !== undefined ? zone : root.keyboardZone),
            "-cR", String(cr),
            "-cG", String(cg),
            "-cB", String(cb),
        ]
    }

    function __runKbdCommand() {
        if (!root.keyboardAvailable || root.__kbdQueue.length === 0) return
        root.keyboardProcess.running = false
        root.__lastKbdCommand = root.__kbdQueue[0]
        root.keyboardProcess.command = root.__kbdQueue[0]
        root.keyboardProcess.running = true
    }

    Component.onCompleted: {
        // Detección del device del módulo Acer
        probeProcess.running = false
        probeProcess.command = ["test", "-e", "/dev/acer-gkbbl-0"]
        probeProcess.running = true

        // Auto-detección de retroiluminaciones extra
        listProcess.running = false
        listProcess.command = ["brightnessctl", "-l"]
        listProcess.running = true

        // SettingsService carga de forma asíncrona; si ya está listo, restaura.
        root._restoreKeyboardState()
    }

    // La carga de settings.json puede terminar después de Component.onCompleted.
    Connections {
        target: SettingsService
        function onReadyChanged() {
            if (SettingsService.ready) root._restoreKeyboardState()
        }
    }

    function __expand(str) {
        const home = Quickshell.env("HOME") ?? ""
        return str.replace(/\$HOME/g, home).replace(/^~(?=\/)/, home)
    }

    function applyKeyboard() {
        if (!root.keyboardAvailable) return
        kbdApplyTimer.restart()
    }

    function applyKeyboardAllZones() {
        if (!root.keyboardAvailable) return
        // Aplica el color actual a las 4 zonas y deja el estado local coherente.
        root.keyboardMode = 0
        const c = { r: root.keyboardRed, g: root.keyboardGreen, b: root.keyboardBlue }
        root.keyboardZoneColors = [c, root.__cloneColor(c), root.__cloneColor(c), root.__cloneColor(c)]
        const zones = [1, 2, 3, 4].map(z => root.__kbdCommandArgs(z))
        root.__kbdQueue = zones
        root.__runKbdCommand()
        root._persistKeyboard()
    }

    // Aplica a cada zona su color guardado (modo estático).
    function applyZoneColors() {
        if (!root.keyboardAvailable) return
        root.keyboardMode = 0
        const zones = [1, 2, 3, 4].map(z => {
            const c = root.keyboardZoneColors[z - 1]
            return root.__kbdCommandArgs(z, c.r, c.g, c.b)
        })
        root.__kbdQueue = zones
        root.__runKbdCommand()
        root._persistKeyboard()
    }

    // Toma color9..color12 de la paleta activa y los reparte por las 4 zonas.
    function applySystemPaletteToZones() {
        if (!root.keyboardAvailable) return
        const palette = [AppTheme.color9, AppTheme.color10, AppTheme.color11, AppTheme.color12]
        const colors = palette.map(c => ({
            r: Math.round(c.r * 255),
            g: Math.round(c.g * 255),
            b: Math.round(c.b * 255),
        }))
        root.keyboardMode = 0
        root.keyboardZoneColors = colors
        const idx = Math.max(0, Math.min(3, root.keyboardZone - 1))
        const c = colors[idx]
        root.keyboardRed = c.r
        root.keyboardGreen = c.g
        root.keyboardBlue = c.b
        root.applyZoneColors()
    }

    function resetKeyboard() {
        root.keyboardBrightness = 100
        root.keyboardMode = 0
        root.keyboardSpeed = 4
        root.keyboardZone = 1
        root.keyboardRed = 120
        root.keyboardGreen = 150
        root.keyboardBlue = 255
        const c = { r: 120, g: 150, b: 255 }
        root.keyboardZoneColors = [c, root.__cloneColor(c), root.__cloneColor(c), root.__cloneColor(c)]
        root.applyZoneColors()
    }

    function setKeyboardBrightness(v) {
        root.keyboardBrightness = Math.max(0, Math.min(100, Math.round(v)))
        root.applyKeyboard()
        root._persistKeyboard()
    }

    function increaseKeyboardBrightness(step) {
        root.setKeyboardBrightness(root.keyboardBrightness + (step !== undefined ? step : 1))
    }

    function decreaseKeyboardBrightness(step) {
        root.setKeyboardBrightness(root.keyboardBrightness - (step !== undefined ? step : 1))
    }

    function setKeyboardColor(r, g, b) {
        root.keyboardRed = Math.max(0, Math.min(255, Math.round(r)))
        root.keyboardGreen = Math.max(0, Math.min(255, Math.round(g)))
        root.keyboardBlue = Math.max(0, Math.min(255, Math.round(b)))
        if (root.keyboardMode === 0) {
            // Estático: el color editado pertenece a la zona activa.
            root.__storeActiveZoneColor()
        }
        root.applyKeyboard()
        root._persistKeyboard()
    }

    function __storeActiveZoneColor() {
        const idx = Math.max(0, Math.min(3, root.keyboardZone - 1))
        const colors = root.keyboardZoneColors.map((c, i) =>
            i === idx ? { r: root.keyboardRed, g: root.keyboardGreen, b: root.keyboardBlue } : c)
        root.keyboardZoneColors = colors
    }

    function setKeyboardMode(m) {
        root.keyboardMode = m
        if (m === 0) {
            // Al entrar en estático, el color editado pasa a ser el de la zona activa.
            root.__storeActiveZoneColor()
        }
        root.applyKeyboard()
        root._persistKeyboard()
    }

    function setKeyboardSpeed(s) {
        root.keyboardSpeed = Math.max(0, Math.min(255, Math.round(s)))
        root.applyKeyboard()
        root._persistKeyboard()
    }

    function setKeyboardZone(z) {
        z = Math.max(1, Math.min(4, Math.round(z)))
        if (root.keyboardMode === 0) {
            // Guarda el color editado en la zona que se abandona...
            root.__storeActiveZoneColor()
            // ...y carga el color de la zona seleccionada.
            const c = root.keyboardZoneColors[z - 1]
            root.keyboardRed = c.r
            root.keyboardGreen = c.g
            root.keyboardBlue = c.b
        }
        root.keyboardZone = z
        root._persistKeyboard()
    }

    function keyboardZoneColor(z) {
        const idx = Math.max(0, Math.min(3, z - 1))
        const c = root.keyboardZoneColors[idx]
        return Qt.rgba(c.r / 255, c.g / 255, c.b / 255, 1)
    }
}
