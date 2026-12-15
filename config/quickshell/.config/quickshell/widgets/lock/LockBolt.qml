// widgets/lock/LockBolt.qml
// Perno de seguridad del marco de la bóveda. La cabeza es recta (vista
// frontal) con hexágono embutido y un LED de estado.
import QtQuick
import qs.globals

Item {
    id: root

    property real size: 42
    property real lit: 0
    property color ledColor: LockStyle.red

    width: size
    height: size

    Rectangle {
        id: head
        anchors.fill: parent
        radius: width / 2
        border.width: Math.max(1, size * 0.045)
        border.color: LockStyle.black
        gradient: Gradient {
            GradientStop { position: 0.0; color: LockStyle.steelEdge }
            GradientStop { position: 0.32; color: LockStyle.steelMid }
            GradientStop { position: 0.68; color: LockStyle.steel }
            GradientStop { position: 1.0; color: LockStyle.steelDark }
        }

        // Sombra superior interna.
        Rectangle {
            anchors.fill: parent
            anchors.margins: size * 0.10
            radius: width / 2
            color: "transparent"
            border.width: Math.max(1, size * 0.025)
            border.color: Qt.alpha(LockStyle.black, 0.35)
        }

        // Hexágono embutido.
        Rectangle {
            anchors.centerIn: parent
            width: size * 0.34
            height: width
            radius: width * 0.16
            rotation: 30
            color: LockStyle.ink
            border.width: Math.max(1, size * 0.018)
            border.color: Qt.alpha(LockStyle.steelEdge, 0.22)
        }

        // Brillo de arista.
        Rectangle {
            x: size * 0.22
            y: size * 0.14
            width: size * 0.30
            height: size * 0.08
            radius: height / 2
            rotation: -35
            color: Qt.alpha(LockStyle.steelEdge, 0.45)
        }

        // LED de estado.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: size * 0.78
            width: size * 0.10
            height: width
            radius: width / 2
            color: root.lit > 0.05 ? root.ledColor : Qt.alpha(LockStyle.black, 0.65)
            border.width: 1
            border.color: Qt.alpha(LockStyle.black, 0.8)
        }
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: size * 0.28
            width: size * 0.22
            height: width
            radius: width / 2
            color: root.ledColor
            opacity: root.lit * 0.22
        }
    }
}
