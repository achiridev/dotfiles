// widgets/control/LockSection.qml
// Sección "Bloqueo" del Panel de Control: preview en vivo + ajustes de la
// bóveda mecánica. El preview NO bloquea la sesión: usa un contexto de prueba
// local y los mismos componentes visuales del lock real.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.globals
import qs.services
import qs.widgets.lock

Item {
    id: root

    implicitWidth: 800
    implicitHeight: 700

    // ============================================================
    // CONTEXTO DE PRUEBA DEL PREVIEW
    // ============================================================
    QtObject {
        id: demo
        property string stage: "dormant"
        property string password: ""
        property int typedCount: 0
        property int errorPulse: 0
        property string message: ""
        property int attempts: 0
        property bool secure: true
        property bool locked: true
    }

    Timer {
        id: demoErrorTimer
        interval: 1150
        repeat: false
        onTriggered: {
            if (demo.stage === "error")
                demo.stage = "armed"
        }
    }

    Timer {
        id: demoOpenTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (demo.stage === "opening") {
                demo.stage = "dormant"
                demo.password = ""
                demo.typedCount = 0
                demoField.text = ""
            }
        }
    }

    Timer {
        id: lockNowTimer
        interval: 230
        repeat: false
        onTriggered: LockService.lock()
    }

    // Regenerar el fondo del preview solo cuando cambian blur/dim (debounce).
    Timer {
        id: bgTimer
        interval: 420
        repeat: false
        onTriggered: LockService.refreshBackground(1920, 1080, false)
    }

    Connections {
        target: SettingsService
        function onLockBlurChanged() { bgTimer.restart() }
        function onLockDimChanged() { bgTimer.restart() }
    }

    Component.onCompleted: LockService.refreshBackground(1920, 1080, false)

    function resetDemo() {
        demoErrorTimer.stop()
        demoOpenTimer.stop()
        demo.stage = "dormant"
        demo.password = ""
        demo.typedCount = 0
        demo.message = ""
        demo.attempts = 0
        demoField.text = ""
    }

    function resetDefaults() {
        SettingsService.lockBlur = 0.55
        SettingsService.lockDim = 0.45
        SettingsService.lockVignette = 0.55
        SettingsService.lockVaultScale = 1.0
        SettingsService.lockGearSpeed = 1.0
        SettingsService.lockGlow = 0.7
        SettingsService.lockUseWallust = false
        SettingsService.lockShowClock = true
        SettingsService.lockShowDate = true
        SettingsService.lockShowSystem = true
        SettingsService.lockSoundEnabled = false
        SettingsService.lockSoundVolume = 0.35
        SettingsService.lockCornerGears = true
    }

    // ============================================================
    // UI
    // ============================================================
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
                    text: String.fromCodePoint(0xf023) + "  Bloqueo"
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontLarge
                    font.bold: true
                    color: AppTheme.fg
                }

                Text {
                    text: "BÓVEDA MECÁNICA · QUICKSHELL"
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontTiny
                    font.letterSpacing: 1.2
                    color: AppTheme.textTertiary
                }

                Item { Layout.fillWidth: true }

                ActionButton {
                    label: "Bloquear ahora"
                    accent: true
                    onActivated: {
                        ControlState.closePanel()
                        lockNowTimer.restart()
                    }
                }
            }

            // ── Preview ──
            Card {
                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    Text {
                        text: "PREVIEW EN VIVO"
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontSmall
                        font.bold: true
                        font.letterSpacing: 1.5
                        color: AppTheme.textSecondary
                    }

                    Item { Layout.fillWidth: true }

                    ActionButton { label: "Armar"; onActivated: { resetDemo(); demo.stage = "armed" } }
                    ActionButton {
                        label: "Error"
                        onActivated: {
                            resetDemo()
                            demo.stage = "error"
                            demo.message = "Contraseña incorrecta"
                            demo.attempts = 2
                            demo.errorPulse += 1
                            demoErrorTimer.restart()
                        }
                    }
                    ActionButton {
                        label: "Apertura"
                        onActivated: {
                            resetDemo()
                            demo.stage = "opening"
                            demoOpenTimer.restart()
                        }
                    }
                    ActionButton { label: "Reiniciar"; onActivated: resetDemo() }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 350
                    radius: AppTheme.radiusSmall
                    color: LockStyle.black
                    border.width: 1
                    border.color: Qt.alpha(LockStyle.steelEdge, 0.35)
                    clip: true

                    LockScreen {
                        anchors.fill: parent
                        ctx: demo
                        preview: true
                        interactive: false
                        backgroundPath: LockService.backgroundPath
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    Text {
                        text: String.fromCodePoint(0xf084) // llave
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontBase
                        color: AppTheme.textTertiary
                    }

                    TextField {
                        id: demoField
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        enabled: demo.stage === "armed"
                        placeholderText: enabled
                            ? "Escribe una contraseña de prueba (no se autentica)"
                            : "Pulsa «Armar» para probar la entrada"
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontSmall
                        color: AppTheme.fg
                        placeholderTextColor: AppTheme.textTertiary
                        selectionColor: Qt.alpha(AppTheme.accent, 0.4)
                        background: Rectangle {
                            radius: AppTheme.radiusSmall
                            color: Qt.alpha(LockStyle.black, 0.55)
                            border.width: 1
                            border.color: demoField.activeFocus
                                ? Qt.alpha(AppTheme.accent, 0.6)
                                : Qt.alpha(LockStyle.steelEdge, 0.25)
                        }
                        onTextChanged: {
                            demo.password = text
                            demo.typedCount = text.length
                        }
                    }
                }
            }

            // ── Fondo ──
            Card {
                SettingSlider {
                    label: "Desenfoque"
                    settingKey: "lockBlur"
                    from: 0; to: 1; step: 0.01
                    displayScale: 100; decimals: 0; suffix: "%"
                }
                SettingSlider {
                    label: "Oscurecido"
                    settingKey: "lockDim"
                    from: 0; to: 1; step: 0.01
                    displayScale: 100; decimals: 0; suffix: "%"
                }
                SettingSlider {
                    label: "Viñeta"
                    settingKey: "lockVignette"
                    from: 0; to: 1; step: 0.01
                    displayScale: 100; decimals: 0; suffix: "%"
                }
            }

            // ── Bóveda ──
            Card {
                SettingSlider {
                    label: "Escala de la bóveda"
                    settingKey: "lockVaultScale"
                    from: 0.70; to: 1.20; step: 0.01
                    decimals: 2; suffix: "×"
                }
                SettingSlider {
                    label: "Velocidad de engranajes"
                    settingKey: "lockGearSpeed"
                    from: 0.20; to: 2.50; step: 0.05
                    decimals: 2; suffix: "×"
                }
                SettingSlider {
                    label: "Intensidad de luz"
                    settingKey: "lockGlow"
                    from: 0; to: 1; step: 0.01
                    displayScale: 100; decimals: 0; suffix: "%"
                }
                SettingToggle {
                    label: "Paleta Wallust"
                    hint: "Hereda rojo/morado del wallpaper en vez de la paleta industrial fija"
                    settingKey: "lockUseWallust"
                }
                SettingToggle {
                    label: "Engranajes de esquina"
                    hint: "Cuatro engranajes decorativos en las esquinas de la pantalla"
                    settingKey: "lockCornerGears"
                }
            }

            // ── Información ──
            Card {
                SettingToggle {
                    label: "Reloj"
                    hint: "Hora grande en la parte superior"
                    settingKey: "lockShowClock"
                }
                SettingToggle {
                    label: "Fecha"
                    hint: "Fecha completa bajo el reloj"
                    settingKey: "lockShowDate"
                }
                SettingToggle {
                    label: "Estado del sistema"
                    hint: "Batería, CPU, RAM y estado del bloqueo"
                    settingKey: "lockShowSystem"
                }
            }

            // ── Sonido ──
            Card {
                SettingToggle {
                    label: "Sonidos mecánicos"
                    hint: "Armado, teclas, error y apertura"
                    settingKey: "lockSoundEnabled"
                }
                SettingSlider {
                    label: "Volumen"
                    settingKey: "lockSoundVolume"
                    from: 0; to: 1; step: 0.01
                    displayScale: 100; decimals: 0; suffix: "%"
                    available: SettingsService.lockSoundEnabled
                }
            }

            // ── Pie ──
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: footerCol.implicitHeight + AppTheme.paddingBase * 2
                radius: AppTheme.radius
                color: AppTheme.surface
                border.width: 1
                border.color: AppTheme.borderColor

                ColumnLayout {
                    id: footerCol
                    anchors.fill: parent
                    anchors.margins: AppTheme.paddingBase
                    spacing: AppTheme.paddingSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingBase

                        Text {
                            text: String.fromCodePoint(0xf132) // escudo
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontBase
                            color: AppTheme.accent
                        }

                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: "El desbloqueo solo se hace por PAM (stack login). No existe unlock por IPC. "
                                + "Si Quickshell no confirma el bloqueo en 4,5 s, se lanza hyprlock como respaldo. "
                                + "Atajo: SUPER + L."
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }
                    }

                    ActionButton {
                        label: "Restablecer valores"
                        onActivated: root.resetDefaults()
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    // ============================================================
    // COMPONENTES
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
