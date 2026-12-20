// widgets/hub/HubIconButton.qml
import QtQuick
import QtQuick.Controls
import qs.globals

Rectangle {
    id: btn

    property string glyph: ""
    property string tooltip: ""
    property color tint: AppTheme.textSecondary

    signal clicked()

    implicitWidth: 28
    implicitHeight: 28
    radius: 14
    color: iconHover.containsMouse ? AppTheme.surface : "transparent"
    border.width: 1
    border.color: Qt.alpha(AppTheme.fg, 0.12)

    Behavior on color { ColorAnimation { duration: 120 } }

    Text {
        anchors.centerIn: parent
        text: btn.glyph
        font.family: AppTheme.fontMono
        font.pixelSize: 15
        color: btn.tint
    }

    MouseArea {
        id: iconHover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }

    ToolTip.visible: iconHover.containsMouse
    ToolTip.text: btn.tooltip
    ToolTip.delay: 400
}
