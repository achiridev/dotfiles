// widgets/control/OverviewSection.qml
// Sección "Overview" del Panel de Control: comportamiento, previews,
// apariencia y chuleta de atajos del overview de workspaces (SUPER+TAB).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.globals
import qs.services

Item {
    id: root

    implicitWidth: 800
    implicitHeight: 700

    function resetDefaults() {
        SettingsService.overviewPreviewsEnabled = true
        SettingsService.overviewPreviewMode = "event"
        SettingsService.overviewShowSpecialWorkspaces = true
        SettingsService.overviewHideEmptyRows = true
        SettingsService.overviewCloseOnFocusLoss = true
        SettingsService.overviewAnimations = true
        SettingsService.overviewShowCornerGears = true
        SettingsService.overviewBlur = true
        SettingsService.overviewBackdrop = true
        SettingsService.overviewBackdropOpacity = 0.35
        SettingsService.overviewPanelOpacity = 0.92
        SettingsService.overviewWorkspaceOpacity = 0.86
    }

    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.vertical.policy: ScrollBar.AsNeeded

        ColumnLayout {
            width: root.width
            spacing: AppTheme.paddingBase

            // ── Cabecera ──
            RowLayout {
                Layout.fillWidth: true
                spacing: AppTheme.paddingBase

                Text {
                    text: String.fromCodePoint(0xf009) + "  Overview"
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontLarge
                    font.bold: true
                    color: AppTheme.fg
                }

                Text {
                    text: "PLACAS CON ENGRANAJES · SUPER + TAB"
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontTiny
                    font.letterSpacing: 1.2
                    color: AppTheme.textTertiary
                }

                Item { Layout.fillWidth: true }

                ActionButton {
                    label: "Restablecer"
                    onActivated: root.resetDefaults()
                }

                ActionButton {
                    label: "Abrir Overview"
                    accent: true
                    onActivated: {
                        ControlState.closePanel()
                        OverviewService.open()
                    }
                }
            }

            // ── Comportamiento ──
            Card {
                Text {
                    text: "COMPORTAMIENTO"
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontSmall
                    font.bold: true
                    font.letterSpacing: 1.5
                    color: AppTheme.textSecondary
                }
                SettingToggle {
                    label: "Mostrar previews de ventanas"
                    hint: "Captura las ventanas del monitor en cada workspace"
                    settingKey: "overviewPreviewsEnabled"
                }
                SettingToggle {
                    label: "Special workspaces"
                    hint: "Franja de mini-engranajes para scratchpads y specials"
                    settingKey: "overviewShowSpecialWorkspaces"
                }
                SettingToggle {
                    label: "Ocultar filas vacías"
                    hint: "Colapsa las filas sin ventanas; la selección las vuelve a mostrar"
                    settingKey: "overviewHideEmptyRows"
                }
                SettingToggle {
                    label: "Cerrar al perder el foco"
                    hint: "Cierra el overview al cambiar de monitor o ventana (nunca durante un drag)"
                    settingKey: "overviewCloseOnFocusLoss"
                }
                SettingToggle {
                    label: "Animaciones"
                    hint: "Apertura, selección y engranajes"
                    settingKey: "overviewAnimations"
                }
                SettingToggle {
                    label: "Engranajes decorativos"
                    hint: "Marca de agua central y cuatro engranajes en las esquinas"
                    settingKey: "overviewShowCornerGears"
                }
            }

            // ── Previews ──
            Card {
                Text {
                    text: "PREVIEWS"
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontSmall
                    font.bold: true
                    font.letterSpacing: 1.5
                    color: AppTheme.textSecondary
                }
                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "«Evento» recaptura solo cuando cambia una ventana (más liviano). "
                        + "«En vivo» mantiene ScreencopyView capturando a vsync mientras el overview está abierto."
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontSmall
                    color: AppTheme.textSecondary
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    ActionButton {
                        label: "Evento (recomendado)"
                        accent: SettingsService.overviewPreviewMode === "event"
                        onActivated: SettingsService.overviewPreviewMode = "event"
                    }
                    ActionButton {
                        label: "En vivo"
                        accent: SettingsService.overviewPreviewMode === "live"
                        onActivated: SettingsService.overviewPreviewMode = "live"
                    }
                }
            }

            // ── Apariencia ──
            Card {
                Text {
                    text: "APARIENCIA"
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontSmall
                    font.bold: true
                    font.letterSpacing: 1.5
                    color: AppTheme.textSecondary
                }
                SettingToggle {
                    label: "Blur de fondo"
                    hint: "Aplica la layerrule overview-blur de Hyprland"
                    settingKey: "overviewBlur"
                }
                SettingToggle {
                    label: "Backdrop oscuro"
                    hint: "Capa negra semitransparente detrás del panel"
                    settingKey: "overviewBackdrop"
                }
                SettingSlider {
                    label: "Opacidad del backdrop"
                    settingKey: "overviewBackdropOpacity"
                    from: 0; to: 1; step: 0.01
                    displayScale: 100; decimals: 0; suffix: "%"
                    available: SettingsService.overviewBackdrop
                }
                SettingSlider {
                    label: "Opacidad del panel"
                    settingKey: "overviewPanelOpacity"
                    from: 0.40; to: 1; step: 0.01
                    displayScale: 100; decimals: 0; suffix: "%"
                }
                SettingSlider {
                    label: "Opacidad de las placas"
                    settingKey: "overviewWorkspaceOpacity"
                    from: 0.30; to: 1; step: 0.01
                    displayScale: 100; decimals: 0; suffix: "%"
                }
            }

            // ── Atajos ──
            Card {
                Text {
                    text: "ATAJOS"
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontSmall
                    font.bold: true
                    font.letterSpacing: 1.5
                    color: AppTheme.textSecondary
                }

                Repeater {
                    model: [
                        { keys: "← ↑ ↓ →  ·  H J K L", action: "Mover la selección entre workspaces" },
                        { keys: "1–9  ·  0", action: "Saltar al workspace de esa posición del grupo" },
                        { keys: "TAB  ·  SHIFT+TAB", action: "Ciclar ventanas del workspace seleccionado" },
                        { keys: "ENTER  ·  ESPACIO", action: "Activar ventana o workspace seleccionado y cerrar" },
                        { keys: "ESC", action: "Quitar selección de ventana o cerrar" },
                        { keys: "PAGEUP  ·  PAGEDOWN", action: "Cambiar de grupo de 10 workspaces" },
                        { keys: "HOME", action: "Volver al workspace activo" },
                        { keys: "RUEDA", action: "Mover la selección en orden de lectura" }
                    ]

                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingBase

                        Text {
                            Layout.preferredWidth: 190
                            text: modelData.keys
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontSmall
                            font.bold: true
                            color: AppTheme.accent
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.action
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                            elide: Text.ElideRight
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Clic: activa y cierra.  Clic medio en ventana: cierra la ventana sin cerrar el overview.  "
                        + "Arrastrar: mueve la ventana a un workspace, special o al engranaje «+» sin cerrar el overview."
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontSmall
                    color: AppTheme.textTertiary
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    // ============================================================
    // COMPONENTES LOCALES (mismo estilo que LockSection)
    // ============================================================
    component Card: Rectangle {
        id: card
        default property alias content: inner.data

        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + AppTheme.paddingBase * 2
        radius: AppTheme.radius
        color: AppTheme.surface
        border.width: 1
        border.color: AppTheme.borderColor

        ColumnLayout {
            id: inner
            anchors.fill: parent
            anchors.margins: AppTheme.paddingBase
            spacing: AppTheme.paddingSmall
        }
    }

    component SettingSlider: ColumnLayout {
        id: sliderRoot

        property string label: ""
        property string settingKey: ""
        property real from: 0
        property real to: 1
        property real step: 0.01
        property real displayScale: 1
        property int decimals: 2
        property string suffix: ""
        property bool available: true

        Layout.fillWidth: true
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: AppTheme.paddingSmall

            Text {
                Layout.fillWidth: true
                text: sliderRoot.label
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontBase
                color: sliderRoot.available ? AppTheme.fg : AppTheme.textTertiary
                elide: Text.ElideRight
            }

            Text {
                text: (Number(SettingsService[sliderRoot.settingKey]) * sliderRoot.displayScale)
                          .toFixed(sliderRoot.decimals) + sliderRoot.suffix
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: sliderRoot.available ? AppTheme.accent : AppTheme.textTertiary
            }
        }

        Slider {
            id: slider
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            enabled: sliderRoot.available
            from: sliderRoot.from
            to: sliderRoot.to
            stepSize: sliderRoot.step

            Binding {
                target: slider
                property: "value"
                value: Number(SettingsService[sliderRoot.settingKey])
                when: !slider.pressed
                restoreMode: Binding.RestoreBindingOrValue
            }

            onMoved: SettingsService[sliderRoot.settingKey] = value

            background: Rectangle {
                x: slider.leftPadding
                y: slider.topPadding + slider.availableHeight / 2 - height / 2
                width: slider.availableWidth
                height: 4
                radius: 2
                color: Qt.alpha(AppTheme.fg, 0.10)

                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: 2
                    color: slider.enabled ? AppTheme.accent : AppTheme.textTertiary
                }
            }

            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: slider.topPadding + slider.availableHeight / 2 - height / 2
                width: 15
                height: 15
                radius: width / 2
                color: slider.enabled ? AppTheme.accent : AppTheme.textTertiary
                border.width: 1
                border.color: Qt.alpha(AppTheme.bg, 0.85)
            }
        }
    }

    component SettingToggle: RowLayout {
        id: toggleRoot

        property string label: ""
        property string hint: ""
        property string settingKey: ""

        readonly property bool value: SettingsService[toggleRoot.settingKey] === true

        Layout.fillWidth: true
        spacing: AppTheme.paddingBase

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 1

            Text {
                Layout.fillWidth: true
                text: toggleRoot.label
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontBase
                color: AppTheme.fg
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: toggleRoot.hint
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                color: AppTheme.textSecondary
                elide: Text.ElideRight
            }
        }

        Rectangle {
            Layout.preferredWidth: 46
            Layout.preferredHeight: 25
            radius: height / 2
            color: toggleRoot.value ? Qt.alpha(AppTheme.accent, 0.24) : Qt.alpha(AppTheme.fg, 0.06)
            border.width: 1
            border.color: toggleRoot.value ? Qt.alpha(AppTheme.accent, 0.65) : AppTheme.borderColor

            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }

            Rectangle {
                width: 17
                height: 17
                radius: width / 2
                y: 4
                x: toggleRoot.value ? parent.width - width - 4 : 4
                color: toggleRoot.value ? AppTheme.accent : AppTheme.textTertiary

                Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 140 } }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: SettingsService[toggleRoot.settingKey] = !toggleRoot.value
            }
        }
    }

    component ActionButton: Rectangle {
        id: btn

        property string label: ""
        property bool accent: false
        signal activated()

        implicitWidth: labelText.implicitWidth + 22
        implicitHeight: 30
        radius: AppTheme.radiusSmall
        color: accent
            ? Qt.alpha(AppTheme.accent, mouse.containsMouse ? 0.28 : 0.18)
            : Qt.alpha(AppTheme.fg, mouse.containsMouse ? 0.10 : 0.04)
        border.width: 1
        border.color: accent ? Qt.alpha(AppTheme.accent, 0.65) : Qt.alpha(AppTheme.fg, 0.12)

        Behavior on color { ColorAnimation { duration: 130 } }

        Text {
            id: labelText
            anchors.centerIn: parent
            text: btn.label
            font.family: AppTheme.fontLayout
            font.pixelSize: AppTheme.fontSmall
            font.bold: btn.accent
            color: btn.accent ? AppTheme.accent : AppTheme.textSecondary
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.activated()
        }
    }
}
