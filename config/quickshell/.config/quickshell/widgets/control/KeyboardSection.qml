// widgets/control/KeyboardSection.qml
// Sección "Teclado" del Panel de Control (Acer RGB).
// Reúne las funciones que antes vivían en el popup de brillo: brillo,
// modos, color RGB, velocidad y zonas. El estado se persiste en
// SettingsService y se sincroniza cuando Wallust recolorea el teclado.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

import qs.globals
import qs.services
import qs.widgets.volume

Item {
    id: root

    readonly property int sectionHeight: 860
    readonly property bool available: BrightnessService.keyboardAvailable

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

    component ActionButton: Rectangle {
        id: btn
        property string text: ""
        property string icon: ""
        property bool highlighted: false
        property bool enabled: true

        signal clicked()

        implicitWidth: btnRow.implicitWidth + AppTheme.paddingBase * 2
        implicitHeight: 30
        radius: AppTheme.radiusSmall
        opacity: btn.enabled ? 1 : 0.4
        color: btn.highlighted
            ? Qt.alpha(AppTheme.accent, 0.18)
            : (btnHover.containsMouse && btn.enabled ? AppTheme.surface : Qt.alpha(AppTheme.fg, 0.04))
        border.width: 1
        border.color: btn.highlighted
            ? Qt.alpha(AppTheme.accent, 0.5)
            : Qt.alpha(AppTheme.fg, 0.10)

        Behavior on color { ColorAnimation { duration: 130 } }
        Behavior on border.color { ColorAnimation { duration: 130 } }

        RowLayout {
            id: btnRow
            anchors.centerIn: parent
            spacing: AppTheme.paddingSmall

            Text {
                visible: btn.icon !== ""
                text: btn.icon
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: btn.highlighted ? AppTheme.accent : AppTheme.textSecondary
            }

            Text {
                text: btn.text
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: btn.highlighted ? AppTheme.accent : AppTheme.fg
            }
        }

        MouseArea {
            id: btnHover
            anchors.fill: parent
            enabled: btn.enabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component ModeButton: Rectangle {
        id: btn
        property int modeIndex: 0
        property string label: ""

        readonly property bool active: BrightnessService.keyboardMode === btn.modeIndex
        readonly property color dotColor: {
            const colors = [
                AppTheme.color5, AppTheme.color10, AppTheme.color9,
                AppTheme.color12, AppTheme.color13, AppTheme.color11
            ]
            return colors[Math.max(0, Math.min(colors.length - 1, btn.modeIndex))]
        }

        Layout.fillWidth: true
        Layout.preferredHeight: 38
        radius: AppTheme.radiusSmall
        color: btn.active
            ? Qt.alpha(AppTheme.accent, 0.18)
            : (modeHover.containsMouse ? AppTheme.surface : Qt.alpha(AppTheme.fg, 0.03))
        border.width: 1
        border.color: btn.active
            ? Qt.alpha(AppTheme.accent, 0.55)
            : Qt.alpha(AppTheme.fg, 0.08)

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            anchors.centerIn: parent
            spacing: AppTheme.paddingSmall

            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: btn.active ? AppTheme.bg : btn.dotColor
            }

            Text {
                text: btn.label
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: btn.active ? AppTheme.bg : AppTheme.fg
            }
        }

        MouseArea {
            id: modeHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: BrightnessService.setKeyboardMode(btn.modeIndex)
        }
    }

    component ZoneButton: Rectangle {
        id: btn
        required property int modelData

        readonly property int zoneIndex: btn.modelData
        readonly property bool active: BrightnessService.keyboardZone === btn.zoneIndex
        readonly property color zoneColor: BrightnessService.keyboardZoneColor(btn.zoneIndex)

        Layout.fillWidth: true
        Layout.preferredHeight: 46
        radius: AppTheme.radiusSmall
        color: btn.active
            ? Qt.rgba(btn.zoneColor.r, btn.zoneColor.g, btn.zoneColor.b, 0.55)
            : (zoneHover.containsMouse
                ? Qt.rgba(btn.zoneColor.r, btn.zoneColor.g, btn.zoneColor.b, 0.30)
                : Qt.rgba(btn.zoneColor.r, btn.zoneColor.g, btn.zoneColor.b, 0.18))
        border.width: btn.active ? 2 : 1
        border.color: btn.active
            ? Qt.lighter(btn.zoneColor, 1.4)
            : Qt.alpha(AppTheme.fg, 0.2)

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Text {
            anchors.centerIn: parent
            text: btn.zoneIndex
            font.family: AppTheme.fontLayout
            font.pixelSize: AppTheme.fontBase
            font.weight: Font.Bold
            color: btn.active ? AppTheme.bg : AppTheme.fg
        }

        MouseArea {
            id: zoneHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: BrightnessService.setKeyboardZone(btn.zoneIndex)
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

            SectionLabel { text: "ILUMINACIÓN DEL TECLADO" }

            Card {
                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase

                    Rectangle {
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        radius: AppTheme.radiusSmall
                        color: Qt.alpha(AppTheme.accent, 0.14)
                        border.width: 1
                        border.color: Qt.alpha(AppTheme.accent, 0.3)

                        Text {
                            anchors.centerIn: parent
                            text: "󰌌"
                            font.family: AppTheme.fontMono
                            font.pixelSize: 24
                            color: AppTheme.accent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: "Teclado RGB"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.available
                                ? (BrightnessService.keyboardMode === 0
                                    ? "Estático · Zona " + BrightnessService.keyboardZone
                                    : BrightnessService.keyboardModeName)
                                : "No detectado"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: root.available ? AppTheme.textSecondary : AppTheme.critical
                        }
                    }

                    Text {
                        visible: root.available
                        text: BrightnessService.keyboardBrightness + "%"
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontLarge
                        font.weight: Font.Bold
                        color: AppTheme.accent
                    }

                    ActionButton {
                        visible: root.available
                        text: "Restablecer"
                        icon: String.fromCodePoint(0xf0e2)
                        onClicked: BrightnessService.resetKeyboard()
                    }
                }
            }

            Card {
                visible: !root.available
                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase

                    Text {
                        text: "󰌌"
                        font.family: AppTheme.fontMono
                        font.pixelSize: 28
                        color: AppTheme.textTertiary
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            text: "Teclado RGB no detectado"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: "Asegúrate de que el módulo Acer esté cargado y exista /dev/acer-gkbbl-0."
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.available
                spacing: AppTheme.paddingBase

                // Brillo
                Card {
                    RowLayout {
                        Layout.fillWidth: true
                        SectionLabel { text: "BRILLO" }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: BrightnessService.keyboardBrightness + "%"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingBase

                        ActionButton {
                            text: "−"
                            onClicked: BrightnessService.decreaseKeyboardBrightness(5)
                        }

                        VolumeSliderBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            value: BrightnessService.keyboardBrightness
                            fillColor: AppTheme.accent
                            handleColor: AppTheme.accent
                            onMoved: (v) => BrightnessService.setKeyboardBrightness(v)
                        }

                        ActionButton {
                            text: "+"
                            onClicked: BrightnessService.increaseKeyboardBrightness(5)
                        }
                    }
                }

                // Modos
                Card {
                    SectionLabel { text: "MODO" }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: AppTheme.paddingSmall
                        rowSpacing: AppTheme.paddingSmall

                        Repeater {
                            model: [
                                ["Estático", 0], ["Respiración", 1], ["Neón", 2],
                                ["Ola", 3], ["Shifting", 4], ["Zoom", 5]
                            ]

                            delegate: ModeButton {
                                required property var modelData
                                modeIndex: modelData[1]
                                label: modelData[0]
                            }
                        }
                    }
                }

                // Color
                Card {
                    opacity: (BrightnessService.keyboardMode === 2 || BrightnessService.keyboardMode === 3) ? 0.45 : 1
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    RowLayout {
                        Layout.fillWidth: true
                        SectionLabel { text: "COLOR" }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "R " + BrightnessService.keyboardRed
                                + " · G " + BrightnessService.keyboardGreen
                                + " · B " + BrightnessService.keyboardBlue
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontTiny
                            color: AppTheme.textTertiary
                        }
                        Rectangle {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            radius: AppTheme.radius
                            color: Qt.rgba(
                                BrightnessService.keyboardRed / 255,
                                BrightnessService.keyboardGreen / 255,
                                BrightnessService.keyboardBlue / 255)
                            border.width: 1
                            border.color: Qt.alpha(AppTheme.fg, 0.25)
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingBase

                        Text {
                            Layout.preferredWidth: 12
                            text: "R"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.color9
                        }

                        VolumeSliderBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 255
                            value: BrightnessService.keyboardRed
                            fillColor: AppTheme.color9
                            handleColor: AppTheme.color9
                            onMoved: (v) => BrightnessService.setKeyboardColor(v, BrightnessService.keyboardGreen, BrightnessService.keyboardBlue)
                        }

                        Text {
                            Layout.preferredWidth: 30
                            horizontalAlignment: Text.AlignRight
                            text: BrightnessService.keyboardRed
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.textSecondary
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingBase

                        Text {
                            Layout.preferredWidth: 12
                            text: "G"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.color10
                        }

                        VolumeSliderBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 255
                            value: BrightnessService.keyboardGreen
                            fillColor: AppTheme.color10
                            handleColor: AppTheme.color10
                            onMoved: (v) => BrightnessService.setKeyboardColor(BrightnessService.keyboardRed, v, BrightnessService.keyboardBlue)
                        }

                        Text {
                            Layout.preferredWidth: 30
                            horizontalAlignment: Text.AlignRight
                            text: BrightnessService.keyboardGreen
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.textSecondary
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingBase

                        Text {
                            Layout.preferredWidth: 12
                            text: "B"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.color12
                        }

                        VolumeSliderBar {
                            Layout.fillWidth: true
                            from: 0
                            to: 255
                            value: BrightnessService.keyboardBlue
                            fillColor: AppTheme.color12
                            handleColor: AppTheme.color12
                            onMoved: (v) => BrightnessService.setKeyboardColor(BrightnessService.keyboardRed, BrightnessService.keyboardGreen, v)
                        }

                        Text {
                            Layout.preferredWidth: 30
                            horizontalAlignment: Text.AlignRight
                            text: BrightnessService.keyboardBlue
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.textSecondary
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingBase

                        Repeater {
                            model: [
                                AppTheme.accent, AppTheme.color9, AppTheme.color10,
                                AppTheme.color11, AppTheme.color12, AppTheme.color13,
                                AppTheme.color14, AppTheme.color7
                            ]

                            delegate: Rectangle {
                                required property var modelData

                                readonly property color swColor: modelData

                                width: 22
                                height: 22
                                radius: 11
                                color: swColor
                                border.width: 1
                                border.color: AppTheme.borderColor
                                scale: swHover.containsMouse ? 1.2 : 1.0

                                Behavior on scale { NumberAnimation { duration: 120 } }

                                MouseArea {
                                    id: swHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: BrightnessService.setKeyboardColor(
                                        swColor.r * 255, swColor.g * 255, swColor.b * 255)
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: "En modo Estático el color se guarda en la zona activa."
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontTiny
                        color: AppTheme.textTertiary
                    }
                }

                // Velocidad
                Card {
                    visible: BrightnessService.keyboardMode !== 0

                    RowLayout {
                        Layout.fillWidth: true
                        SectionLabel { text: "VELOCIDAD" }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: BrightnessService.keyboardSpeed
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }
                    }

                    VolumeSliderBar {
                        Layout.fillWidth: true
                        from: 0
                        to: 9
                        value: BrightnessService.keyboardSpeed
                        fillColor: AppTheme.accent
                        handleColor: AppTheme.accent
                        onMoved: (v) => BrightnessService.setKeyboardSpeed(v)
                    }
                }

                // Zonas (solo estático)
                Card {
                    visible: BrightnessService.keyboardMode === 0

                    RowLayout {
                        Layout.fillWidth: true
                        SectionLabel { text: "ZONAS" }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Zona " + BrightnessService.keyboardZone
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            font.weight: Font.Bold
                            color: AppTheme.accent
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall

                        Repeater {
                            model: [1, 2, 3, 4]
                            delegate: ZoneButton {}
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: AppTheme.paddingSmall
                        spacing: AppTheme.paddingSmall

                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: "Cada zona conserva su color."
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontTiny
                            color: AppTheme.textTertiary
                        }

                        ActionButton {
                            text: "Paleta del sistema"
                            icon: String.fromCodePoint(0xf1fc)
                            onClicked: BrightnessService.applySystemPaletteToZones()
                        }

                        ActionButton {
                            text: "Aplicar a todo"
                            icon: String.fromCodePoint(0xf0c9)
                            highlighted: true
                            onClicked: BrightnessService.applyKeyboardAllZones()
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
