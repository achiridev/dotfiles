// widgets/overview/GearBadge.qml
// Mini-engranaje con un número en el centro. Reutiliza GearStyle.paintMini
// (la misma silueta del picker de wallpapers) como insignia de workspace o
// como hub de la cabecera del Overview.
import QtQuick
import qs.globals

Item {
    id: root

    property int number: 1
    property bool isFocus: false
    property bool isCurrent: false
    property bool hovered: false
    property int teeth: 10
    property real size: 40

    readonly property real toothH: Math.max(2.4, root.size * 0.075)
    readonly property real gearR: Math.max(2, root.size / 2 - root.toothH)
    property real focusProgress: (root.isFocus || root.isCurrent) ? 1.0 : 0.0

    implicitWidth: root.size
    implicitHeight: root.size
    width: root.size
    height: root.size

    Behavior on focusProgress {
        enabled: AppTheme.overviewAnimations
        NumberAnimation { duration: AppTheme.overviewAnimBase; easing.type: Easing.OutCubic }
    }

    Canvas {
        id: badgeCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            GearStyle.paintMini(ctx, width, height, root.gearR, root.toothH,
                                root.teeth, root.focusProgress,
                                root.isCurrent, root.hovered);
        }

        Connections {
            target: AppTheme
            function onPaletteChanged() { badgeCanvas.requestPaint() }
        }
        Connections {
            target: root
            function onFocusProgressChanged() { badgeCanvas.requestPaint() }
            function onIsCurrentChanged() { badgeCanvas.requestPaint() }
            function onHoveredChanged() { badgeCanvas.requestPaint() }
            function onTeethChanged() { badgeCanvas.requestPaint() }
        }
    }

    // Disco central para que el número sea siempre legible sobre el metal.
    Rectangle {
        anchors.centerIn: parent
        width: Math.max(10, root.size * 0.54)
        height: width
        radius: width / 2
        color: Qt.alpha(AppTheme.bg, 0.82)
        border.width: 1
        border.color: Qt.alpha(GearStyle.rimLight, 0.45)

        Text {
            anchors.centerIn: parent
            text: root.number
            font.family: AppTheme.fontMono
            font.pixelSize: Math.max(8, Math.round(root.size * 0.31))
            font.weight: Font.Bold
            color: (root.isFocus || root.isCurrent) ? AppTheme.fg : AppTheme.textSecondary
        }
    }
}
