// widgets/hub/HubDeviceControl.qml
// Fila de dispositivo de audio (salida/entrada) con mute, −/+, slider y
// acceso a la sección Audio del Panel de Control.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.globals
import qs.widgets.volume

ColumnLayout {
    id: dev

    property string glyph: ""
    property string label: ""
    property string name: ""
    property int percent: 0
    property bool muted: false
    property bool isSource: false
    property color tint: AppTheme.accent
    property real volume: 0
    property real maxVolume: 1.5
    property bool ready: true
    property string actionTooltip: ""

    signal actionClicked()
    signal muteRequested()
    signal stepRequested(real delta)
    signal volumeRequested(real value)

    readonly property alias dragging: slider.dragging

    Layout.fillWidth: true
    spacing: AppTheme.paddingSmall

    RowLayout {
        Layout.fillWidth: true
        spacing: AppTheme.paddingSmall

        Text {
            Layout.preferredWidth: 26
            text: dev.glyph
            font.family: AppTheme.fontMono
            font.pixelSize: 20
            color: dev.muted ? AppTheme.critical : dev.tint
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: dev.label
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontTiny
                font.weight: Font.Bold
                font.letterSpacing: 1.3
                color: AppTheme.textTertiary
            }

            Text {
                Layout.fillWidth: true
                text: dev.name.length > 0 ? dev.name : "Sin dispositivo"
                elide: Text.ElideRight
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontBase
                font.weight: Font.Bold
                color: AppTheme.fg
            }
        }

        // Mute.
        Rectangle {
            implicitWidth: 26
            implicitHeight: 26
            radius: 13
            color: muteHover.containsMouse ? AppTheme.surface : "transparent"
            border.width: 1
            border.color: Qt.alpha(AppTheme.fg, 0.10)

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: dev.muted ? "󰝟" : (dev.isSource ? "󰍬" : "󰕾")
                font.family: AppTheme.fontMono
                font.pixelSize: 16
                color: dev.muted ? AppTheme.critical : AppTheme.success
            }

            MouseArea {
                id: muteHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: dev.muteRequested()
            }

            ToolTip.visible: muteHover.containsMouse
            ToolTip.text: dev.muted ? "Activar" : "Silenciar"
            ToolTip.delay: 500
        }

        Text {
            Layout.preferredWidth: 42
            horizontalAlignment: Text.AlignRight
            text: dev.percent + "%"
            font.family: AppTheme.fontLayout
            font.pixelSize: AppTheme.fontBase
            font.weight: Font.Bold
            color: dev.muted ? AppTheme.critical : AppTheme.fg
        }

        HubStepButton {
            glyph: "−"
            tooltip: "Bajar volumen"
            tint: dev.tint
            onTriggered: dev.stepRequested(-0.05)
        }

        HubStepButton {
            glyph: "+"
            tooltip: "Subir volumen"
            tint: dev.tint
            onTriggered: dev.stepRequested(0.05)
        }

        HubIconButton {
            glyph: String.fromCodePoint(0xf013)
            tooltip: dev.actionTooltip
            tint: dev.tint
            onClicked: dev.actionClicked()
        }
    }

    VolumeSliderBar {
        id: slider
        Layout.fillWidth: true
        from: 0
        to: dev.maxVolume
        value: dev.volume
        enabled: dev.ready
        fillColor: dev.muted ? AppTheme.critical : dev.tint
        handleColor: dev.muted ? AppTheme.critical : dev.tint
        onMoved: (v) => dev.volumeRequested(v)
    }
}
