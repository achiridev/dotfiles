// widgets/control/ToggleSection.qml
// Sección "Componentes" del Panel de Control. Muestra cada componente de
// Quickshell como tarjeta con dos acciones separadas: activar/desactivar y,
// si el componente tiene pestaña propia en este panel, ir a configurarlo.
import QtQuick
import QtQuick.Layouts
import qs.globals

Item {
    id: root

    // Altura natural de la sección (para que el panel se ajuste).
    readonly property int sectionHeight: 360

    // ── Botón de acción reutilizable ─────────────────────────────────────
    component ActionButton: Rectangle {
        id: btn
        property string label: ""
        property string icon: ""
        property bool accent: false
        property bool danger: false
        property bool hovered: false
        signal clicked()

        Layout.fillWidth: true
        Layout.preferredHeight: 32
        radius: AppTheme.radiusSmall
        color: btn.hovered
            ? (btn.danger ? Qt.alpha(AppTheme.critical, 0.16)
               : btn.accent ? Qt.alpha(AppTheme.accent, 0.26)
               : AppTheme.surface)
            : (btn.accent ? Qt.alpha(AppTheme.accent, 0.16)
               : Qt.alpha(AppTheme.fg, 0.04))
        border.width: 1
        border.color: btn.accent
            ? Qt.alpha(AppTheme.accent, 0.55)
            : btn.danger && btn.hovered
                ? Qt.alpha(AppTheme.critical, 0.55)
                : Qt.alpha(AppTheme.fg, 0.10)

        Behavior on color { ColorAnimation { duration: 130 } }
        Behavior on border.color { ColorAnimation { duration: 130 } }

        RowLayout {
            anchors.centerIn: parent
            spacing: AppTheme.paddingSmall

            Text {
                text: btn.icon
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: btn.danger && btn.hovered ? AppTheme.critical
                     : btn.accent ? AppTheme.accent
                     : AppTheme.textSecondary
            }

            Text {
                text: btn.label
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.Bold
                color: btn.danger && btn.hovered ? AppTheme.critical
                     : btn.accent ? AppTheme.accent
                     : AppTheme.fg
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: btn.hovered = true
            onExited: btn.hovered = false
            onClicked: btn.clicked()
        }
    }

    // ── Tarjeta de componente ────────────────────────────────────────────
    component ComponentCard: Rectangle {
        id: card
        property string title: ""
        property string description: ""
        property string icon: ""
        property bool active: false
        property bool hasConfig: false
        property int configSection: 0
        property bool hovered: false
        signal toggleRequested()
        signal configRequested()

        Layout.fillWidth: true
        Layout.preferredHeight: 122
        radius: AppTheme.radiusSmall
        color: card.active
            ? Qt.alpha(AppTheme.accent, 0.10)
            : card.hovered ? Qt.alpha(AppTheme.fg, 0.055)
            : Qt.alpha(AppTheme.fg, 0.025)
        border.width: 1
        border.color: card.active
            ? Qt.alpha(AppTheme.accent, 0.42)
            : Qt.alpha(AppTheme.fg, 0.08)

        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: AppTheme.paddingBase + 2
            spacing: AppTheme.paddingSmall + 2

            RowLayout {
                Layout.fillWidth: true
                spacing: AppTheme.paddingBase

                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: AppTheme.radiusSmall
                    color: card.active
                        ? Qt.alpha(AppTheme.accent, 0.18)
                        : Qt.alpha(AppTheme.fg, 0.06)
                    border.width: 1
                    border.color: card.active
                        ? Qt.alpha(AppTheme.accent, 0.38)
                        : Qt.alpha(AppTheme.fg, 0.08)

                    Text {
                        anchors.centerIn: parent
                        text: card.icon
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontLarge
                        color: card.active ? AppTheme.accent : AppTheme.textSecondary

                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: AppTheme.paddingSmall

                        Text {
                            Layout.fillWidth: true
                            text: card.title
                            elide: Text.ElideRight
                            font.family: AppTheme.fontLayout
                            font.pixelSize: AppTheme.fontBase
                            font.weight: Font.Bold
                            color: card.active ? AppTheme.fg : AppTheme.textSecondary

                            Behavior on color { ColorAnimation { duration: 150 } }
                        }

                        Rectangle {
                            Layout.preferredWidth: stateRow.implicitWidth + 12
                            Layout.preferredHeight: 20
                            radius: height / 2
                            color: card.active
                                ? Qt.alpha(AppTheme.success, 0.14)
                                : Qt.alpha(AppTheme.fg, 0.06)

                            RowLayout {
                                id: stateRow
                                anchors.centerIn: parent
                                spacing: 4

                                Rectangle {
                                    Layout.preferredWidth: 6
                                    Layout.preferredHeight: 6
                                    radius: 3
                                    color: card.active ? AppTheme.success : AppTheme.textTertiary
                                }

                                Text {
                                    text: card.active ? "Activo" : "Inactivo"
                                    font.family: AppTheme.fontLayout
                                    font.pixelSize: AppTheme.fontTiny
                                    font.weight: Font.Bold
                                    color: card.active ? AppTheme.success : AppTheme.textTertiary
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: card.description
                        elide: Text.ElideRight
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontSmall
                        color: AppTheme.textTertiary
                    }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: AppTheme.paddingSmall

                ActionButton {
                    label: card.active ? "Desactivar" : "Activar"
                    icon: card.active
                        ? String.fromCodePoint(0xf011) // apagar
                        : String.fromCodePoint(0xf011) // encender
                    accent: !card.active
                    danger: card.active
                    onClicked: card.toggleRequested()
                }

                ActionButton {
                    visible: card.hasConfig
                    Layout.fillWidth: false
                    Layout.preferredWidth: 112
                    label: "Configurar"
                    icon: String.fromCodePoint(0xf013)
                    onClicked: card.configRequested()
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: card.hovered = true
            onExited: card.hovered = false
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: AppTheme.paddingBase

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: AppTheme.paddingBase
            rowSpacing: AppTheme.paddingBase

            ComponentCard {
                title: "Bar"
                description: "Barra superior con módulos y estado"
                icon: String.fromCodePoint(0xf0c9)
                active: ControlState.barEnabled
                onToggleRequested: ControlState.barEnabled = !ControlState.barEnabled
            }

            ComponentCard {
                title: "Overview"
                description: "Vista general de ventanas y espacios"
                icon: String.fromCodePoint(0xf009)
                active: ControlState.overviewEnabled
                hasConfig: true
                onToggleRequested: ControlState.overviewEnabled = !ControlState.overviewEnabled
                onConfigRequested: ControlState.setSection(7)
            }

            ComponentCard {
                title: "Wallpapers"
                description: "Selector de fondos y engranajes"
                icon: String.fromCodePoint(0xf03e)
                active: ControlState.wallpapersEnabled
                onToggleRequested: ControlState.wallpapersEnabled = !ControlState.wallpapersEnabled
            }

            ComponentCard {
                title: "Launcher"
                description: "Lanzador de aplicaciones"
                icon: String.fromCodePoint(0xf013)
                active: ControlState.launcherEnabled
                onToggleRequested: ControlState.launcherEnabled = !ControlState.launcherEnabled
            }

            ComponentCard {
                title: "Activate"
                description: "Marca de agua «Activar Linux»"
                icon: String.fromCodePoint(0xf305)
                active: ControlState.activateEnabled
                onToggleRequested: ControlState.activateEnabled = !ControlState.activateEnabled
            }

            ComponentCard {
                title: "Visualizer"
                description: "Visualizador de audio en la barra"
                icon: String.fromCodePoint(0xf145)
                active: ControlState.visualizerEnabled
                onToggleRequested: ControlState.visualizerEnabled = !ControlState.visualizerEnabled
            }

            ComponentCard {
                title: "Notificaciones"
                description: "Toasts, No molestar e historial"
                icon: String.fromCodePoint(0xf0f3)
                active: ControlState.notificationsEnabled
                hasConfig: true
                configSection: 3
                onToggleRequested: ControlState.notificationsEnabled = !ControlState.notificationsEnabled
                onConfigRequested: ControlState.setSection(5)
            }

            ComponentCard {
                title: "Portapapeles"
                description: "Historial de copias y búsqueda"
                icon: String.fromCodePoint(0xf0c5)
                active: ControlState.clipboardEnabled
                onToggleRequested: ControlState.clipboardEnabled = !ControlState.clipboardEnabled
            }
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: String.fromCodePoint(0xf0c9)
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: AppTheme.textTertiary
            }

            Text {
                Layout.fillWidth: true
                text: "Activación instantánea · libera RAM"
                elide: Text.ElideRight
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontSmall
                color: AppTheme.textTertiary
            }
        }
    }
}
