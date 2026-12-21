// widgets/overview/OverviewHeader.qml
// Cabecera del Overview: hub de engranaje con el workspace seleccionado,
// rango de grupo, monitor y contador de ventanas.
import QtQuick
import QtQuick.Layouts
import qs.globals

Item {
    id: root

    property int selectedNumber: 1
    property int activeNumber: 1
    property int groupStart: 1
    property int groupEnd: 10
    property int windowCount: 0
    property string monitorName: ""

    implicitHeight: 54
    implicitWidth: headerRow.implicitWidth

    RowLayout {
        id: headerRow
        anchors.fill: parent
        spacing: AppTheme.paddingLarge

        GearBadge {
            id: hub
            Layout.alignment: Qt.AlignVCenter
            size: 46
            teeth: 12
            number: root.selectedNumber
            isFocus: true
            isCurrent: root.selectedNumber === root.activeNumber
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            Text {
                text: "ESPACIOS"
                font.family: AppTheme.fontLayout
                font.pixelSize: AppTheme.fontBase
                font.weight: Font.Bold
                font.letterSpacing: 2
                color: AppTheme.fg
            }

            Text {
                text: "Grupo " + root.groupStart + "–" + root.groupEnd
                      + (root.monitorName !== "" ? " · " + root.monitorName : "")
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: AppTheme.textSecondary
                elide: Text.ElideRight
            }
        }

        Item { Layout.fillWidth: true }

        Text {
            Layout.alignment: Qt.AlignVCenter
            text: "←↑↓→ · TAB · ENTER · ESC"
            font.family: AppTheme.fontMono
            font.pixelSize: AppTheme.fontTiny
            color: AppTheme.textTertiary
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            Text {
                Layout.alignment: Qt.AlignRight
                text: root.windowCount + (root.windowCount === 1 ? " ventana" : " ventanas")
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: AppTheme.textSecondary
            }

            Text {
                Layout.alignment: Qt.AlignRight
                text: root.selectedNumber === root.activeNumber
                    ? "Workspace activo"
                    : "Workspace " + root.selectedNumber
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                color: root.selectedNumber === root.activeNumber
                    ? AppTheme.accent
                    : AppTheme.textTertiary
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Qt.alpha(AppTheme.fg, 0.10)
    }
}
