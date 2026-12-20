// widgets/control/AudioSection.qml
// Sección "Audio" del Panel de Control.
// - Tarjetas maestras de Salida y Entrada con dial de engranaje.
// - Listas de dispositivos y mezclador de aplicaciones.
// Reutiliza los componentes del popup de volumen (DeviceEntry, MixerEntry…).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

import qs.globals
import qs.services
import qs.widgets.volume

Item {
    id: root

    readonly property int sectionHeight: 760

    property int tab: 0 // 0 = salidas, 1 = entradas, 2 = apps

    // ── Componentes internos ─────────────────────────────────────────────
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
            spacing: AppTheme.paddingSmall
        }
    }

    component RoundStep: Rectangle {
        id: step
        property string glyph: ""
        property bool active: true
        signal clicked()

        implicitWidth: 34
        implicitHeight: 34
        radius: 17
        opacity: step.active ? 1 : 0.35
        color: stepHover.containsMouse && step.active ? AppTheme.surface : Qt.alpha(AppTheme.fg, 0.04)
        border.width: 1
        border.color: Qt.alpha(AppTheme.fg, 0.12)

        Behavior on color { ColorAnimation { duration: 120 } }

        Text {
            anchors.centerIn: parent
            text: step.glyph
            font.family: AppTheme.fontLayout
            font.pixelSize: 20
            font.weight: Font.Bold
            color: step.active ? AppTheme.fg : AppTheme.textTertiary
        }

        MouseArea {
            id: stepHover
            anchors.fill: parent
            enabled: step.active
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: step.clicked()
        }
    }

    // Tarjeta maestra para el sink o el source por defecto.
    component MasterCard: Rectangle {
        id: card
        property bool isSource: false

        readonly property var node: card.isSource ? AudioService.source : AudioService.sink
        readonly property real volume: card.isSource ? AudioService.micVolume : AudioService.volume
        readonly property bool muted: card.isSource ? AudioService.micMuted : AudioService.muted
        readonly property int percent: card.isSource ? AudioService.micVolumePercent : AudioService.volumePercent
        readonly property string name: card.isSource ? AudioService.sourceName : AudioService.sinkName
        readonly property bool ready: card.isSource ? AudioService.sourceReady : AudioService.sinkReady
        readonly property color tint: card.isSource ? AppTheme.color6 : AppTheme.accent
        readonly property string title: card.isSource ? "ENTRADA" : "SALIDA"
        readonly property string glyph: card.isSource
            ? "󰍬"
            : AudioService.nodeGlyph(AudioService.sink) || "󰕾"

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
            spacing: AppTheme.paddingSmall

            RowLayout {
                Layout.fillWidth: true
                spacing: AppTheme.paddingBase

                Rectangle {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    radius: AppTheme.radiusSmall
                    color: Qt.alpha(card.tint, 0.14)
                    border.width: 1
                    border.color: Qt.alpha(card.tint, 0.3)

                    Text {
                        anchors.centerIn: parent
                        text: card.glyph
                        font.family: AppTheme.fontMono
                        font.pixelSize: 22
                        color: card.tint
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: card.title
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontTiny
                        font.weight: Font.Bold
                        font.letterSpacing: 1.4
                        color: AppTheme.textTertiary
                    }

                    Text {
                        Layout.fillWidth: true
                        text: card.name.length > 0 ? card.name : "Sin dispositivo"
                        elide: Text.ElideRight
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontBase
                        font.weight: Font.Bold
                        color: AppTheme.fg
                    }
                }

                Text {
                    text: card.percent + "%"
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontLarge
                    font.weight: Font.Bold
                    color: card.muted ? AppTheme.critical : card.tint
                }

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 17
                    border.width: 1
                    border.color: Qt.alpha(AppTheme.fg, 0.15)
                    color: muteHover.containsMouse ? AppTheme.surface : "transparent"

                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: card.muted ? "󰝟" : (card.isSource ? "󰍬" : "󰕾")
                        font.family: AppTheme.fontMono
                        font.pixelSize: 18
                        color: card.muted ? AppTheme.critical : AppTheme.success
                    }

                    MouseArea {
                        id: muteHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AudioService.toggleMuted(card.node)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: AppTheme.paddingSmall
                spacing: AppTheme.paddingLarge

                RoundStep {
                    Layout.alignment: Qt.AlignVCenter
                    glyph: "−"
                    active: card.ready
                    onClicked: AudioService.stepVolume(card.node, -0.05)
                }

                GearDial {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: dialSize
                    Layout.preferredHeight: dialSize
                    dialSize: 132
                    from: 0
                    to: AudioService.maxVolume
                    value: card.volume
                    enabled: card.ready
                    accentColor: card.tint
                }

                RoundStep {
                    Layout.alignment: Qt.AlignVCenter
                    glyph: "+"
                    active: card.ready
                    onClicked: AudioService.stepVolume(card.node, 0.05)
                }
            }

            VolumeSliderBar {
                Layout.fillWidth: true
                from: 0
                to: AudioService.maxVolume
                value: card.volume
                enabled: card.ready
                fillColor: card.muted ? AppTheme.critical : card.tint
                handleColor: card.muted ? AppTheme.critical : card.tint
                onMoved: (v) => AudioService.setVolume(card.node, v)
            }

            Text {
                Layout.fillWidth: true
                visible: card.percent > 100
                text: "Refuerzo activo · " + card.percent + "%"
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontTiny
                color: AppTheme.warning
            }
        }
    }

    // ── Contenido ────────────────────────────────────────────────────────
    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.vertical.policy: ScrollBar.AsNeeded

        ColumnLayout {
            width: root.width
            spacing: AppTheme.paddingBase

            SectionLabel { text: "CONTROL DE AUDIO" }

            RowLayout {
                Layout.fillWidth: true
                spacing: AppTheme.paddingBase

                MasterCard { isSource: false }
                MasterCard { isSource: true }
            }

            Card {
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall

                        Repeater {
                            model: [["Salidas", 0], ["Entradas", 1], ["Apps", 2]]

                            delegate: Rectangle {
                                required property var modelData

                                readonly property bool active: root.tab === modelData[1]

                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                radius: AppTheme.radiusLarge
                                color: active
                                    ? AppTheme.accent
                                    : (tabHover.containsMouse ? AppTheme.surface : "transparent")

                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData[0]
                                    font.family: AppTheme.fontLayout
                                    font.pixelSize: AppTheme.fontBase
                                    font.weight: Font.Bold
                                    color: parent.active ? AppTheme.bg : AppTheme.fg
                                }

                                MouseArea {
                                    id: tabHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.tab = modelData[1]
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Qt.alpha(AppTheme.fg, 0.08)
                    }

                    // Dispositivos de salida / entrada.
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.tab !== 2
                        spacing: AppTheme.paddingBase

                        SectionHeader {
                            text: root.tab === 0 ? "Dispositivos de salida" : "Dispositivos de entrada"
                        }

                        EmptyState {
                            visible: (root.tab === 0 ? AudioService.sinks.length : AudioService.sources.length) === 0
                            text: root.tab === 0 ? "Sin dispositivos de salida" : "Sin dispositivos de entrada"
                        }

                        Repeater {
                            model: root.tab === 0 ? AudioService.sinks : AudioService.sources

                            delegate: DeviceEntry {
                                required property var modelData

                                node: modelData
                                isDefault: root.tab === 0
                                    ? AudioService.sink === modelData
                                    : AudioService.source === modelData
                                onSelectRequested: {
                                    if (root.tab === 0) AudioService.setDefaultSink(modelData)
                                    else AudioService.setDefaultSource(modelData)
                                }
                            }
                        }
                    }

                    // Mezclador de aplicaciones.
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.tab === 2
                        spacing: AppTheme.paddingBase

                        SectionHeader { text: "Reproduciendo" }

                        EmptyState {
                            visible: AudioService.playbackStreams.length === 0
                            text: "Ninguna app reproduciendo audio"
                        }

                        Repeater {
                            model: AudioService.playbackStreams

                            delegate: MixerEntry {
                                required property var modelData
                                node: modelData
                            }
                        }

                        SectionHeader {
                            text: "Grabando"
                            topMargin: AppTheme.paddingBase
                        }

                        EmptyState {
                            visible: AudioService.recordingStreams.length === 0
                            text: "Nada usando el micrófono"
                        }

                        Repeater {
                            model: AudioService.recordingStreams

                            delegate: MixerEntry {
                                required property var modelData
                                node: modelData
                            }
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
