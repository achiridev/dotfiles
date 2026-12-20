// widgets/hub/Hub.qml
// Grupo unificado de la barra: volumen + música + brillo en una sola cápsula,
// con tres segmentos separados por divisores finos. Un único hover abre el
// popup unificado (HubPopup).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

import qs.globals
import qs.services
import qs.widgets.hub
import qs.widgets.music

Item {
    id: root

    implicitWidth: row.implicitWidth + AppTheme.paddingBase * 2
    implicitHeight: AppTheme.heightBar

    property bool popupOpen: false

    readonly property bool hovered: hoverHandler.hovered
    readonly property bool shouldOpen: hovered || popup.hovered || popup.interacting
    readonly property bool hasPlayer: MprisService.activePlayer !== null

    onShouldOpenChanged: {
        if (root.shouldOpen) {
            closeTimer.stop()
            root.popupOpen = true
        } else {
            // Retardo corto para no cerrar al cruzar bordes.
            closeTimer.restart()
        }
    }

    // El poll de sysfs de BrightnessService solo corre con el popup abierto.
    onPopupOpenChanged: BrightnessService.detailMode = root.popupOpen

    Timer {
        id: closeTimer
        interval: 150
        onTriggered: root.popupOpen = false
    }

    HoverHandler {
        id: hoverHandler
    }

    Rectangle {
        id: capsule

        anchors.fill: parent
        radius: AppTheme.radius
        border.width: 1
        border.color: AppTheme.borderColor
        color: root.hovered ? AppTheme.bgModuleHover : AppTheme.bgModule

        Behavior on color {
            ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 0

            // ================= VOLUMEN =================
            Item {
                id: volumeSeg
                implicitWidth: volumeContent.implicitWidth + AppTheme.paddingBase * 2
                implicitHeight: AppTheme.heightBar

                RowLayout {
                    id: volumeContent
                    anchors.centerIn: parent
                    spacing: AppTheme.paddingSmall

                    readonly property color textColor: AppTheme.color6

                    Text {
                        text: AudioService.volumeGlyph()
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontBase
                        font.weight: Font.Bold
                        color: volumeContent.textColor
                    }

                    Text {
                        visible: !AudioService.muted
                        text: AudioService.volumePercent + "%"
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontBase
                        font.weight: Font.Bold
                        color: volumeContent.textColor
                    }

                    Text {
                        visible: AudioService.micMuted
                        text: "󰍭"
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontBase
                        color: volumeContent.textColor
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onClicked: (mouse) => {
                        if (mouse.button === Qt.LeftButton) root.popupOpen = true
                        else if (mouse.button === Qt.RightButton) AudioService.toggleMute()
                        else if (mouse.button === Qt.MiddleButton) AudioService.toggleMicMute()
                    }

                    onWheel: (wheel) => {
                        if (wheel.angleDelta.y > 0) AudioService.increaseVolume()
                        else AudioService.decreaseVolume()
                    }
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 1
                Layout.preferredHeight: 16
                color: Qt.alpha(AppTheme.fg, 0.12)
            }

            // ================= MÚSICA =================
            Item {
                id: musicSeg
                implicitWidth: musicContent.implicitWidth + AppTheme.paddingBase * 2
                implicitHeight: AppTheme.heightBar

                RowLayout {
                    id: musicContent
                    anchors.centerIn: parent
                    spacing: AppTheme.paddingSmall

                    Text {
                        visible: !root.hasPlayer
                        text: "󰎆"
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontBase
                        font.weight: Font.Bold
                        color: AppTheme.musicAccentDim
                    }

                    Artwork {
                        visible: root.hasPlayer
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        radius: 5
                        source: MprisService.effectiveArtUrl
                    }

                    Text {
                        visible: root.hasPlayer
                        Layout.preferredWidth: 132
                        text: MprisService.activeTrack.title
                        elide: Text.ElideRight
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontBase
                        font.weight: Font.Bold
                        color: AppTheme.fg
                    }

                    Row {
                        visible: root.hasPlayer
                        spacing: 2
                        Layout.preferredHeight: 14

                        Repeater {
                            model: 3

                            delegate: Rectangle {
                                required property int index

                                property bool active: MprisService.isPlaying
                                property int minH: 4 + index * 1
                                property int maxH: 12 - index * 2

                                width: 2
                                radius: 1
                                color: AppTheme.musicAccent
                                anchors.bottom: parent.bottom
                                height: 6
                                opacity: MprisService.isPlaying ? 1 : 0.4
                                Behavior on opacity { NumberAnimation { duration: 150 } }

                                onActiveChanged: if (!active) height = 6

                                SequentialAnimation on height {
                                    running: active
                                    loops: Animation.Infinite
                                    PropertyAction { value: minH }
                                    NumberAnimation { to: maxH; duration: 260; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: minH; duration: 260; easing.type: Easing.InOutSine }
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onClicked: (mouse) => {
                        if (mouse.button === Qt.LeftButton) root.popupOpen = true
                        else if (mouse.button === Qt.RightButton) MprisService.openYouTubeMusic()
                        else if (mouse.button === Qt.MiddleButton) MprisService.togglePlaying()
                    }

                    onWheel: (wheel) => {
                        const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05
                        MprisService.setVolume(MprisService.volume + delta)
                    }
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 1
                Layout.preferredHeight: 16
                color: Qt.alpha(AppTheme.fg, 0.12)
            }

            // ================= BRILLO =================
            Item {
                id: brightnessSeg
                implicitWidth: brightnessContent.implicitWidth + AppTheme.paddingBase * 2
                implicitHeight: AppTheme.heightBar

                RowLayout {
                    id: brightnessContent
                    anchors.centerIn: parent
                    spacing: AppTheme.paddingSmall

                    Text {
                        text: BrightnessService.screenGlyph()
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontBase
                        font.weight: Font.Bold
                        color: AppTheme.color3
                    }

                    Text {
                        text: BrightnessService.screenPercent + "%"
                        font.family: AppTheme.fontLayout
                        font.pixelSize: AppTheme.fontBase
                        font.weight: Font.Bold
                        color: AppTheme.fg
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton

                    onClicked: root.popupOpen = true

                    onWheel: (wheel) => {
                        if (wheel.angleDelta.y > 0) BrightnessService.increaseScreen()
                        else BrightnessService.decreaseScreen()
                    }
                }
            }
        }
    }

    HubPopup {
        id: popup
        anchorItem: root
        requestOpen: root.popupOpen
    }

    IpcHandler {
        target: "hub"

        function open(): void { root.popupOpen = true }
        function close(): void { root.popupOpen = false }
        function toggle(): void { root.popupOpen = !root.popupOpen }
    }
}
