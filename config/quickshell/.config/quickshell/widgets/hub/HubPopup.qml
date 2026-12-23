// widgets/hub/HubPopup.qml
// Popup unificado de la barra en dos columnas:
//   - Izquierda: bloque de música (vinilo, pista, progreso y controles).
//   - Derecha: brillo de pantalla + volumen de salida y entrada con controles
//     completos (mute, −/+, slider) y accesos a las secciones del panel.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

import qs.globals
import qs.services
import qs.widgets.volume
import qs.widgets.music

PopupWindow {
    id: popup

    property Item anchorItem
    property bool requestOpen: false
    property bool shown: false

    readonly property bool hovered: hoverHandler.hovered
    readonly property bool hasPlayer: MprisService.activePlayer !== null
    // El contenido pesado vive en un Loader (solo mientras el popup está
    // abierto). Se conserva la última altura para que al reabrir no salte.
    readonly property real contentHeight: contentLoader.item ? contentLoader.item.implicitHeight : 0
    property real lastContentHeight: 420
    onContentHeightChanged: {
        if (contentHeight > 0)
            lastContentHeight = contentHeight
    }
    // Mientras se arrastra un slider el popup no debe cerrarse por perder hover.
    readonly property bool interacting: contentLoader.item ? contentLoader.item.dragging : false

    visible: shown

    onRequestOpenChanged: {
        if (requestOpen) {
            closeAnim.stop()
            if (shown) {
                card.opacity = 0
                card.scale = 0.92
                card.y = 8
                openAnim.start()
            } else {
                shown = true
            }
        } else if (shown && !closeAnim.running && !interacting) {
            closeAnim.start()
        }
    }

    onInteractingChanged: {
        if (!interacting && !requestOpen && shown && !closeAnim.running) {
            closeAnim.start()
        }
    }

    onShownChanged: {
        if (shown) {
            card.opacity = 0
            card.scale = 0.92
            card.y = 8
            openAnim.start()
        }
    }

    anchor.item: anchorItem
    anchor.rect.x: anchorItem ? (anchorItem.width / 2 - implicitWidth / 2) : 0
    anchor.rect.y: anchorItem ? anchorItem.height : 0
    anchor.adjustment: PopupAdjustment.Slide

    implicitWidth: 860
    implicitHeight: card.implicitHeight
    color: "transparent"

    Rectangle {
        id: card
        width: popup.implicitWidth
        implicitHeight: (contentLoader.item ? contentLoader.item.implicitHeight : popup.lastContentHeight)
            + (AppTheme.paddingLarge + AppTheme.paddingSmall) * 2
        radius: AppTheme.radiusLarge
        color: AppTheme.bgPopup
        border.width: 1
        border.color: AppTheme.borderColor
        transformOrigin: Item.Top
        clip: true

        Behavior on implicitHeight {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        HoverHandler {
            id: hoverHandler
        }

        Loader {
            id: contentLoader
            anchors.fill: parent
            anchors.margins: AppTheme.paddingLarge + AppTheme.paddingSmall
            active: popup.shown || popup.requestOpen
            sourceComponent: contentComponent
        }
    }

    Component {
        id: contentComponent

        RowLayout {
            id: layout
            width: parent.width
            spacing: 18
            readonly property bool dragging: brightnessSlider.dragging
                || outputDevice.dragging || inputDevice.dragging

            // ═══════════════════ COLUMNA IZQUIERDA: MÚSICA ═══════════════
            ColumnLayout {
                Layout.preferredWidth: 320
                Layout.fillHeight: true
                spacing: AppTheme.paddingBase

                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    SectionHeader { text: "Música" }
                    Item { Layout.fillWidth: true }

                    HubIconButton {
                        visible: popup.hasPlayer
                        glyph: "󰈈"
                        tooltip: "Enfocar reproductor"
                        tint: AppTheme.musicAccent
                        onClicked: MprisService.focusPlayer()
                    }
                }

                // ---- Reproductor activo ----
                Vinyl {
                    visible: popup.hasPlayer
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 168
                    Layout.preferredHeight: 168
                    size: 168
                    source: MprisService.effectiveArtUrl
                    // Solo gira mientras el popup está visible: oculta no
                    // consume frames de animación.
                    playing: MprisService.isPlaying && popup.shown
                    showTonearm: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    visible: popup.hasPlayer

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: MprisService.activeTrack.title
                        elide: Text.ElideRight
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontLarge
                        font.weight: Font.Bold
                        color: AppTheme.fg
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: [MprisService.activeTrack.artist,
                               MprisService.activeTrack.album]
                              .filter(s => s && s.length > 0)
                              .join(" • ")
                        elide: Text.ElideRight
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontSmall
                        color: AppTheme.textSecondary
                    }
                }

                MusicSeekBar {
                    Layout.fillWidth: true
                    visible: popup.hasPlayer
                    position: MprisService.position
                    length: MprisService.length
                    seekable: MprisService.canSeek
                        && MprisService.positionSupported
                        && MprisService.length > 0
                    onSeekRequested: (secs) => MprisService.seekTo(secs)
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase
                    visible: popup.hasPlayer

                    Text {
                        text: MprisService.positionLabel
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontTiny
                        color: AppTheme.textSecondary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: MprisService.lengthLabel
                        visible: MprisService.lengthSupported
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontTiny
                        color: AppTheme.textSecondary
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: AppTheme.paddingSmall
                    Layout.bottomMargin: AppTheme.paddingSmall
                    spacing: 18
                    visible: popup.hasPlayer

                    MusicButton {
                        size: 32
                        glyph: "󰒮"
                        enabled: MprisService.canGoPrevious
                        onClicked: MprisService.previous()
                    }

                    MusicButton {
                        size: 48
                        glyph: MprisService.isPlaying ? "󰏤" : "󰐊"
                        emphasized: true
                        enabled: MprisService.canTogglePlaying
                        onClicked: MprisService.togglePlaying()
                    }

                    MusicButton {
                        size: 32
                        glyph: "󰒭"
                        enabled: MprisService.canGoNext
                        onClicked: MprisService.next()
                    }
                }

                // ---- Estado vacío ----
                Item {
                    visible: !popup.hasPlayer
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Column {
                        anchors.centerIn: parent
                        spacing: AppTheme.paddingBase
                        width: Math.min(parent.width, 250)

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 76
                            height: 76
                            radius: 38
                            color: Qt.alpha(AppTheme.musicAccent, 0.12)
                            border.width: 1
                            border.color: Qt.alpha(AppTheme.musicAccent, 0.28)

                            Text {
                                anchors.centerIn: parent
                                text: "󰎆"
                                font.family: AppTheme.fontMono
                                font.pixelSize: 34
                                color: AppTheme.musicAccent
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Nada reproduciéndose"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: "Abre Aeri (ytm-rs) y aparecerá aquí."
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            implicitWidth: openRow.implicitWidth + AppTheme.paddingBase * 3
                            implicitHeight: 32
                            radius: 16
                            color: openHover.containsMouse
                                ? Qt.lighter(AppTheme.musicAccent, 1.12)
                                : AppTheme.musicAccent

                            Behavior on color { ColorAnimation { duration: 120 } }

                            Row {
                                id: openRow
                                anchors.centerIn: parent
                                spacing: AppTheme.paddingSmall

                                Text {
                                    text: "󰏌"
                                    font.family: AppTheme.fontMono
                                    font.pixelSize: 15
                                    color: AppTheme.bg
                                }

                                Text {
                                    text: "Abrir Aeri (ytm-rs)"
                                    font.family: AppTheme.fontLayout
                                    font.pixelSize: AppTheme.fontSmall
                                    font.weight: Font.Bold
                                    color: AppTheme.bg
                                }
                            }

                            MouseArea {
                                id: openHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MprisService.openYouTubeMusic()
                            }
                        }
                    }
                }

                Item {
                    visible: popup.hasPlayer
                    Layout.fillHeight: true
                }
            }

            // Divisor vertical entre columnas.
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                color: Qt.alpha(AppTheme.fg, 0.08)
            }

            // ═══════════════════ COLUMNA DERECHA: SISTEMA ════════════════
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: AppTheme.paddingBase

                // ================= BRILLO =================
                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    Text {
                        Layout.preferredWidth: 26
                        text: BrightnessService.screenGlyph()
                        font.family: AppTheme.fontMono
                        font.pixelSize: 24
                        color: AppTheme.color3
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: "Brillo"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Pantalla"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }
                    }

                    HubStepButton {
                        glyph: "−"
                        tooltip: "Bajar brillo"
                        tint: AppTheme.color3
                        onTriggered: BrightnessService.decreaseScreen()
                    }

                    Text {
                        Layout.preferredWidth: 46
                        horizontalAlignment: Text.AlignRight
                        text: BrightnessService.screenPercent + "%"
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontLarge
                        font.weight: Font.Bold
                        color: AppTheme.color3
                    }

                    HubStepButton {
                        glyph: "+"
                        tooltip: "Subir brillo"
                        tint: AppTheme.color3
                        onTriggered: BrightnessService.increaseScreen()
                    }

                    HubIconButton {
                        glyph: "󰌌"
                        tooltip: "Abrir Teclado"
                        tint: AppTheme.accent
                        onClicked: ControlState.openKeyboard()
                    }
                }

                VolumeSliderBar {
                    id: brightnessSlider
                    Layout.fillWidth: true
                    from: 0
                    to: 1
                    value: BrightnessService.screenBrightness
                    enabled: BrightnessService.screenReady
                    fillColor: AppTheme.color3
                    handleColor: AppTheme.color3
                    onMoved: (v) => BrightnessService.setScreen(v)
                }

                HubDivider {}

                // ================= SALIDA / ENTRADA =================
                HubDeviceControl {
                    id: outputDevice
                    glyph: AudioService.nodeGlyph(AudioService.sink) || "󰕾"
                    label: "SALIDA"
                    name: AudioService.sinkName
                    percent: AudioService.volumePercent
                    muted: AudioService.muted
                    isSource: false
                    tint: AppTheme.color6
                    volume: AudioService.volume
                    maxVolume: AudioService.maxVolume
                    ready: AudioService.sinkReady
                    actionTooltip: "Abrir Audio"
                    onMuteRequested: AudioService.toggleMute()
                    onStepRequested: (d) => AudioService.stepVolume(AudioService.sink, d)
                    onVolumeRequested: (v) => AudioService.setVolume(AudioService.sink, v)
                    onActionClicked: ControlState.openAudio()
                }

                HubDivider {}

                HubDeviceControl {
                    id: inputDevice
                    glyph: "󰍬"
                    label: "ENTRADA"
                    name: AudioService.sourceName
                    percent: AudioService.micVolumePercent
                    muted: AudioService.micMuted
                    isSource: true
                    tint: AppTheme.color6
                    volume: AudioService.micVolume
                    maxVolume: AudioService.maxVolume
                    ready: AudioService.sourceReady
                    actionTooltip: "Abrir Audio"
                    onMuteRequested: AudioService.toggleMicMute()
                    onStepRequested: (d) => AudioService.stepVolume(AudioService.source, d)
                    onVolumeRequested: (v) => AudioService.setVolume(AudioService.source, v)
                    onActionClicked: ControlState.openAudio()
                }

                Item { Layout.fillHeight: true }
            }
        }
    }

    // Apertura: fade + escala + slide desde la barra.
    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: card; property: "opacity"; to: 1;    duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { target: card; property: "scale";   to: 1;    duration: 180; easing.type: Easing.OutCubic }
        NumberAnimation { target: card; property: "y";       to: 0;    duration: 180; easing.type: Easing.OutCubic }
    }

    // Cierre: se oculta la ventana recién cuando termina la animación.
    ParallelAnimation {
        id: closeAnim
        NumberAnimation { target: card; property: "opacity"; to: 0;    duration: 140; easing.type: Easing.InCubic }
        NumberAnimation { target: card; property: "scale";   to: 0.95; duration: 140; easing.type: Easing.InCubic }
        NumberAnimation { target: card; property: "y";       to: 6;    duration: 140; easing.type: Easing.InCubic }
        onFinished: popup.shown = false
    }
}
