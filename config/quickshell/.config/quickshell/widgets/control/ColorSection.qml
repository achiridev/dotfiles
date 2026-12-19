// widgets/control/ColorSection.qml
// Sección "Colores" del Panel de Control.
// - Editor de la paleta activa (acento y 18 colores base) con preview en vivo.
// - Mis paletas: guardar/cargar/eliminar paletas propias con nombre.
// - Temas sugeridos de Wallust al final, como catálogo rápido.
// - Aplica los cambios con el mismo pipeline de Wallust y hooks del escritorio.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.globals

Item {
    id: root

    // Altura natural de la sección (para que el panel se ajuste).
    readonly property int sectionHeight: 950

    readonly property string wallustDir: Quickshell.env("HOME") + "/dotfiles/config/wallust/.config/wallust"
    readonly property string schemeDir: root.wallustDir + "/colorschemes"
    readonly property string schemeFile: root.schemeDir + "/custom.json"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/quickshell"
    readonly property string palettesManifestPath: root.stateDir + "/palettes.json"
    readonly property string logFile: Quickshell.env("HOME") + "/.cache/wallust-apply.log"

    // Temas sugeridos de Wallust (se muestran abajo del editor).
    readonly property var themes: [
        "Catppuccin-Mocha",
        "Catppuccin-Macchiato",
        "Nord",
        "Gruvbox-Dark",
        "Rosé-Pine",
        "Tokyo-Night",
        "Dracula",
        "One-Dark"
    ]

    // Paleta actual (reactiva desde AppTheme).
    readonly property var pal: AppTheme.colors

    function palValue(section, key, fallback) {
        if (!root.pal || !root.pal[section]) return fallback
        var v = root.pal[section][key]
        return v ? v : fallback
    }

    // =====================================================================
    // Editor de colores activos
    // =====================================================================

    // Entradas editables: [etiqueta, sección, clave].
    readonly property var editableSpec: [
        ["bg",  "special", "background"],
        ["fg",  "special", "foreground"],
        ["cursor", "special", "cursor"],
        ["c0",  "colors", "color0"],  ["c1",  "colors", "color1"],
        ["c2",  "colors", "color2"],  ["c3",  "colors", "color3"],
        ["c4",  "colors", "color4"],  ["c5",  "colors", "color5"],
        ["c6",  "colors", "color6"],  ["c7",  "colors", "color7"],
        ["c8",  "colors", "color8"],  ["c9",  "colors", "color9"],
        ["c10", "colors", "color10"], ["c11", "colors", "color11"],
        ["c12", "colors", "color12"], ["c13", "colors", "color13"],
        ["c14", "colors", "color14"], ["c15", "colors", "color15"]
    ]

    // Hex actual por índice (inicializado desde la paleta activa).
    property var customHex: (function () {
        var out = []
        for (var i = 0; i < root.editableSpec.length; i++) {
            var spec = root.editableSpec[i]
            var v = root.palValue(spec[1], spec[2], i < 3 ? (i === 0 ? "#111111" : "#eeeeee") : "#555555")
            out.push(root.colorToHex(v))
        }
        return out
    })()

    // Cuando cambia la paleta externamente (tema/aplicado), resincronizar entradas.
    signal paletteSynced()
    onPaletteSynced: {
        // El preview en vivo ya no aplica: colors.json refleja el estado.
        AppTheme.clearPalettePreview()
        root.selectedColorIndex = -1
        root.editSequenceActive = false
        root.customDirty = false
        var resynced = root.customHex.slice()
        for (var i = 0; i < root.editableSpec.length; i++) {
            var spec = root.editableSpec[i]
            var v = root.palValue(spec[1], spec[2], "")
            if (v) resynced[i] = root.colorToHex(v)
        }
        // Reasignar el array entero para que los bindings se reevalúen.
        // NO se borra undoStack aquí: Deshacer debe seguir funcionando tras aplicar.
        root.customHex = resynced
        root.syncAccentSl()
    }

    function colorToHex(c) {
        if (!c) return "#555555"
        var s = c.toString()
        if (s.length >= 7) return s.slice(0, 7)
        return "#555555"
    }

    function hexValid(hex) {
        return /^#[0-9a-fA-F]{6}$/.test(hex)
    }

    function hexColor(hex) {
        return root.hexValid(hex) ? hex : "#555555"
    }

    readonly property bool allValid: (function () {
        for (var i = 0; i < root.customHex.length; i++) {
            if (!root.hexValid(root.customHex[i])) return false
        }
        return true
    })()

    property bool customDirty: false

    // Selección del color de paleta editado por la barra (-1 = modo acento).
    property int selectedColorIndex: -1
    property real selectSat: 0.85
    property real selectLight: 0.66

    // Historial de "Deshacer": snapshots de customHex previos a cada edición.
    property var undoStack: []
    property bool editSequenceActive: false
    readonly property bool canUndo: root.undoStack.length > 0

    // Estado de operaciones.
    property bool applying: false
    property bool applyingCustom: false
    property bool savingPalette: false
    property bool deletingPalette: false
    readonly property bool busy: root.applying || root.applyingCustom || root.savingPalette || root.deletingPalette
    property string applyStatus: ""
    property string applyTarget: ""
    property string paletteError: ""

    // Estado persistido de la paleta activa y de las paletas guardadas.
    property string lastTheme: ""
    property string activeKind: "current" // current | theme | custom | saved
    property string activeTheme: ""
    property string activeSavedName: ""
    property var savedPalettes: []
    property var activeSnapshot: null
    property string paletteName: ""

    // Internos de persistencia/espera de actualización de colors.json.
    property var _storedActive: null
    property var _storedSnapshot: null
    property bool _storeLoaded: false
    property bool _restoredFromStore: false
    property bool _awaitingColors: false
    property int _awaitAttempts: 0
    property var _preApplySnapshot: null
    property var _pendingSnapshot: null
    property string _pendingKind: ""
    property string _pendingName: ""
    property var _pendingCustomScheme: null
    property var _pendingSaved: null
    property var _pendingDelete: null

    readonly property string activeLabel: root.activeKind === "theme" ? root.activeTheme
        : root.activeKind === "saved" ? root.activeSavedName
        : root.activeKind === "custom" ? "Paleta personalizada"
        : "Paleta actual"
    readonly property string activeSubtitle: root.busy ? "Aplicando cambios…"
        : root.customDirty ? "Cambios sin aplicar · pulsa «Aplicar cambios»"
        : root.activeKind === "theme" ? "Tema de Wallust"
        : root.activeKind === "saved" ? "Paleta guardada en Mis paletas"
        : root.activeKind === "custom" ? "Ajustes personalizados activos"
        : "Origen: wallpaper o sesión actual"

    // =====================================================================
    // Utilidades de paletas / snapshots
    // =====================================================================
    function schemeFromHex(arr) {
        var special = {
            "background": arr[0],
            "foreground": arr[1],
            "cursor": arr[2]
        }
        var colors = {}
        for (var i = 3; i < root.editableSpec.length; i++) {
            colors["color" + (i - 3)] = arr[i]
        }
        return { "special": special, "colors": colors }
    }

    function buildSchemeJson() {
        return JSON.stringify(root.schemeFromHex(root.customHex))
    }

    function snapshotOfColors(colors) {
        if (!colors || !colors.special || !colors.colors) return null
        return root.schemeFromHex((function () {
            var arr = []
            arr.push(root.colorToHex(colors.special.background))
            arr.push(root.colorToHex(colors.special.foreground))
            arr.push(root.colorToHex(colors.special.cursor))
            for (var i = 0; i < 16; i++) arr.push(root.colorToHex(colors.colors["color" + i]))
            return arr
        })())
    }

    function normalizeScheme(s) {
        if (!s || !s.special || !s.colors) return null
        var colors = {}
        for (var i = 0; i < 16; i++) {
            var k = "color" + i
            colors[k] = String(s.colors[k] || "").toLowerCase()
        }
        return {
            special: {
                background: String(s.special.background || "").toLowerCase(),
                foreground: String(s.special.foreground || "").toLowerCase(),
                cursor: String(s.special.cursor || "").toLowerCase()
            },
            colors: colors
        }
    }

    function paletteMatchesSnapshot(colors, snap) {
        var cur = root.normalizeScheme(root.snapshotOfColors(colors))
        var stored = root.normalizeScheme(snap)
        if (!cur || !stored) return false
        return JSON.stringify(cur) === JSON.stringify(stored)
    }

    function slugForName(name) {
        var s = name
        try { s = s.normalize("NFD").replace(/[\u0300-\u036f]/g, "") } catch (e) {}
        s = s.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "")
        return s ? "user-" + s : ""
    }

    function hasSavedPalette(name) {
        for (var i = 0; i < root.savedPalettes.length; i++) {
            if (root.savedPalettes[i].name === name) return true
        }
        return false
    }

    // =====================================================================
    // Persistencia del estado (paletas guardadas + activa + snapshot)
    // =====================================================================
    FileView {
        id: palettesFile
        path: ""
        preload: true
        watchChanges: false
        printErrors: false

        onLoaded: {
            root._loadStore(palettesFile.text())
            root._restoreActive()
        }
        onLoadFailed: {
            root._storeLoaded = true
            root._restoreActive()
        }
    }

    Process {
        id: initDirsProc
        command: ["mkdir", "-p", root.schemeDir, root.stateDir]
        running: false
        onExited: {
            if (palettesFile.path === "")
                palettesFile.path = "file://" + root.palettesManifestPath
        }
    }

    Timer {
        id: initFallbackTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (palettesFile.path === "")
                palettesFile.path = "file://" + root.palettesManifestPath
        }
    }

    Component.onCompleted: {
        initDirsProc.running = true
        initFallbackTimer.start()
        root.syncAccentSl()
    }

    function _loadStore(raw) {
        var data = null
        try { data = JSON.parse(raw) } catch (e) {}
        if (data && typeof data === "object") {
            root.savedPalettes = Array.isArray(data.palettes) ? data.palettes : []
            root._storedActive = data.active || null
            root._storedSnapshot = data.snapshot || null
            root.lastTheme = typeof data.lastTheme === "string" ? data.lastTheme : ""
        }
        root._storeLoaded = true
    }

    function _restoreActive() {
        if (!root._storeLoaded || root._restoredFromStore) return
        if (!AppTheme.colors) return
        root._restoredFromStore = true
        if (!root._storedActive) {
            root.activeKind = "current"
            return
        }
        if (root.paletteMatchesSnapshot(AppTheme.colors, root._storedSnapshot)) {
            var kind = root._storedActive.kind || "current"
            if (kind === "saved" && !root.hasSavedPalette(root._storedActive.saved || ""))
                kind = "current"
            root.activeKind = kind
            root.activeTheme = root._storedActive.theme || ""
            root.activeSavedName = root._storedActive.saved || ""
            root.activeSnapshot = root._storedSnapshot
        } else {
            root.activeKind = "current"
            root.activeTheme = ""
            root.activeSavedName = ""
            root.activeSnapshot = root.snapshotOfColors(AppTheme.colors)
        }
        root.syncAccentSl()
    }

    function _setActive(kind, name) {
        root.activeKind = kind
        root.activeTheme = kind === "theme" ? (name || "") : ""
        root.activeSavedName = kind === "saved" ? (name || "") : ""
    }

    function _writeStore() {
        if (!root._storeLoaded || palettesFile.path === "") return
        var data = {
            palettes: root.savedPalettes,
            active: {
                kind: root.activeKind,
                theme: root.activeTheme,
                saved: root.activeSavedName
            },
            snapshot: root.activeSnapshot,
            lastTheme: root.lastTheme
        }
        palettesFile.setText(JSON.stringify(data, null, 2) + "\n")
    }

    Connections {
        target: AppTheme
        function onColorsChanged() {
            root._onColorsChanged()
        }
    }

    function _onColorsChanged() {
        if (!root._restoredFromStore) {
            root._restoreActive()
            root.syncAccentSl()
            return
        }
        if (root.busy || root._awaitingColors) return
        root._validateActiveSnapshot()
        if (root.selectedColorIndex < 0) root.syncAccentSl()
    }

    function _validateActiveSnapshot() {
        if (root.activeKind === "current") return
        if (!root.activeSnapshot) return
        if (!root.paletteMatchesSnapshot(AppTheme.colors, root.activeSnapshot)) {
            root._setActive("current", "")
            root.activeSnapshot = root.snapshotOfColors(AppTheme.colors)
            root._writeStore()
        }
    }

    // =====================================================================
    // Aplicación de temas / paletas
    // =====================================================================
    function _runSchemeApply(kind, displayName, arg, mode) {
        root._pendingKind = kind
        root._pendingName = displayName
        root.applying = true
        root.applyTarget = displayName
        root.applyStatus = ""
        root.selectedColorIndex = -1
        root.undoStack = []
        root.editSequenceActive = false
        root.resetAccent()
        root._preApplySnapshot = root.snapshotOfColors(AppTheme.colors)
        applySchemeProcess.environment = ({
            WALLUST_DIR: root.wallustDir,
            APPLY_MODE: mode,
            APPLY_ARG: arg,
            LOG_FILE: root.logFile
        })
        applySchemeProcess.command = [
            "sh", "-c",
            "CS_OK=0; " +
            "if [ \"$APPLY_MODE\" = \"theme\" ]; then " +
            "  wallust --config-dir \"$WALLUST_DIR\" --skip-sequences theme \"$APPLY_ARG\" >>\"$LOG_FILE\" 2>&1 || CS_OK=1; " +
            "else " +
            "  wallust --config-dir \"$WALLUST_DIR\" --skip-sequences cs \"$APPLY_ARG\" >/dev/null 2>>\"$LOG_FILE\" || CS_OK=1; " +
            "fi; " +
            "\"$HOME/dotfiles/bin/.local/bin/wallust-obsidian.sh\" >>\"$LOG_FILE\" 2>&1 || true; " +
            "\"$HOME/dotfiles/bin/.local/bin/wallust-keyboard.sh\" >/dev/null 2>&1; " +
            "kitty @ set-colors -a ~/.config/kitty/colors.conf 2>/dev/null || true; " +
            "hyprctl reload 2>/dev/null || true; " +
            "pkill rofi 2>/dev/null || true; " +
            "exit $CS_OK"
        ]
        applySchemeProcess.running = true
    }

    function applyTheme(name) {
        if (root.busy) return
        root._runSchemeApply("theme", name, name, "theme")
    }

    function applySaved(palette) {
        if (root.busy || !palette || !palette.slug) return
        root._runSchemeApply("saved", palette.name, palette.slug, "cs")
    }

    Process {
        id: applySchemeProcess
        onExited: (exitCode) => {
            root.applying = false
            root.applyTarget = ""
            if (exitCode === 0) {
                root.applyStatus = "OK"
                var kind = root._pendingKind
                var name = root._pendingName
                root._setActive(kind, name)
                if (kind === "theme") root.lastTheme = name
                root._pendingKind = ""
                root._pendingName = ""
                root._beginWaitForColors(null)
                root.paletteSynced()
            } else {
                root.applyStatus = "ERROR"
                root._pendingKind = ""
                root._pendingName = ""
                AppTheme.clearPalettePreview()
                root.syncAccentSl()
            }
        }
    }

    // Escribe colorschemes/custom.json y re-renderiza con `wallust cs custom`.
    // `fromUndo`: el aplicar lo dispara Deshacer (no empuja otro snapshot).
    function applyCustom(fromUndo) {
        if (root.busy) return
        if (!root.allValid) return
        if (!fromUndo) {
            var top = root.undoStack[root.undoStack.length - 1]
            if (top && top.type === "accent") {
                root.undoStack = root.undoStack.slice(0, root.undoStack.length - 1)
                    .concat([{ type: "palette", hex: root.customHex.slice() }])
                root.editSequenceActive = true
            } else if (!top) {
                root.undoStack = [{ type: "palette", hex: root.customHex.slice() }]
                root.editSequenceActive = true
            }
        }
        root.applyingCustom = true
        root.applyStatus = ""
        // Persistir el acento en color5 (índice 3+5): las apps lo adoptan.
        if (AppTheme.accentOverride.a > 0) {
            var accHex = root.colorToHex(AppTheme.accentOverride)
            if (root.hexValid(accHex) && root.customHex[pIdx(5)] !== accHex) {
                root.setHex(pIdx(5), accHex)
                root.syncSelectHsl()
                root.syncPreviews()
            }
        }
        var schemeObj = root.schemeFromHex(root.customHex)
        root._pendingCustomScheme = schemeObj
        root._preApplySnapshot = root.snapshotOfColors(AppTheme.colors)
        customApplyProcess.environment = ({
            WALLUST_JSON: JSON.stringify(schemeObj),
            WALLUST_DIR: root.wallustDir,
            CUSTOM_FILE: root.schemeFile,
            LOG_FILE: root.logFile
        })
        customApplyProcess.command = [
            "sh", "-c",
            "CS_OK=0; " +
            "if ! mkdir -p \"$(dirname \"$CUSTOM_FILE\")\" || ! printf '%s' \"$WALLUST_JSON\" > \"$CUSTOM_FILE\"; then " +
            "echo 'apply-custom: no se pudo escribir' \"$CUSTOM_FILE\" >>\"$LOG_FILE\"; exit 1; fi; " +
            "wallust --config-dir \"$WALLUST_DIR\" --skip-sequences cs custom >/dev/null 2>>\"$LOG_FILE\" || CS_OK=1; " +
            "\"$HOME/dotfiles/bin/.local/bin/wallust-obsidian.sh\" >>\"$LOG_FILE\" 2>&1 || true; " +
            "\"$HOME/dotfiles/bin/.local/bin/wallust-keyboard.sh\" >/dev/null 2>&1; " +
            "kitty @ set-colors -a ~/.config/kitty/colors.conf 2>/dev/null || true; " +
            "hyprctl reload 2>/dev/null || true; " +
            "pkill rofi 2>/dev/null || true; " +
            "exit $CS_OK"
        ]
        customApplyProcess.running = true
    }

    Process {
        id: customApplyProcess
        onExited: (exitCode) => {
            root.applyingCustom = false
            if (exitCode === 0) {
                root.applyStatus = "OK"
                root._setActive("custom", "")
                root.activeSnapshot = root._pendingCustomScheme
                root.customDirty = false
                root.resetAccent()
                root._beginWaitForColors(root._pendingCustomScheme)
            } else {
                root.applyStatus = "ERROR"
            }
            root._pendingCustomScheme = null
        }
    }

    // Borra el esquema custom y vuelve al último tema de Wallust aplicado.
    function resetCustom() {
        if (root.busy) return
        root.applyingCustom = true
        root.applyStatus = ""
        root._preApplySnapshot = root.snapshotOfColors(AppTheme.colors)
        resetProcess.environment = ({
            WALLUST_DIR: root.wallustDir,
            CUSTOM_FILE: root.schemeFile,
            THEME_NAME: root.lastTheme,
            LOG_FILE: root.logFile
        })
        resetProcess.command = [
            "sh", "-c",
            "CS_OK=0; rm -f \"$CUSTOM_FILE\"; " +
            "if [ -n \"$THEME_NAME\" ]; then " +
            "  wallust --config-dir \"$WALLUST_DIR\" --skip-sequences theme \"$THEME_NAME\" >>\"$LOG_FILE\" 2>&1 || CS_OK=1; " +
            "  \"$HOME/dotfiles/bin/.local/bin/wallust-obsidian.sh\" >>\"$LOG_FILE\" 2>&1 || true; " +
            "fi; " +
            "\"$HOME/dotfiles/bin/.local/bin/wallust-keyboard.sh\" >/dev/null 2>&1; " +
            "kitty @ set-colors -a ~/.config/kitty/colors.conf 2>/dev/null || true; " +
            "hyprctl reload 2>/dev/null || true; " +
            "pkill rofi 2>/dev/null || true; " +
            "exit $CS_OK"
        ]
        resetProcess.running = true
    }

    Process {
        id: resetProcess
        onExited: (exitCode) => {
            root.applyingCustom = false
            if (exitCode === 0) {
                root.applyStatus = "OK"
                root.undoStack = []
                root.editSequenceActive = false
                if (root.lastTheme !== "") {
                    root._setActive("theme", root.lastTheme)
                    root._beginWaitForColors(null)
                    root.paletteSynced()
                } else {
                    root._setActive("current", "")
                    root.activeSnapshot = root.snapshotOfColors(AppTheme.colors)
                    root.paletteSynced()
                    root._writeStore()
                }
            } else {
                root.applyStatus = "ERROR"
            }
        }
    }

    // Espera a que AppTheme reciba el nuevo colors.json y persiste el snapshot.
    Timer {
        id: settleTimer
        interval: 100
        repeat: true
        running: false
        onTriggered: root._pollAppliedColors()
    }

    function _beginWaitForColors(knownSnapshot) {
        root._pendingSnapshot = knownSnapshot || null
        root._awaitingColors = true
        root._awaitAttempts = 0
        settleTimer.restart()
    }

    function _pollAppliedColors() {
        root._awaitAttempts++
        var cur = root.snapshotOfColors(AppTheme.colors)
        var ready = false
        if (root._pendingSnapshot) {
            ready = root.paletteMatchesSnapshot(AppTheme.colors, root._pendingSnapshot)
        } else if (cur && root._preApplySnapshot) {
            ready = JSON.stringify(cur) !== JSON.stringify(root._preApplySnapshot)
        } else {
            ready = !!cur
        }
        if (!ready && root._awaitAttempts < 12) return
        settleTimer.stop()
        if (root._pendingSnapshot)
            root.activeSnapshot = root._pendingSnapshot
        else
            root.activeSnapshot = cur || root.activeSnapshot
        root._pendingSnapshot = null
        root._awaitingColors = false
        root.paletteSynced()
        root._writeStore()
    }

    // =====================================================================
    // Mis paletas: guardar / eliminar
    // =====================================================================
    function savePalette() {
        if (root.busy || !root.allValid) return
        var name = root.paletteName.trim()
        if (name.length === 0) {
            root.paletteError = "Escribe un nombre para la paleta."
            return
        }
        if (name.length > 36) name = name.slice(0, 36)
        var slug = root.slugForName(name)
        if (!slug) {
            root.paletteError = "El nombre necesita al menos una letra o número."
            return
        }
        root.paletteError = ""
        var hexArr = root.customHex.slice()
        if (AppTheme.accentOverride.a > 0) {
            var accHex = root.colorToHex(AppTheme.accentOverride)
            if (root.hexValid(accHex)) hexArr[root.pIdx(5)] = accHex
        }
        var entry = { name: name, slug: slug }
        root._pendingSaved = entry
        root.savingPalette = true
        savePaletteProcess.environment = ({
            WALLUST_JSON: JSON.stringify(root.schemeFromHex(hexArr)),
            TARGET_FILE: root.schemeDir + "/" + slug + ".json"
        })
        savePaletteProcess.command = [
            "sh", "-c",
            "mkdir -p \"$(dirname \"$TARGET_FILE\")\" && printf '%s' \"$WALLUST_JSON\" > \"$TARGET_FILE\""
        ]
        savePaletteProcess.running = true
    }

    Process {
        id: savePaletteProcess
        onExited: (exitCode) => {
            root.savingPalette = false
            if (exitCode === 0) {
                var entry = root._pendingSaved
                var next = []
                var replaced = false
                for (var i = 0; i < root.savedPalettes.length; i++) {
                    var p = root.savedPalettes[i]
                    if (p.slug === entry.slug) {
                        next.push(entry)
                        replaced = true
                    } else {
                        next.push(p)
                    }
                }
                if (!replaced) next.push(entry)
                root.savedPalettes = next
                root.paletteName = ""
                root._pendingSaved = null
                root._writeStore()
                root.applySaved(entry)
            } else {
                root.paletteError = "No se pudo guardar la paleta. Revisa los permisos."
                root.applyStatus = "ERROR"
                root._pendingSaved = null
            }
        }
    }

    function deletePalette(palette) {
        if (root.busy || !palette) return
        root.paletteError = ""
        root._pendingDelete = palette
        root.deletingPalette = true
        deletePaletteProcess.environment = ({
            TARGET_FILE: root.schemeDir + "/" + palette.slug + ".json"
        })
        deletePaletteProcess.command = ["sh", "-c", "rm -f \"$TARGET_FILE\""]
        deletePaletteProcess.running = true
    }

    Process {
        id: deletePaletteProcess
        onExited: (exitCode) => {
            root.deletingPalette = false
            if (exitCode === 0) {
                var p = root._pendingDelete
                var next = []
                for (var i = 0; i < root.savedPalettes.length; i++) {
                    if (root.savedPalettes[i].slug !== p.slug)
                        next.push(root.savedPalettes[i])
                }
                root.savedPalettes = next
                if (root.activeKind === "saved" && root.activeSavedName === p.name) {
                    root._setActive("current", "")
                    root.activeSnapshot = root.snapshotOfColors(AppTheme.colors)
                }
                root._writeStore()
            } else {
                root.paletteError = "No se pudo eliminar la paleta."
            }
            root._pendingDelete = null
        }
    }

    function discardChanges() {
        if (root.busy) return
        root.undoStack = []
        root.applyStatus = ""
        root.paletteSynced()
    }

    // =====================================================================
    // Selección / edición de colores
    // =====================================================================
    function selectColor(index) {
        if (root.selectedColorIndex === index) {
            root.selectedColorIndex = -1
            root.syncAccentSl()
        } else {
            root.selectedColorIndex = index
            root.syncSelectHsl()
        }
        root.editSequenceActive = false
    }

    function ensureColorSelected(index) {
        if (root.selectedColorIndex !== index) {
            root.selectedColorIndex = index
            root.syncSelectHsl()
            root.editSequenceActive = false
        }
    }

    function syncSelectHsl() {
        if (root.selectedColorIndex < 0) return
        var hex = root.customHex[root.selectedColorIndex]
        if (!root.hexValid(hex)) return
        var hsl = root.hslFromHex(hex)
        root.selectSat = hsl.s
        root.selectLight = hsl.l
    }

    function syncAccentSl() {
        var hex = root.colorToHex(AppTheme.accent)
        if (!root.hexValid(hex)) return
        var hsl = root.hslFromHex(hex)
        root.selectSat = hsl.s
        root.selectLight = hsl.l
    }

    function setHex(index, hex) {
        if (index < 0 || index >= root.customHex.length) return
        if (root.customHex[index] === hex) return
        var copy = root.customHex.slice()
        copy[index] = hex
        root.customHex = copy
    }

    function previewKeyAt(index) {
        if (index < 0 || index >= root.editableSpec.length) return ""
        return root.editableSpec[index][2]
    }

    // Ruta única de edición: actualiza el hex Y retinta la interfaz en vivo.
    function editHex(index, hex) {
        if (index < 0 || index >= root.editableSpec.length) return
        root.setHex(index, hex)
        // Si se edita directamente color5, el override de acento ya no debe taparlo.
        if (index === root.pIdx(5) && AppTheme.accentOverride.a > 0) {
            AppTheme.accentOverride = "transparent"
            root.accentHue = root.baseAccentHue
        }
        if (root.hexValid(hex)) {
            AppTheme.setPalettePreview(root.previewKeyAt(index), hex)
        }
        if (root.selectedColorIndex === index) root.syncSelectHsl()
    }

    function syncPreviews() {
        var map = {}
        for (var i = 0; i < root.editableSpec.length; i++) {
            map[root.previewKeyAt(i)] = root.customHex[i]
        }
        AppTheme.syncPalettePreview(map)
    }

    function pIdx(n) {
        return 3 + n
    }

    // ========================== DESHACER ==========================
    function captureUndo(force) {
        if (root.editSequenceActive && !force) return
        var snap
        if (root.selectedColorIndex >= 0) {
            snap = { type: "palette", hex: root.customHex.slice() }
        } else {
            snap = { type: "accent", hue: root.accentHue, sat: root.selectSat, light: root.selectLight }
        }
        var next = root.undoStack.concat([snap])
        if (next.length > 32) next.shift()
        root.undoStack = next
        root.editSequenceActive = true
    }

    function undoColor() {
        if (root.undoStack.length === 0) return
        if (root.busy) return
        var snap = root.undoStack[root.undoStack.length - 1]
        root.undoStack = root.undoStack.slice(0, root.undoStack.length - 1)
        if (snap.type === "palette") {
            root.customHex = snap.hex.slice()
            root.customDirty = true
            root.syncSelectHsl()
            root.syncPreviews()
            root.applyCustom(true)
        } else {
            root.accentHue = snap.hue
            root.selectSat = snap.sat
            root.selectLight = snap.light
            AppTheme.accentOverride = Qt.hsla(snap.hue / 360, snap.sat, snap.light, 1)
        }
        root.editSequenceActive = false
    }

    // ============================ SUB-COMPONENTES ============================
    component SectionLabel: Text {
        color: AppTheme.textSecondary
        font.family: AppTheme.fontLayout
        font.pixelSize: AppTheme.fontSmall
        font.weight: Font.Bold
        font.letterSpacing: 1.5
    }

    component Card: Rectangle {
        id: card
        default property alias content: inner.data

        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + AppTheme.paddingBase * 2
        radius: AppTheme.radiusSmall
        color: Qt.alpha(AppTheme.fg, 0.025)
        border.width: 1
        border.color: Qt.alpha(AppTheme.fg, 0.07)

        ColumnLayout {
            id: inner
            anchors.fill: parent
            anchors.margins: AppTheme.paddingBase
            spacing: AppTheme.paddingBase
        }
    }

    component ActionButton: Rectangle {
        id: btn
        property string text: ""
        property string icon: ""
        property bool highlighted: false
        property bool enabled: true
        property bool busy: false
        signal clicked()

        implicitWidth: btnRow.implicitWidth + AppTheme.paddingBase * 2
        implicitHeight: btnRow.implicitHeight + AppTheme.paddingBase * 2
        Layout.fillWidth: false
        radius: AppTheme.radiusSmall
        opacity: btn.enabled ? 1 : 0.5
        color: highlighted ? Qt.alpha(AppTheme.accent, 0.18)
             : ma.containsMouse ? AppTheme.surface
             : Qt.alpha(AppTheme.fg, 0.03)
        border.width: 1
        border.color: highlighted ? Qt.alpha(AppTheme.accent, 0.55) : Qt.alpha(AppTheme.fg, 0.08)

        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: btnRow
            anchors.fill: parent
            anchors.margins: AppTheme.paddingBase
            spacing: AppTheme.paddingSmall

            Text {
                visible: !btn.busy
                text: btn.icon
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: highlighted ? AppTheme.accent : AppTheme.textSecondary
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            Text {
                text: btn.text
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: highlighted ? AppTheme.accent : AppTheme.fg
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            Text {
                visible: btn.busy
                text: String.fromCodePoint(0xf021)
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: AppTheme.accent
                RotationAnimation on rotation {
                    running: btn.busy
                    from: 0; to: 360
                    duration: 800; loops: Animation.Infinite
                }
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            enabled: btn.enabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component ThemeChip: Rectangle {
        id: chip
        property string name: ""
        property bool active: false
        property bool loading: false

        implicitHeight: chipRow.implicitHeight + AppTheme.paddingBase * 2
        Layout.fillWidth: true
        Layout.preferredWidth: 0
        radius: AppTheme.radiusSmall
        color: active ? Qt.alpha(AppTheme.accent, 0.18)
             : ma.containsMouse ? AppTheme.surface
             : Qt.alpha(AppTheme.fg, 0.03)
        border.width: 1
        border.color: active ? Qt.alpha(AppTheme.accent, 0.55) : Qt.alpha(AppTheme.fg, 0.08)

        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: chipRow
            anchors.fill: parent
            anchors.margins: AppTheme.paddingBase
            spacing: AppTheme.paddingSmall

            Text {
                text: String.fromCodePoint(0xf1fc)
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontBase
                color: active ? AppTheme.accent : AppTheme.textSecondary
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Text {
                Layout.fillWidth: true
                text: chip.name
                elide: Text.ElideRight
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: active ? AppTheme.accent : AppTheme.fg
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Text {
                visible: chip.active || chip.loading
                text: chip.loading ? String.fromCodePoint(0xf021)
                     : String.fromCodePoint(0xf00c)
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: AppTheme.accent
                RotationAnimation on rotation {
                    running: chip.loading
                    from: 0; to: 360
                    duration: 800; loops: Animation.Infinite
                }
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            enabled: !root.busy
            cursorShape: Qt.PointingHandCursor
            onClicked: root.applyTheme(chip.name)
        }
    }

    component ColorCell: Rectangle {
        id: cell
        property int colorIndex: -1

        readonly property bool isSelected: root.selectedColorIndex === colorIndex

        implicitHeight: Math.max(AppTheme.paddingBase * 2 + tf.implicitHeight, 34)
        Layout.fillWidth: true
        Layout.preferredWidth: 0
        radius: AppTheme.radiusSmall
        color: cell.isSelected ? Qt.alpha(AppTheme.accent, 0.10)
             : cellStyle.hovered ? AppTheme.surface
             : Qt.alpha(AppTheme.fg, 0.03)
        border.width: 1
        border.color: cell.isSelected ? Qt.alpha(AppTheme.accent, 0.7)
                    : cellStyle.hovered || cell.fieldActive ? Qt.alpha(AppTheme.accent, 0.45)
                    : Qt.alpha(AppTheme.fg, 0.08)
        clip: true

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            anchors.fill: parent
            anchors.margins: AppTheme.paddingBase
            spacing: AppTheme.paddingSmall

            Text {
                Layout.preferredWidth: cellCellLabelW
                property int cellCellLabelW: root.editableSpec[cell.colorIndex] && root.editableSpec[cell.colorIndex][0].length > 2 ? 34 : 20
                text: root.editableSpec[cell.colorIndex] ? root.editableSpec[cell.colorIndex][0] : ""
                horizontalAlignment: Text.AlignHCenter
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: AppTheme.textSecondary
            }

            Rectangle {
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: AppTheme.radiusSmall
                color: root.hexColor(root.customHex[cell.colorIndex])
                border.width: 1
                border.color: Qt.alpha(AppTheme.fg, 0.3)

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.selectColor(cell.colorIndex)
                        tf.forceActiveFocus()
                    }
                }
            }

            TextField {
                id: tf
                Layout.fillWidth: true
                property bool fieldActive: false
                text: root.customHex[cell.colorIndex]
                selectByMouse: true
                validator: RegularExpressionValidator {
                    regularExpression: /(^$)|(^#[0-9a-fA-F]{6}$)/
                }
                onTextEdited: {
                    root.captureUndo()
                    root.editHex(cell.colorIndex, tf.text)
                    root.ensureColorSelected(cell.colorIndex)
                    root.customDirty = true
                }
                onActiveFocusChanged: {
                    tf.fieldActive = tf.activeFocus
                    if (tf.activeFocus) root.ensureColorSelected(cell.colorIndex)
                    else root.editSequenceActive = false
                }
                onAccepted: {
                    root.editHex(cell.colorIndex, tf.text.length === 7 ? tf.text : (tf.text.length === 6 ? "#" + tf.text : tf.text))
                    root.syncSelectHsl()
                    root.editSequenceActive = false
                }

                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: root.hexValid(tf.text) ? AppTheme.fg : AppTheme.critical
                background: Rectangle {
                    radius: AppTheme.radiusSmall
                    color: Qt.alpha(AppTheme.fg, 0.06)
                    border.width: 1
                    border.color: tf.fieldActive ? Qt.alpha(AppTheme.accent, 0.5) : Qt.alpha(AppTheme.fg, 0.1)
                }
            }

            Text {
                visible: cell.isSelected
                text: String.fromCodePoint(0xf245) // puntero
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: AppTheme.accent
            }
        }

        MouseArea {
            id: cellStyle
            property bool hovered: false
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.selectColor(cell.colorIndex)
                tf.forceActiveFocus()
            }
            onEntered: cellStyle.hovered = true
            onExited: cellStyle.hovered = false
            z: -1
        }
    }

    component SavedPaletteChip: RowLayout {
        id: chip
        property var palette: ({})

        readonly property bool active: root.activeKind === "saved"
            && root.activeSavedName === (palette ? palette.name : "")

        spacing: 0

        Rectangle {
            implicitWidth: applyRow.implicitWidth + AppTheme.paddingBase * 2
            implicitHeight: 32
            radius: AppTheme.radiusSmall
            color: chip.active ? Qt.alpha(AppTheme.accent, 0.18)
                 : applyMa.containsMouse ? AppTheme.surface
                 : Qt.alpha(AppTheme.fg, 0.03)
            border.width: 1
            border.color: chip.active ? Qt.alpha(AppTheme.accent, 0.55) : Qt.alpha(AppTheme.fg, 0.08)

            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }

            RowLayout {
                id: applyRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: AppTheme.paddingBase
                anchors.rightMargin: AppTheme.paddingBase
                spacing: AppTheme.paddingSmall

                Text {
                    text: chip.active ? String.fromCodePoint(0xf00c) : String.fromCodePoint(0xf1fc)
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontSmall
                    color: chip.active ? AppTheme.accent : AppTheme.textSecondary
                }

                Text {
                    Layout.maximumWidth: 190
                    text: chip.palette ? chip.palette.name : ""
                    elide: Text.ElideRight
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontSmall
                    font.weight: Font.Bold
                    color: chip.active ? AppTheme.accent : AppTheme.fg
                }
            }

            MouseArea {
                id: applyMa
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.busy
                cursorShape: Qt.PointingHandCursor
                onClicked: root.applySaved(chip.palette)
            }
        }

        Rectangle {
            implicitWidth: 32
            implicitHeight: 32
            radius: AppTheme.radiusSmall
            color: deleteMa.containsMouse ? Qt.alpha(AppTheme.critical, 0.18) : "transparent"

            Text {
                anchors.centerIn: parent
                text: "✕"
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: deleteMa.containsMouse ? AppTheme.critical : AppTheme.textTertiary
            }

            MouseArea {
                id: deleteMa
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.busy
                cursorShape: Qt.PointingHandCursor
                onClicked: root.deletePalette(chip.palette)
            }
        }
    }

    // =====================================================================
    // UI
    // =====================================================================
    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.vertical.policy: ScrollBar.AsNeeded

        ColumnLayout {
            width: root.width
            spacing: AppTheme.paddingBase

            // ── Paleta activa ──
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: activeBox.implicitHeight + AppTheme.paddingBase * 2
                radius: AppTheme.radiusSmall
                color: Qt.alpha(AppTheme.fg, 0.025)
                border.width: 1
                border.color: Qt.alpha(AppTheme.fg, 0.07)

                ColumnLayout {
                    id: activeBox
                    anchors.fill: parent
                    anchors.margins: AppTheme.paddingBase
                    spacing: AppTheme.paddingSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingBase

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: AppTheme.radiusSmall
                            color: Qt.alpha(AppTheme.accent, 0.14)

                            Text {
                                anchors.centerIn: parent
                                text: String.fromCodePoint(0xf1fc)
                                font.family: AppTheme.fontMono
                                font.pixelSize: AppTheme.fontBase
                                color: AppTheme.accent
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: root.activeLabel
                                elide: Text.ElideRight
                                font.family: AppTheme.fontLayout
                                font.pixelSize: AppTheme.fontBase
                                font.weight: Font.Bold
                                color: AppTheme.fg
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.activeSubtitle
                                elide: Text.ElideRight
                                font.family: AppTheme.fontLayout
                                font.pixelSize: AppTheme.fontSmall
                                color: root.customDirty ? AppTheme.warning : AppTheme.textSecondary
                            }
                        }

                        Text {
                            visible: root.applyStatus !== ""
                            text: root.applyStatus === "OK" ? "Listo" : "Error"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: root.applyStatus === "OK" ? AppTheme.success : AppTheme.critical
                        }
                    }

                    Row {
                        Layout.fillWidth: true
                        spacing: 4

                        Repeater {
                            model: 19
                            delegate: Rectangle {
                                width: 16
                                height: 16
                                radius: 3
                                color: root.hexColor(root.customHex[index])
                                border.width: 1
                                border.color: Qt.alpha(AppTheme.fg, 0.18)
                                opacity: index < 3 ? 0.85 : 1
                            }
                        }
                    }
                }
            }

            // ── Editor de color ──
            SectionLabel { text: "EDITOR DE COLOR" }

            Card {
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall

                        SectionLabel { text: root.targetLabel }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: root.targetHex
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }

                        Rectangle {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            radius: AppTheme.radiusSmall
                            color: root.targetColor
                            border.width: 1
                            border.color: Qt.alpha(AppTheme.fg, 0.3)
                        }
                    }

                    // Barra de matiz continua (0-360).
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 26
                        radius: height / 2
                        border.width: 1
                        border.color: Qt.alpha(AppTheme.fg, 0.12)
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.00; color: "#ff0000" }
                                GradientStop { position: 0.17; color: "#ffff00" }
                                GradientStop { position: 0.33; color: "#00ff00" }
                                GradientStop { position: 0.50; color: "#00ffff" }
                                GradientStop { position: 0.67; color: "#0000ff" }
                                GradientStop { position: 0.83; color: "#ff00ff" }
                                GradientStop { position: 1.00; color: "#ff0000" }
                            }
                        }

                        Rectangle {
                            y: (parent.height - 18) / 2
                            x: Math.max(3, Math.min(parent.width - 21, (root.barHue / 360) * (parent.width - 24) + 3))
                            width: 18
                            height: 18
                            radius: 9
                            color: root.targetColor
                            border.width: 2
                            border.color: AppTheme.fg
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onPressed: (event) => {
                                root.captureUndo()
                                root.setBarHueFromX(event.x, parent.width)
                            }
                            onPositionChanged: (event) => {
                                if (event.pressed) root.setBarHueFromX(event.x, parent.width)
                            }
                            onReleased: (event) => { root.editSequenceActive = false }
                        }
                    }

                    // Pad de saturación × luminosidad.
                    Rectangle {
                        id: slPad
                        Layout.fillWidth: true
                        implicitHeight: 128
                        radius: AppTheme.radiusSmall
                        border.width: 1
                        border.color: Qt.alpha(AppTheme.fg, 0.12)
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "#ffffff" }
                                GradientStop { position: 1.0; color: Qt.hsla(root.barHue / 360, 1, 0.5, 1) }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Vertical
                                GradientStop { position: 0.0; color: "#ffffff" }
                                GradientStop { position: 0.5; color: "transparent" }
                                GradientStop { position: 1.0; color: "#000000" }
                            }
                        }

                        Rectangle {
                            x: Math.max(0, Math.min(parent.width - width, root.selectSat * (parent.width - width)))
                            y: Math.max(0, Math.min(parent.height - height, (1 - root.selectLight) * (parent.height - height)))
                            width: 16
                            height: 16
                            radius: 8
                            color: root.targetColor
                            border.width: 2
                            border.color: AppTheme.fg
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.CrossCursor
                            onPressed: (event) => {
                                root.captureUndo()
                                root.setPadFromXY(event.x, event.y, parent.width, parent.height)
                            }
                            onPositionChanged: (event) => {
                                if (event.pressed) root.setPadFromXY(event.x, event.y, parent.width, parent.height)
                            }
                            onReleased: (event) => { root.editSequenceActive = false }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall

                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: root.selectedColorIndex >= 0
                                ? "Editando el color seleccionado de la paleta."
                                : "Sin selección editas el acento. Toca un color de la paleta para editarlo."
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontTiny
                            color: AppTheme.textTertiary
                        }

                        ActionButton {
                            text: "Restablecer"
                            icon: String.fromCodePoint(0xf0e2)
                            enabled: !root.busy
                            onClicked: root.resetTarget()
                        }
                    }
                }
            }

            // ── Colores de la paleta ──
            RowLayout {
                Layout.fillWidth: true

                SectionLabel { text: "COLORES DE LA PALETA" }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.customDirty
                    text: String.fromCodePoint(0xf05a)
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontSmall
                    color: AppTheme.warning
                }
            }

            Card {
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall
                        ColorCell { colorIndex: 0 }
                        ColorCell { colorIndex: 1 }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall
                        ColorCell { colorIndex: 2 }
                        Item { Layout.fillWidth: true; Layout.preferredHeight: 34 }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall
                        Repeater { model: 4; delegate: ColorCell { colorIndex: 3 + index } }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall
                        Repeater { model: 4; delegate: ColorCell { colorIndex: 7 + index } }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall
                        Repeater { model: 4; delegate: ColorCell { colorIndex: 11 + index } }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall
                        Repeater { model: 4; delegate: ColorCell { colorIndex: 15 + index } }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall

                        ActionButton {
                            text: "Deshacer"
                            icon: String.fromCodePoint(0xf0e2)
                            enabled: root.canUndo && !root.busy
                            onClicked: root.undoColor()
                        }

                        ActionButton {
                            visible: root.customDirty
                            text: "Descartar"
                            icon: String.fromCodePoint(0xf00d)
                            enabled: !root.busy
                            onClicked: root.discardChanges()
                        }

                        Item { Layout.fillWidth: true }

                        ActionButton {
                            visible: root.activeKind === "custom"
                            text: "Quitar custom"
                            icon: String.fromCodePoint(0xf0e2)
                            enabled: !root.busy
                            onClicked: root.resetCustom()
                        }

                        ActionButton {
                            text: root.applyingCustom ? "Aplicando…" : "Aplicar cambios"
                            icon: String.fromCodePoint(0xf00c)
                            highlighted: root.customDirty || AppTheme.accentOverride.a > 0
                            enabled: root.allValid && !root.busy
                            busy: root.applyingCustom
                            onClicked: root.applyCustom()
                        }
                    }

                    Text {
                        visible: root.applyStatus !== ""
                        Layout.fillWidth: true
                        text: root.applyStatus === "OK"
                            ? "Cambios aplicados correctamente."
                            : "Error al aplicar. Revisa ~/.cache/wallust-apply.log."
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontTiny
                        color: root.applyStatus === "OK" ? AppTheme.success : AppTheme.critical
                    }
                }
            }

            // ── Mis paletas ──
            SectionLabel { text: "MIS PALETAS" }

            Card {
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall

                        TextField {
                            id: paletteNameField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            text: root.paletteName
                            placeholderText: "Nombre de la paleta…"
                            selectByMouse: true
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.fg
                            placeholderTextColor: AppTheme.textTertiary
                            selectionColor: Qt.alpha(AppTheme.accent, 0.4)
                            onTextEdited: {
                                root.paletteName = text
                                if (root.paletteError !== "") root.paletteError = ""
                            }
                            onAccepted: root.savePalette()
                            background: Rectangle {
                                radius: AppTheme.radiusSmall
                                color: Qt.alpha(AppTheme.fg, 0.06)
                                border.width: 1
                                border.color: paletteNameField.activeFocus
                                    ? Qt.alpha(AppTheme.accent, 0.5)
                                    : Qt.alpha(AppTheme.fg, 0.1)
                            }
                        }

                        ActionButton {
                            text: root.savingPalette ? "Guardando…" : "Guardar paleta"
                            icon: String.fromCodePoint(0xf0c7)
                            highlighted: root.paletteName.trim().length > 0
                            enabled: root.paletteName.trim().length > 0 && root.allValid && !root.busy
                            busy: root.savingPalette
                            onClicked: root.savePalette()
                        }
                    }

                    Text {
                        visible: root.paletteError !== ""
                        Layout.fillWidth: true
                        text: root.paletteError
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontTiny
                        color: AppTheme.critical
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall

                        Repeater {
                            model: root.savedPalettes
                            delegate: SavedPaletteChip {
                                required property var modelData
                                palette: modelData
                            }
                        }
                    }

                    Text {
                        visible: root.savedPalettes.length === 0
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: "Guarda la paleta actual con un nombre para reutilizarla más tarde."
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontTiny
                        color: AppTheme.textTertiary
                    }

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: "Guardar una paleta también la aplica. Se almacena en colorschemes/user-<nombre>.json."
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontTiny
                        color: AppTheme.textTertiary
                    }
                }
            }

            // ── Temas sugeridos (abajo) ──
            SectionLabel { text: "TEMAS SUGERIDOS" }

            Flow {
                Layout.fillWidth: true
                spacing: AppTheme.paddingSmall

                Repeater {
                    model: root.themes
                    delegate: Item {
                        width: (parent.width - AppTheme.paddingSmall) / 2
                        height: 40
                        ThemeChip {
                            anchors.fill: parent
                            name: modelData
                            active: root.activeKind === "theme" && root.activeTheme === modelData
                            loading: root.applying && root.applyTarget === modelData
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.preferredWidth: root.width
                wrapMode: Text.WordWrap
                text: "Los cambios se guardan en ~/.config/wallust/colorschemes/ y se aplican con Wallust y sus hooks."
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontTiny
                color: AppTheme.textTertiary
            }

            Item { Layout.fillHeight: true }
        }
    }

    // ============================ HELPERS ============================
    function hexToRgb01(hex) {
        var s = root.hexValid(hex) ? hex : "#555555"
        return {
            r: parseInt(s.slice(1, 3), 16) / 255,
            g: parseInt(s.slice(3, 5), 16) / 255,
            b: parseInt(s.slice(5, 7), 16) / 255
        }
    }

    function rgb01ToHex(r, g, b) {
        function ch(v) {
            var n = Math.max(0, Math.min(255, Math.round(v * 255)))
            var h = n.toString(16)
            return h.length === 1 ? "0" + h : h
        }
        return "#" + ch(r) + ch(g) + ch(b)
    }

    function hslFromHex(hex) {
        var c = root.hexToRgb01(hex)
        var r = c.r, g = c.g, b = c.b
        var max = Math.max(r, g, b), min = Math.min(r, g, b)
        var l = (max + min) / 2
        var h = 0, s = 0
        if (max !== min) {
            var d = max - min
            s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
            if (max === r) h = ((g - b) / d + (g < b ? 6 : 0))
            else if (max === g) h = (b - r) / d + 2
            else h = (r - g) / d + 4
            h *= 60
        }
        return { h: h, s: s, l: l }
    }

    function colorAtIndex(i) {
        if (!root.pal || !root.pal.colors) return "#555"
        var c = root.pal.colors["color" + i]
        return c ? c : "#555"
    }

    function hueOf(c) {
        var r = c.r, g = c.g, b = c.b
        var max = Math.max(r, g, b), min = Math.min(r, g, b)
        var h = 0
        if (max !== min) {
            var d = max - min
            if (max === r) h = ((g - b) / d + (g < b ? 6 : 0))
            else if (max === g) h = (b - r) / d + 2
            else h = (r - g) / d + 4
            h *= 60
        }
        return h
    }

    readonly property int baseAccentHue: Math.round(root.hueOf(AppTheme.color5))
    property int accentHue: baseAccentHue

    onBaseAccentHueChanged: root.accentHue = root.baseAccentHue

    readonly property int barHue: root.selectedColorIndex >= 0
        ? Math.round(root.hslFromHex(root.customHex[root.selectedColorIndex]).h)
        : root.accentHue
    readonly property string targetLabel: root.selectedColorIndex >= 0
        ? ("COLOR " + (root.editableSpec[root.selectedColorIndex] ? root.editableSpec[root.selectedColorIndex][0] : "")).toUpperCase()
        : "COLOR DE ACENTO"
    readonly property string targetHex: root.selectedColorIndex >= 0
        ? root.customHex[root.selectedColorIndex]
        : AppTheme.accent.toString()
    readonly property color targetColor: root.selectedColorIndex >= 0
        ? root.hexColor(root.customHex[root.selectedColorIndex])
        : AppTheme.accent

    function setBarHueFromX(x, width) {
        var h = Math.max(0, Math.min(360, (x / width) * 360))
        if (root.selectedColorIndex >= 0) {
            var col = Qt.hsla(h / 360, root.selectSat, root.selectLight, 1)
            root.editHex(root.selectedColorIndex, root.rgb01ToHex(col.r, col.g, col.b))
            root.customDirty = true
        } else {
            root.accentHue = h
            AppTheme.accentOverride = Qt.hsla(h / 360, root.selectSat, root.selectLight, 1)
        }
    }

    function setPadFromXY(x, y, width, height) {
        var sat = Math.max(0, Math.min(1, x / width))
        var light = Math.max(0, Math.min(1, 1 - (y / height)))
        root.selectSat = sat
        root.selectLight = light
        if (root.selectedColorIndex >= 0) {
            var col = Qt.hsla(root.barHue / 360, sat, light, 1)
            root.editHex(root.selectedColorIndex, root.rgb01ToHex(col.r, col.g, col.b))
            root.customDirty = true
        } else {
            AppTheme.accentOverride = Qt.hsla(root.accentHue / 360, sat, light, 1)
        }
    }

    function resetTarget() {
        if (root.selectedColorIndex >= 0) {
            var spec = root.editableSpec[root.selectedColorIndex]
            var orig = root.palValue(spec[1], spec[2], "")
            if (orig) {
                root.captureUndo()
                root.editHex(root.selectedColorIndex, root.colorToHex(orig))
                root.syncSelectHsl()
                root.customDirty = true
            }
        } else {
            root.captureUndo()
            root.resetAccent()
            root.syncAccentSl()
        }
    }

    function resetAccent() {
        root.accentHue = root.baseAccentHue
        AppTheme.accentOverride = "transparent"
    }
}
