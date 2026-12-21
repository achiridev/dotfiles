// widgets/overview/WorkspaceTile.qml
// Placa metálica de un workspace en el Overview: fondo con bisel + engranaje
// grabado (marca de agua) que se tiñe según estado + área de clic y de drop.
// Las ventanas se dibujan encima en la capa de overlay de OverviewWidget.
import QtQuick
import qs.globals

Item {
    id: root

    property int workspaceId: 1
    property bool isActive: false
    property bool isSelected: false
    property bool isDropTarget: false
    property bool hovered: false

    signal activated()
    signal dropped(var drop)
    signal dropEntered()
    signal dropExited()

    readonly property real tileRadius: Math.max(8, Math.min(AppTheme.radiusLarge, Math.min(width, height) * 0.14))
    readonly property real toothH: Math.max(4, Math.min(width, height) * AppTheme.overviewTileGearRatio)
    readonly property real gearR: Math.max(4, Math.min(width, height) / 2 - toothH - 2)
    readonly property int teeth: AppTheme.overviewTileGearTeeth

    property real focusProgress: (root.isActive || root.isSelected) ? 1.0 : (root.hovered ? 0.45 : 0.0)

    Behavior on focusProgress {
        enabled: AppTheme.overviewAnimations
        NumberAnimation { duration: AppTheme.overviewAnimBase; easing.type: Easing.OutCubic }
    }

    // Placa metálica
    Rectangle {
        anchors.fill: parent
        radius: root.tileRadius
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: root.isDropTarget
                    ? Qt.alpha(GearStyle.accent, 0.34)
                    : Qt.alpha(Qt.lighter(GearStyle.face, 1.10), AppTheme.overviewWorkspaceOpacity)
            }
            GradientStop {
                position: 1.0
                color: root.isDropTarget
                    ? Qt.alpha(GearStyle.accent, 0.20)
                    : Qt.alpha(GearStyle.faceDark, AppTheme.overviewWorkspaceOpacity)
            }
        }
        border.width: root.isDropTarget ? 2 : 1
        border.color: root.isDropTarget
            ? Qt.alpha(AppTheme.accent, 0.95)
            : (root.hovered
                ? Qt.alpha(GearStyle.rimLight, 0.75)
                : Qt.alpha(GearStyle.rimLight, 0.40))

        Behavior on border.color { ColorAnimation { duration: AppTheme.overviewAnimFast } }
    }

    // Bisel interior
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.tileRadius - 1)
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(AppTheme.fg, 0.06)
    }

    // Engranaje grabado de fondo
    Canvas {
        id: watermarkCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            GearStyle.paintWatermark(ctx, width, height, root.gearR, root.toothH,
                                     root.teeth, root.focusProgress);
        }

        Connections {
            target: AppTheme
            function onPaletteChanged() { watermarkCanvas.requestPaint() }
        }
        Connections {
            target: root
            function onFocusProgressChanged() { watermarkCanvas.requestPaint() }
        }
    }

    HoverHandler {
        id: hoverHandler
        onHoveredChanged: root.hovered = hoverHandler.hovered
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    DropArea {
        anchors.fill: parent
        onEntered: root.dropEntered()
        onExited: root.dropExited()
        onDropped: (drop) => root.dropped(drop)
    }
}
