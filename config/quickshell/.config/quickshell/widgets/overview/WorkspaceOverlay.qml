// widgets/overview/WorkspaceOverlay.qml
// Capa visual por encima de las ventanas de un workspace: aro de activo/
// seleccionado + badge de engranaje con el número. No recibe input.
import QtQuick
import qs.globals

Item {
    id: root

    property int workspaceId: 1
    property bool isActive: false
    property bool isSelected: false

    enabled: false

    readonly property real tileRadius: Math.max(8, Math.min(AppTheme.radiusLarge, Math.min(width, height) * 0.14))

    // Halo exterior del seleccionado
    Rectangle {
        visible: root.isSelected
        anchors.fill: parent
        anchors.margins: -3
        radius: root.tileRadius + 3
        color: "transparent"
        border.width: 2
        border.color: Qt.alpha(AppTheme.accent, 0.28)
    }

    // Aro de acento (activo o seleccionado)
    Rectangle {
        anchors.fill: parent
        visible: root.isActive || root.isSelected
        radius: root.tileRadius
        color: "transparent"
        border.width: root.isSelected ? 2.5 : 2
        border.color: root.isSelected
            ? AppTheme.accent
            : Qt.alpha(AppTheme.accent, 0.82)

        Behavior on border.color { ColorAnimation { duration: AppTheme.overviewAnimFast } }
    }

    GearBadge {
        x: 8
        y: 8
        size: Math.max(30, Math.min(42, root.height * 0.23))
        number: root.workspaceId
        isFocus: root.isSelected
        isCurrent: root.isActive
    }

    // Etiqueta ACTIVO
    Rectangle {
        visible: root.isActive
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 8
        anchors.rightMargin: 8
        width: activeLabel.implicitWidth + 14
        height: 20
        radius: 10
        color: Qt.alpha(AppTheme.accent, 0.22)
        border.width: 1
        border.color: Qt.alpha(AppTheme.accent, 0.65)

        Text {
            id: activeLabel
            anchors.centerIn: parent
            text: "ACTIVO"
            font.family: AppTheme.fontMono
            font.pixelSize: AppTheme.fontTiny
            font.weight: Font.Bold
            font.letterSpacing: 0.8
            color: AppTheme.accent
        }
    }
}
