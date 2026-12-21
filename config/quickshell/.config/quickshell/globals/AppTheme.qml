import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
// globals/AppTheme.qml
pragma Singleton

QtObject {
    id: root

    // 1. Cargamos el archivo JSON de Wallust de forma reactiva
    property FileView wallustFile
    property var colors: {
        try {
            return JSON.parse(wallustFile.text());
        } catch (e) {
            return null;
        }
    }
    // 2.5 Preview en runtime de la paleta (Panel de Control): sobrescribe
    // temporalmente cualquier color de colors.json sin re-renderizar wallust.
    // La interfaz completa se retinta en vivo mientras el usuario edita.
    property var palettePreview: ({})
    function setPalettePreview(key, hex) {
        if (!root.previewHexValid(hex)) return
        var copy = {}
        for (var k in root.palettePreview) copy[k] = root.palettePreview[k]
        copy[key] = hex
        root.palettePreview = copy
    }
    function syncPalettePreview(map) {
        var copy = {}
        for (var k in map) {
            if (root.previewHexValid(map[k])) copy[k] = map[k]
        }
        root.palettePreview = copy
    }
    function clearPalettePreview() {
        root.palettePreview = {}
    }
    function previewHexValid(hex) {
        return /^#[0-9a-fA-F]{6}$/.test(hex)
    }
    function prev(key, fallback) {
        var p = root.palettePreview[key]
        return p ? p : fallback
    }
    // 3. Paleta de Colores Dinámica (Con Fallbacks estilo Catppuccin Mocha)
    readonly property color bg: root.prev("background", colors ? colors.special.background : "#1e1e2e")
    readonly property color fg: root.prev("foreground", colors ? colors.special.foreground : "#cdd6f4")
    readonly property color cursor: root.prev("cursor", colors ? colors.special.cursor : "#f5e0dc")
    readonly property color borderColor: Qt.alpha(root.fg, 0.3)
    // Colores base (0-7)
    readonly property color color0: root.prev("color0", colors ? colors.colors.color0 : "#11111b")
    readonly property color color1: root.prev("color1", colors ? colors.colors.color1 : "#f38ba8")
    readonly property color color2: root.prev("color2", colors ? colors.colors.color2 : "#a6e3a1")
    readonly property color color3: root.prev("color3", colors ? colors.colors.color3 : "#f9e2af")
    readonly property color color4: root.prev("color4", colors ? colors.colors.color4 : "#89b4fa")
    readonly property color color5: root.prev("color5", colors ? colors.colors.color5 : "#cba6f7")
    readonly property color color6: root.prev("color6", colors ? colors.colors.color6 : "#89dceb")
    readonly property color color7: root.prev("color7", colors ? colors.colors.color7 : "#bac2de")
    // Colores brillantes / intensos (8-15)
    readonly property color color8: root.prev("color8", colors ? colors.colors.color8 : "#585b70")
    readonly property color color9: root.prev("color9", colors ? colors.colors.color9 : "#f38ba8")
    readonly property color color10: root.prev("color10", colors ? colors.colors.color10 : "#a6e3a1")
    readonly property color color11: root.prev("color11", colors ? colors.colors.color11 : "#f9e2af")
    readonly property color color12: root.prev("color12", colors ? colors.colors.color12 : "#89b4fa")
    readonly property color color13: root.prev("color13", colors ? colors.colors.color13 : "#cba6f7")
    readonly property color color14: root.prev("color14", colors ? colors.colors.color14 : "#89dceb")
    readonly property color color15: root.prev("color15", colors ? colors.colors.color15 : "#a6adc8")
    // Alias semánticos (Para hacer tu UI más fácil de programar)
    // `accentOverride`: cuando no es transparente, sustituye a `accent`.
    // Lo usa el Panel de Control para el ajuste fino del color de acento
    // en runtime (sin regenerar la paleta de wallust).
    property color accentOverride: "transparent"
    readonly property color accent: accentOverride.a > 0 ? accentOverride : color5
    readonly property color critical: color1
    readonly property color warning: color3
    readonly property color success: color2
    readonly property color powerColor: "#f38ba8"
    // Texto y superficies derivados (usar estos y no hardcodear alphas)
    readonly property color textSecondary: Qt.alpha(root.fg, 0.6)
    readonly property color textTertiary: Qt.alpha(root.fg, 0.4)
    // Overlay para estados hover sobre superficies.
    readonly property color surface: Qt.alpha(root.fg, 0.08)
    // Fondo sólido para superficies elevadas (popups, tarjetas).
    readonly property color bgPopup: Qt.alpha(root.bg, 0.92)
    // 4. Sistema de Diseño (Métricas fijas de UI)
    // Inter no estaba instalada (fc-match caía a Noto Sans); usamos una fuente
    // presente para que el diseño renderice como se espera en todos los widgets.
    readonly property string fontLayout: "Noto Sans"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property int fontTiny: 10
    readonly property int fontSmall: 11
    readonly property int fontBase: 14
    readonly property int fontLarge: 18
    readonly property int paddingSmall: 4
    readonly property int paddingBase: 8
    readonly property int paddingLarge: 12
    readonly property int radiusSmall: 4
    readonly property int radius: 8
    readonly property int radiusLarge: 12
    // Bar  (waybar es de 35 pero no ocupa todo asi que xd)
    readonly property int heightBar: 30
    readonly property color bgModule: Qt.alpha(root.bg, 0.85)
    // Hover para módulos de barra: mismo alfa que bgModule para que la
    // ColorAnimation no atraviese valores casi transparentes (evita el flash).
    readonly property color bgModuleHover: Qt.lighter(root.bgModule, 1.2)
    // 5.5 Música (YouTube Music)
    readonly property color musicAccent: root.color11
    readonly property color musicAccentBright: root.color14
    readonly property color musicAccentDim: Qt.alpha(root.color11, 0.35)
    readonly property color musicSurface: Qt.alpha(root.bg, 0.5)
    readonly property int musicArtRadius: root.radiusLarge
    // 5. Workspace Overview (SUPER+TAB)
    // Preferencias configurables: viven en SettingsService y se exponen aquí
    // con el mismo nombre para conservar los call sites existentes.
    readonly property bool overviewBlur: SettingsService.overviewBlur
    readonly property bool overviewBackdrop: SettingsService.overviewBackdrop
    readonly property real overviewBackdropOpacity: SettingsService.overviewBackdropOpacity
    readonly property bool overviewCloseOnFocusLoss: SettingsService.overviewCloseOnFocusLoss
    readonly property bool overviewHideEmptyRows: SettingsService.overviewHideEmptyRows
    readonly property bool overviewPreviewsEnabled: SettingsService.overviewPreviewsEnabled
    // "event": recaptura solo cuando cambia una ventana (mucho más liviano que
    // "live", que mantiene ScreencopyView capturando todas las ventanas a vsync).
    readonly property string overviewPreviewMode: SettingsService.overviewPreviewMode
    readonly property bool overviewShowSpecialWorkspaces: SettingsService.overviewShowSpecialWorkspaces
    readonly property real overviewPanelOpacity: SettingsService.overviewPanelOpacity
    readonly property real overviewWorkspaceOpacity: SettingsService.overviewWorkspaceOpacity
    readonly property bool overviewAnimations: SettingsService.overviewAnimations
    readonly property bool overviewShowCornerGears: SettingsService.overviewShowCornerGears
    // Timing
    readonly property int overviewEventDebounceMs: 40
    readonly property int overviewRaceConditionDelay: 150
    readonly property int overviewAnimFast: 120
    readonly property int overviewAnimBase: 180
    readonly property int overviewAnimGear: 220
    // Grid
    readonly property int overviewRows: 2
    readonly property int overviewColumns: 5
    readonly property real overviewScale: 0.16
    readonly property real overviewSpacing: 5
    readonly property real overviewPanelPadding: 12
    readonly property real overviewWorkspaceNumberBaseSize: 250
    // Previews
    readonly property int overviewPreviewRecaptureDelayMs: 500
    readonly property real overviewIconToWindowRatio: 0.25
    // Special workspaces
    readonly property int overviewSpecialColumns: 5
    // Engranajes del Overview
    readonly property int overviewTileGearTeeth: 24
    readonly property real overviewTileGearRatio: 0.055
    readonly property int overviewSpecialGearTeeth: 12
    readonly property real overviewSpecialGearSize: 158
    readonly property real overviewSelectedScale: 1.03
    readonly property real overviewCornerGearOpacity: 0.16
    readonly property real overviewBackdropGearOpacity: 0.09
    // 6. Wallpapers picker (Quickshell)
    readonly property int wpWindowWidth: 1280
    readonly property int wpWindowHeight: 680
    readonly property int wpSidebarWidth: 260
    readonly property int wpHeaderHeight: 104
    readonly property int wpTileW: 232
    readonly property int wpTileH: 168
    readonly property int wpCellW: 236
    readonly property int wpCellH: 176
    readonly property int wpThumbW: 384
    readonly property int wpThumbH: 216
    readonly property color wpCurrentRing: root.accent
    readonly property bool wpBackdrop: true
    readonly property real wpBackdropOpacity: 0.5
    readonly property bool wpBlur: true
    readonly property bool wpCloseOnFocusLoss: true
    readonly property int wpAnimFast: 120
    readonly property int wpAnimBase: 200
    readonly property int wpAnimSlow: 280
    // Tablero de engranajes del picker (cada wallpaper = mini-engranaje con su
    // imagen): wpBoardCols columnas fijas × N filas (las que hagan falta, scroll).
    readonly property int wpBoardCols: 5
    readonly property int wpBoardRows: 4
    readonly property real wpBoardGap: 42
    // Tamaño base de cada engranaje; en el tablero real el engranaje se escala
    // para llenar su celda (celda < wpGearMaxCell).
    readonly property int wpGearSlotW: 92
    readonly property int wpGearSlotH: 92
    // Tope de celda: el tablero llena el ancho disponible con 5 columnas pero
    // nunca hace celdas más grandes que esto. Ajustado con wpBoardGap para que
    // el desborde del engranaje enfocado (escala 1.22) quepa en su propia celda
    // y NUNCA se recorte en los bordes del grid.
    readonly property real wpGearMaxCell: 224
    // Tope de la PREVIEW (disco con la imagen): el engranaje puede crecer más
    // que esto, pero la imagen del fondo no (el engranaje se ve más grande por
    // la corona extra, sin agrandar la preview).
    readonly property real wpGearPreviewCap: 134
    // Altura mínima de los dientes del engranaje del picker: la silueta la
    // escala con su tamaño (up to ~15px) manteniendo la proporción del launcher.
    readonly property real wpGearToothH: 8
    readonly property real wpGearFocusScale: 1.22
    readonly property int wpGearAnimRest: 240
    readonly property int wpGearSpinDeg: 90
    // Margen real alrededor del tablero dentro de su sección (caja invisible).
    readonly property int wpGearHostPad: 20
    readonly property int wpGearSpinMs: 240
    // Duración (ms) del "paso con retorno": traslación del tablero al cambiar el foco.
    readonly property int wpGearStepMs: 180
    // 7. Launcher Gear (SUPER+D)
    // El engranaje está compuesto por: hub central (buscador + app enfocada),
    // corona con `gearStationCount` estaciones (la frontal es la del centro),
    // y dos satélites laterales que muestran el anillo completo (overflow).
    readonly property int launcherGearStations: 8
    // mod 360 == 0
    // Radio de paso del engranaje. Es más grande que el anillo de tarjetas
    // (`launcherSlotOrbit`) para que el aro y los dientes queden FUERA de las
    // tarjetas y se lean: sin esto las 8 tarjetas tapan la corona entera.
    readonly property real launcherGearRadius: 300
    readonly property real launcherGearToothH: 48
    // Radio donde orbitan las 8 tarjetas de apps (dentro del aro).
    readonly property real launcherSlotOrbit: 232
    readonly property real launcherCenterSize: 172 // hub circular (diámetro)
    readonly property real launcherSatellites: 3 // dientes por satélite
    readonly property real launcherSatRadius: 78
    readonly property real launcherSatGap: 46 // separación para que el satélite no se solape con el principal
    readonly property real launcherSatToothH: 17 // diente del satélite (satRadius * 0.22)
    readonly property real launcherSlotW: 84
    readonly property real launcherSlotH: 86
    readonly property real launcherIconPx: 34
    readonly property int launcherAnimRest: 240 // reasentamiento del anillo
    readonly property int launcherAnimSpin: 600 // spin de arrastre al buscar
    readonly property int launcherGearTransitionMs: 600 // transición de cambio de página (rotación de roles)
    readonly property real launcherPressScale: 0.95 // diente presionado (click)
    readonly property bool launcherBlur: true
    readonly property bool launcherBackdrop: false
    readonly property real launcherBackdropOpacity: 0
    readonly property bool launcherCloseOnFocusLoss: true

    // 8. Notificaciones (toast + popup de hover)
    // Timeouts en segundos por urgencia (paridad con el viejo config de swaync:
    // normal 8s, low 5s, critical nunca). Se aplican cuando el app no envía
    // expireTimeout explícito (lo habitual con notify-send, que manda -1).
    readonly property int notificationsTimeoutNormal: 8
    readonly property int notificationsTimeoutLow: 5
    readonly property int notificationsToastWidth: 420
    readonly property int notificationsToastMaxVisible: 3
    readonly property int notificationsToastGap: 8

    // Alto de una fila del historial (item compacto del popup). Vive aquí
    // porque el popup lo necesita para acotar el alto del área con scroll
    // antes de que exista ningún delegate.
    readonly property int notificationsHistoryRowHeight: 72

    // Cuántas filas se ven sin desplazamiento en el popup.
    readonly property int notificationsHistoryMaxVisible: 5

    wallustFile: FileView {
        path: Qt.resolvedUrl("file://" + Quickshell.env("HOME") + "/.cache/wallust/colors.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    // 2. Parseamos el JSON para extraer los colores

    // Señal agregada: CUALQUIER cambio efectivo de paleta (recarga de wallust,
    // preview del Panel de Control o accentOverride) debe repintar los Canvas
    // que no son Items (engranajes). `colors` solo cambia al recargar el
    // archivo, por eso no basta con la señal onColorsChanged.
    signal paletteChanged()

    onColorsChanged: root.paletteChanged()
    onPalettePreviewChanged: root.paletteChanged()
    onAccentOverrideChanged: root.paletteChanged()

}
