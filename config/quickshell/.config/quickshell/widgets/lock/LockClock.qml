// widgets/lock/LockClock.qml
// Reloj y fecha del lock, con lenguaje industrial.
import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import qs.globals

Item {
    id: root

    property real s: 1
    property bool showTime: true
    property bool showDate: true

    implicitWidth: 520 * s
    implicitHeight: (showDate ? 128 : 96) * s

    property var now: new Date()

    // La copia de pre-calentado del lock vive fuera de una ventana: así el
    // reloj no late (ni formatea texto) hasta que el lock se muestra.
    readonly property bool onScreen: Window.window !== null && Window.window.visible

    readonly property var dayNames: [
        "DOMINGO", "LUNES", "MARTES", "MIÉRCOLES", "JUEVES", "VIERNES", "SÁBADO"
    ]
    readonly property var monthNames: [
        "ENERO", "FEBRERO", "MARZO", "ABRIL", "MAYO", "JUNIO",
        "JULIO", "AGOSTO", "SEPTIEMBRE", "OCTUBRE", "NOVIEMBRE", "DICIEMBRE"
    ]

    readonly property string dateLabel: dayNames[now.getDay()] + ", "
        + now.getDate() + " DE " + monthNames[now.getMonth()]

    Timer {
        interval: 1000
        // Solo late dentro de una ventana visible. La copia de pre-calentado
        // del lock no tiene ventana: así no despierta cada segundo.
        running: root.onScreen
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        spacing: 2 * root.s

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10 * root.s

            Text {
                visible: root.showTime
                text: Qt.formatDateTime(root.now, "HH:mm")
                font.family: AppTheme.fontMono
                font.pixelSize: 84 * root.s
                font.weight: Font.Light
                font.letterSpacing: 2 * root.s
                color: LockStyle.text
                style: Text.Raised
                styleColor: Qt.alpha(LockStyle.black, 0.55)
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignBottom
                spacing: 0

                Text {
                    text: Qt.formatDateTime(root.now, "ss")
                    font.family: AppTheme.fontMono
                    font.pixelSize: 18 * root.s
                    font.bold: true
                    color: LockStyle.redBright
                }
                Text {
                    text: Qt.formatDateTime(root.now, "AP").toUpperCase()
                    font.family: AppTheme.fontMono
                    font.pixelSize: 8 * root.s
                    font.letterSpacing: 1 * root.s
                    color: LockStyle.textFaint
                }
            }
        }

        // Separador mecánico.
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8 * root.s
            visible: root.showDate

            Rectangle {
                Layout.preferredWidth: 54 * root.s
                Layout.preferredHeight: 1
                color: Qt.alpha(LockStyle.steelEdge, 0.35)
            }
            Rectangle {
                Layout.preferredWidth: 5 * root.s
                Layout.preferredHeight: 5 * root.s
                rotation: 45
                color: LockStyle.red
            }
            Rectangle {
                Layout.preferredWidth: 54 * root.s
                Layout.preferredHeight: 1
                color: Qt.alpha(LockStyle.steelEdge, 0.35)
            }
        }

        Text {
            visible: root.showDate
            Layout.alignment: Qt.AlignHCenter
            text: root.dateLabel
            font.family: AppTheme.fontLayout
            font.pixelSize: 13 * root.s
            font.letterSpacing: 3 * root.s
            color: LockStyle.textDim
        }
    }
}
