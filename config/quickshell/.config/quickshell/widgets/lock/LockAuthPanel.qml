// widgets/lock/LockAuthPanel.qml
// Panel de autenticación embutido en el cubo de la bóveda.
import QtQuick
import QtQuick.Layouts
import qs.globals

Item {
    id: root

    property real s: 1
    property string stage: "dormant"
    property string password: ""
    property string message: ""
    property int attempts: 0

    readonly property bool checking: stage === "checking"
    readonly property bool failed: stage === "error"
    readonly property bool armed: stage === "armed" || stage === "checking" || stage === "error"
    readonly property int slots: 18

    implicitWidth: 324 * s
    implicitHeight: 152 * s
    opacity: armed ? 1 : 0
    scale: armed ? 1 : 0.92

    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: 10 * root.s
        color: Qt.alpha(LockStyle.ink, 0.94)
        border.width: Math.max(1, 1.5 * root.s)
        border.color: root.failed ? Qt.alpha(LockStyle.red, 0.9)
                    : root.checking ? Qt.alpha(LockStyle.purple, 0.85)
                    : Qt.alpha(LockStyle.steelEdge, 0.42)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(LockStyle.steelDark, 0.95) }
            GradientStop { position: 0.45; color: Qt.alpha(LockStyle.panel, 0.96) }
            GradientStop { position: 1.0; color: Qt.alpha(LockStyle.black, 0.97) }
        }

        Behavior on border.color { ColorAnimation { duration: 180 } }

        // Rejilla interior sutil.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1.5 * root.s
            radius: 8 * root.s
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(LockStyle.steelEdge, 0.10)
        }

        // Tornillos de esquina.
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                width: 5 * root.s
                height: width
                radius: width / 2
                color: Qt.alpha(LockStyle.steelMid, 1)
                border.width: 1
                border.color: Qt.alpha(LockStyle.black, 0.9)
                x: (index % 2 === 0 ? 8 : parent.width - width - 8) * 1
                y: (index < 2 ? 8 : parent.height - height - 8) * 1
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 16 * root.s
            anchors.rightMargin: 16 * root.s
            anchors.topMargin: 11 * root.s
            anchors.bottomMargin: 9 * root.s
            spacing: 5 * root.s

            // ── Cabecera ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 6 * root.s

                Text {
                    text: "AUTENTICACIÓN"
                    font.family: AppTheme.fontMono
                    font.pixelSize: 9.5 * root.s
                    font.bold: true
                    font.letterSpacing: 1.8 * root.s
                    color: root.failed ? LockStyle.redBright : LockStyle.textDim
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.attempts > 0
                    text: "INT." + root.attempts
                    font.family: AppTheme.fontMono
                    font.pixelSize: 8 * root.s
                    color: LockStyle.textFaint
                }

                Rectangle {
                    Layout.preferredWidth: 6 * root.s
                    Layout.preferredHeight: 6 * root.s
                    radius: width / 2
                    color: root.checking ? LockStyle.purpleBright
                         : root.failed ? LockStyle.redBright
                         : root.armed ? LockStyle.red : LockStyle.steelMid
                    border.width: 1
                    border.color: Qt.alpha(LockStyle.black, 0.7)

                    SequentialAnimation on opacity {
                        running: root.checking
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.25; duration: 320 }
                        NumberAnimation { to: 1.0; duration: 320 }
                        onRunningChanged: if (!running) parent.opacity = 1
                    }
                }
            }

            // ── Puntos de la contraseña ──
            RowLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                spacing: 5 * root.s

                Row {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 5 * root.s

                    Repeater {
                        model: root.slots
                        delegate: Rectangle {
                            required property int index
                            width: 8 * root.s
                            height: 11 * root.s
                            radius: 2.2 * root.s
                            color: index < root.password.length
                                 ? (root.failed ? LockStyle.redBright : LockStyle.red)
                                 : Qt.alpha(LockStyle.steelEdge, 0.10)
                            border.width: 1
                            border.color: index < root.password.length
                                        ? Qt.alpha(LockStyle.redBright, 0.85)
                                        : Qt.alpha(LockStyle.steelEdge, 0.22)
                            opacity: index < root.password.length ? 1 : 0.85

                            Behavior on color { ColorAnimation { duration: 90 } }
                        }
                    }
                }

                Text {
                    visible: root.password.length > root.slots
                    text: "+" + (root.password.length - root.slots)
                    font.family: AppTheme.fontMono
                    font.pixelSize: 8 * root.s
                    color: LockStyle.redBright
                }
            }

            // ── Mensaje / pista ──
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.message !== "" ? root.message
                    : root.checking ? "VERIFICANDO…"
                    : root.password.length > 0 ? "ENTER PARA ABRIR"
                    : "INTRODUCE LA CLAVE"
                font.family: AppTheme.fontMono
                font.pixelSize: 8.5 * root.s
                font.letterSpacing: 1.2 * root.s
                color: root.failed ? LockStyle.redBright
                     : root.checking ? LockStyle.purpleBright
                     : LockStyle.textFaint

                Behavior on color { ColorAnimation { duration: 160 } }
            }
        }

        // Línea de escaneo mientras PAM verifica.
        Rectangle {
            visible: root.checking
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 2 * root.s
            height: Math.max(1, 1.5 * root.s)
            radius: height / 2
            color: Qt.alpha(LockStyle.purpleBright, 0.75)
            y: parent.height * 0.36

            SequentialAnimation on y {
                running: root.checking
                loops: Animation.Infinite
                NumberAnimation {
                    from: root.height * 0.16
                    to: root.height * 0.82
                    duration: 900
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    from: root.height * 0.82
                    to: root.height * 0.16
                    duration: 900
                    easing.type: Easing.InOutSine
                }
            }
        }

        // Resplandor rojo del error.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: LockStyle.red
            opacity: 0
            visible: opacity > 0.01

            SequentialAnimation on opacity {
                id: errorFlash
                running: false
                NumberAnimation { to: 0.22; duration: 90 }
                NumberAnimation { to: 0.0; duration: 360 }
            }
            Connections {
                target: root
                function onStageChanged() {
                    if (root.failed) errorFlash.restart()
                }
            }
        }
    }
}
