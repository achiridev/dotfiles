// widgets/lock/LockStatus.qml
// Tira de estado inferior: batería, CPU, RAM y estado de seguridad.
import QtQuick
import QtQuick.Layouts
import qs.globals
import qs.services

Item {
    id: root

    property real s: 1
    property bool showSystem: true
    property bool secure: true
    property bool active: true
    property string stage: "dormant"

    readonly property bool hasBattery: BatteryService.percentage > 0

    implicitHeight: 34 * s

    RowLayout {
        anchors.centerIn: parent
        spacing: 16 * root.s

        // ── Batería ──
        RowLayout {
            visible: root.showSystem && root.hasBattery
            spacing: 6 * root.s

            Text {
                text: BatteryService.batteryIcon
                font.family: AppTheme.fontMono
                font.pixelSize: 13 * root.s
                color: BatteryService.isWarning ? LockStyle.redBright : LockStyle.textDim
            }
            Text {
                text: BatteryService.percentage + "%"
                font.family: AppTheme.fontMono
                font.pixelSize: 10 * root.s
                font.bold: true
                color: BatteryService.isWarning ? LockStyle.redBright : LockStyle.textDim
            }
        }

        Rectangle {
            visible: root.showSystem && root.hasBattery
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12 * root.s
            color: Qt.alpha(LockStyle.steelEdge, 0.30)
        }

        // ── CPU ──
        RowLayout {
            visible: root.showSystem
            spacing: 6 * root.s

            Text {
                text: String.fromCodePoint(0xf2db)
                font.family: AppTheme.fontMono
                font.pixelSize: 12 * root.s
                color: LockStyle.textDim
            }
            Text {
                text: "CPU " + SystemStatsService.cpuUsage + "%"
                font.family: AppTheme.fontMono
                font.pixelSize: 10 * root.s
                color: LockStyle.textDim
            }
        }

        Rectangle {
            visible: root.showSystem
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12 * root.s
            color: Qt.alpha(LockStyle.steelEdge, 0.30)
        }

        // ── RAM ──
        RowLayout {
            visible: root.showSystem
            spacing: 6 * root.s

            Text {
                text: String.fromCodePoint(0xf035b)
                font.family: AppTheme.fontMono
                font.pixelSize: 12 * root.s
                color: LockStyle.textDim
            }
            Text {
                text: "RAM " + SystemStatsService.memUsage + "%"
                font.family: AppTheme.fontMono
                font.pixelSize: 10 * root.s
                color: LockStyle.textDim
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12 * root.s
            color: Qt.alpha(LockStyle.steelEdge, 0.30)
        }

        // ── Estado de seguridad ──
        RowLayout {
            spacing: 7 * root.s

            Rectangle {
                Layout.preferredWidth: 6 * root.s
                Layout.preferredHeight: 6 * root.s
                radius: width / 2
                color: root.secure ? LockStyle.purpleBright : LockStyle.redBright

                SequentialAnimation on opacity {
                    id: secureBlink
                    running: root.active && !root.secure
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 380 }
                    NumberAnimation { to: 1.0; duration: 380 }
                    onRunningChanged: if (!running) parent.opacity = 1
                }
            }

            Text {
                text: root.stage === "opening" ? "ABRIENDO"
                    : root.secure ? "SEGURO" : "BLOQUEADO"
                font.family: AppTheme.fontMono
                font.pixelSize: 10 * root.s
                font.bold: true
                font.letterSpacing: 2 * root.s
                color: root.secure ? LockStyle.purpleBright : LockStyle.redBright
            }
        }
    }
}
