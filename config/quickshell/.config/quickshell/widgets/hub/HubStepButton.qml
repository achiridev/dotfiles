// widgets/hub/HubStepButton.qml
// Botón circular −/+ con repetición al mantener pulsado.
import QtQuick
import QtQuick.Controls
import qs.globals

Rectangle {
    id: btn

    property string glyph: ""
    property string tooltip: ""
    property color tint: AppTheme.color6

    signal triggered()

    implicitWidth: 28
    implicitHeight: 28
    radius: 14
    color: (btnHover.containsMouse || btnHover.pressed)
        ? AppTheme.surface
        : "transparent"
    border.width: 1
    border.color: Qt.alpha(AppTheme.fg, 0.12)

    Behavior on color { ColorAnimation { duration: 120 } }

    Text {
        anchors.centerIn: parent
        text: btn.glyph
        font.family: AppTheme.fontLayout
        font.pixelSize: 17
        font.weight: Font.Bold
        color: btn.tint
    }

    MouseArea {
        id: btnHover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onPressed: holdTimer.restart()
        onReleased: {
            holdTimer.stop()
            holdTimer.interval = 380
            holdTimer.repeat = false
        }
        onCanceled: {
            holdTimer.stop()
            holdTimer.interval = 380
            holdTimer.repeat = false
        }
        onClicked: btn.triggered()
    }

    Timer {
        id: holdTimer
        interval: 380
        repeat: false
        onTriggered: {
            btn.triggered()
            interval = 85
            repeat = true
            start()
        }
    }

    ToolTip.visible: btnHover.containsMouse
    ToolTip.text: btn.tooltip
    ToolTip.delay: 500
}
