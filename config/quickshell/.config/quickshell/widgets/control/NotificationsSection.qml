// widgets/control/NotificationsSection.qml
// Sección "Notificaciones" del Panel de Control.
// Organizada en tarjetas coherentes con el resto del panel: estado, comportamiento,
// historial y atajos. Todo el contenido vive dentro de un ScrollView para no
// recortarse nunca en el alto fijo del panel.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell

import qs.globals
import qs.services

Item {
    id: root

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

    component Divider: Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Qt.alpha(AppTheme.fg, 0.07)
    }

    component ToggleSwitch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled()

        Layout.preferredWidth: 46
        Layout.preferredHeight: 24
        radius: height / 2
        color: sw.checked ? Qt.alpha(AppTheme.accent, 0.85) : Qt.alpha(AppTheme.fg, 0.12)
        border.width: 1
        border.color: sw.checked ? Qt.alpha(AppTheme.accent, 1.0) : Qt.alpha(AppTheme.fg, 0.2)

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Rectangle {
            y: (parent.height - height) / 2
            x: sw.checked ? parent.width - width - 3 : 3
            width: 18
            height: 18
            radius: height / 2
            color: sw.checked ? "#ffffff" : AppTheme.textSecondary

            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.toggled()
        }
    }

    component ActionButton: Rectangle {
        id: btn
        property string label: ""
        property string icon: ""
        property bool destructive: false
        property bool hovered: false
        property bool enabled: true
        signal clicked()

        implicitWidth: btnRow.implicitWidth + AppTheme.paddingBase * 2
        implicitHeight: 30
        radius: AppTheme.radiusSmall
        opacity: btn.enabled ? 1 : 0.45
        color: destructive
            ? Qt.alpha(AppTheme.critical, btn.hovered && btn.enabled ? 0.22 : 0.12)
            : (btn.hovered && btn.enabled ? AppTheme.surface : Qt.alpha(AppTheme.fg, 0.04))
        border.width: 1
        border.color: destructive
            ? Qt.alpha(AppTheme.critical, btn.enabled ? 0.55 : 0.25)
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
                color: btn.destructive ? AppTheme.critical : AppTheme.textSecondary
            }

            Text {
                text: btn.label
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: btn.destructive ? AppTheme.critical : AppTheme.fg
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: btn.enabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: btn.hovered = true
            onExited: btn.hovered = false
            onClicked: btn.clicked()
        }
    }

    component NumberStepper: Rectangle {
        id: stepper
        property int value: 0
        property int from: 0
        property int to: 100
        property int stepSize: 1
        signal edited(int newValue)

        Layout.preferredWidth: 112
        Layout.preferredHeight: 30
        radius: AppTheme.radiusSmall
        color: Qt.alpha(AppTheme.fg, 0.04)
        border.width: 1
        border.color: Qt.alpha(AppTheme.fg, 0.12)

        function step(delta) {
            var next = Math.max(stepper.from, Math.min(stepper.to, stepper.value + delta))
            if (next !== stepper.value) stepper.edited(next)
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 2
            spacing: 0

            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 26
                radius: AppTheme.radiusSmall
                opacity: stepper.value > stepper.from ? 1 : 0.3
                color: minusMa.containsMouse && stepper.value > stepper.from
                    ? Qt.alpha(AppTheme.fg, 0.10) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "−"
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontBase
                    font.weight: Font.Bold
                    color: AppTheme.textSecondary
                }

                MouseArea {
                    id: minusMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: stepper.step(-stepper.stepSize)
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: stepper.value
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: AppTheme.fg
            }

            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 26
                radius: AppTheme.radiusSmall
                opacity: stepper.value < stepper.to ? 1 : 0.3
                color: plusMa.containsMouse && stepper.value < stepper.to
                    ? Qt.alpha(AppTheme.fg, 0.10) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontBase
                    font.weight: Font.Bold
                    color: AppTheme.textSecondary
                }

                MouseArea {
                    id: plusMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: stepper.step(stepper.stepSize)
                }
            }
        }
    }

    component StatCard: Rectangle {
        property string label: ""
        property string value: ""
        property string icon: ""

        Layout.fillWidth: true
        Layout.preferredHeight: 58
        radius: AppTheme.radiusSmall
        color: Qt.alpha(AppTheme.fg, 0.03)
        border.width: 1
        border.color: Qt.alpha(AppTheme.fg, 0.05)

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 1

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: AppTheme.paddingSmall

                Text {
                    text: icon
                    font.family: AppTheme.fontMono
                    font.pixelSize: AppTheme.fontTiny
                    color: AppTheme.textTertiary
                }

                Text {
                    text: value
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontBase
                    font.weight: Font.Bold
                    color: AppTheme.fg
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: label
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontTiny
                color: AppTheme.textTertiary
            }
        }
    }

    component InfoRow: RowLayout {
        property string icon: ""
        property string title: ""
        property string subtitle: ""
        property color iconColor: AppTheme.textSecondary

        Layout.fillWidth: true
        spacing: AppTheme.paddingBase

        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: AppTheme.radiusSmall
            color: Qt.alpha(iconColor, 0.12)

            Text {
                anchors.centerIn: parent
                text: parent.parent.icon
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontBase
                color: parent.parent.iconColor
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 1

            Text {
                Layout.fillWidth: true
                text: parent.parent.title
                elide: Text.ElideRight
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontBase
                font.weight: Font.Bold
                color: AppTheme.fg
            }

            Text {
                Layout.fillWidth: true
                text: parent.parent.subtitle
                elide: Text.ElideRight
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                color: AppTheme.textSecondary
            }
        }
    }

    component KeybindRow: RowLayout {
        property string keyText: ""
        property string actionText: ""

        Layout.fillWidth: true
        spacing: AppTheme.paddingBase

        Text {
            Layout.preferredWidth: 190
            Layout.maximumWidth: 190
            text: parent.keyText
            elide: Text.ElideRight
            font.family: AppTheme.fontMono
            font.pixelSize: AppTheme.fontSmall
            color: AppTheme.textSecondary
        }

        Text {
            Layout.fillWidth: true
            text: parent.actionText
            elide: Text.ElideRight
            font.family: AppTheme.fontLayout
            font.pixelSize: AppTheme.fontSmall
            color: AppTheme.textTertiary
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

            // ── Estado ──
            Card {
                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: AppTheme.radiusSmall
                        color: Qt.alpha(
                            ControlState.notificationsEnabled ? AppTheme.accent : AppTheme.textTertiary,
                            0.12
                        )

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf0f3)
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontBase
                            color: ControlState.notificationsEnabled ? AppTheme.accent : AppTheme.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Notificaciones activas"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Mostrar toasts emergentes y mantener historial"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }
                    }

                    ToggleSwitch {
                        checked: ControlState.notificationsEnabled
                        onToggled: ControlState.notificationsEnabled = !ControlState.notificationsEnabled
                    }
                }

                Divider {}

                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: AppTheme.radiusSmall
                        color: Qt.alpha(
                            NotificationsService.dndEnabled ? AppTheme.critical : AppTheme.textSecondary,
                            0.12
                        )

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf1f6)
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontBase
                            color: NotificationsService.dndEnabled ? AppTheme.critical : AppTheme.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "No molestar"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            text: NotificationsService.dndEnabled
                                ? "Silencia notificaciones (excepto críticas)"
                                : "Recibir todas las notificaciones"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }
                    }

                    ToggleSwitch {
                        checked: NotificationsService.dndEnabled
                        onToggled: NotificationsService.setDND(!NotificationsService.dndEnabled)
                    }
                }
            }

            // ── Comportamiento ──
            SectionLabel { text: "COMPORTAMIENTO" }

            Card {
                InfoRow {
                    icon: String.fromCodePoint(0xf108)
                    title: "Solo monitor enfocado"
                    subtitle: "Mostrar toasts solo en el monitor con foco"
                }

                Rectangle {
                    Layout.preferredWidth: badgeRow.implicitWidth + 14
                    Layout.preferredHeight: 22
                    Layout.alignment: Qt.AlignRight
                    radius: height / 2
                    color: Qt.alpha(AppTheme.fg, 0.05)

                    RowLayout {
                        id: badgeRow
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: String.fromCodePoint(0xf017) // reloj/soon
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontTiny
                            color: AppTheme.textTertiary
                        }

                        Text {
                            text: "Próximamente"
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontTiny
                            font.weight: Font.Bold
                            color: AppTheme.textTertiary
                        }
                    }
                }

                Divider {}

                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: AppTheme.radiusSmall
                        color: Qt.alpha(AppTheme.textSecondary, 0.12)

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf080)
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontBase
                            color: AppTheme.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Máx. toasts visibles"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Notificaciones apiladas simultáneamente en pantalla"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }
                    }

                    NumberStepper {
                        value: SettingsService.toastMaxVisible
                        from: 1
                        to: 10
                        stepSize: 1
                        onEdited: (newValue) => SettingsService.toastMaxVisible = newValue
                    }
                }
            }

            // ── Historial ──
            SectionLabel { text: "HISTORIAL" }

            Card {
                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: AppTheme.radiusSmall
                        color: Qt.alpha(AppTheme.textSecondary, 0.12)

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf073)
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontBase
                            color: AppTheme.textSecondary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Límite de guardado"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Máximo de notificaciones conservadas al recargar Quickshell"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }
                    }

                    NumberStepper {
                        value: NotificationsService.historyLimit
                        from: 50
                        to: 500
                        stepSize: 50
                        onEdited: (newValue) => {
                            NotificationsService.historyLimit = newValue
                            SettingsService.historyLimit = newValue
                        }
                    }
                }

                Divider {}

                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingBase

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: AppTheme.radiusSmall
                        color: Qt.alpha(AppTheme.critical, 0.12)

                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf0c2)
                            font.family: AppTheme.fontMono
                            font.pixelSize: AppTheme.fontBase
                            color: AppTheme.critical
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: "Limpiar historial"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: AppTheme.fg
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Elimina todas las notificaciones guardadas"
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontSmall
                            color: AppTheme.textSecondary
                        }
                    }

                    ActionButton {
                        label: "Limpiar"
                        icon: String.fromCodePoint(0xf1f8)
                        destructive: true
                        enabled: NotificationsService.unreadCount > 0
                        onClicked: NotificationsService.clearHistory()
                    }
                }

                Divider {}

                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppTheme.paddingSmall

                    StatCard {
                        icon: String.fromCodePoint(0xf0f3)
                        value: NotificationsService.unreadCount
                        label: "En historial"
                    }

                    StatCard {
                        icon: String.fromCodePoint(0xf073)
                        value: NotificationsService.historyLimit
                        label: "Límite"
                    }

                    StatCard {
                        icon: String.fromCodePoint(0xf1f6)
                        value: NotificationsService.dndEnabled ? "Activo" : "Inactivo"
                        label: "No molestar"
                    }
                }
            }

            // ── Atajos ──
            SectionLabel { text: "ATAJOS Y GESTOS" }

            Card {
                Text {
                    Layout.fillWidth: true
                    text: "En la campana y en el popup de notificaciones"
                    font.family: AppTheme.fontLayout
                    font.pixelSize: AppTheme.fontSmall
                    color: AppTheme.textTertiary
                }

                Divider {}

                KeybindRow { keyText: "Hover campana"; actionText: "Ver notificaciones (popup)" }
                KeybindRow { keyText: "Click der. campana"; actionText: "Alternar No Molestar" }
                KeybindRow { keyText: "Click mid. campana"; actionText: "Limpiar historial" }
                KeybindRow { keyText: "Rueda en el popup"; actionText: "Subir/bajar la lista" }
                KeybindRow { keyText: "Click ✕ en notificación"; actionText: "Quitarla del historial" }
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: "Los toasts respetan No molestar; las notificaciones críticas siempre se muestran."
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontTiny
                color: AppTheme.textTertiary
            }

            Item { Layout.fillHeight: true }
        }
    }
}
