// windows/overview/Overview.qml
// Ventana del workspace overview: un PanelWindow fullscreen por monitor con
// backdrop, blur (layerrule "overview-blur"), captura exclusiva del foco de
// teclado, cierre por Esc/Enter/click-fuera/pérdida de foco y reenvío de
// teclado al OverviewWidget.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

import qs.globals
import qs.services
import qs.widgets.overview

Scope {
    id: overviewScope

    Variants {
        id: overviewVariants
        model: Quickshell.screens

        PanelWindow {
            id: root
            required property var modelData

            readonly property HyprlandMonitor monitor: Hyprland.monitorFor(root.screen)
            property bool monitorIsFocused: (Hyprland.focusedMonitor?.id == monitor?.id)
            property bool blurEnabled: AppTheme.overviewBlur
            property bool backdropEnabled: AppTheme.overviewBackdrop
            property real backdropOpacity: Math.max(0, Math.min(1, AppTheme.overviewBackdropOpacity))
            property bool closeOnFocusLoss: AppTheme.overviewCloseOnFocusLoss
            property real fitScale: Math.min(
                1,
                Math.max(0.25, (root.width - 24) / Math.max(1, fitHost.width)),
                Math.max(0.25, (root.height - 24) / Math.max(1, fitHost.height))
            )

            screen: modelData
            visible: OverviewService.overviewOpen

            // El namespace determina si la capa recibe blur de Hyprland
            // (layerrule "overview-blur" en look.lua).
            WlrLayershell.namespace: root.blurEnabled ? "quickshell:overview-blur" : "quickshell:overview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            HyprlandFocusGrab {
                id: grab
                windows: [root]
                property bool canBeActive: root.monitorIsFocused
                active: false
                onCleared: () => {
                    // Solo el monitor dueño del grab puede cerrar el overview,
                    // y nunca a mitad de un drag.
                    if (root.closeOnFocusLoss && !active && canBeActive && !OverviewService.interacting)
                        OverviewService.close()
                }
            }

            Connections {
                target: OverviewService

                function onOverviewOpenChanged() {
                    if (OverviewService.overviewOpen) {
                        delayedGrabTimer.restart()
                        if (AppTheme.overviewAnimations) {
                            animHost.opacity = 0
                            animHost.scale = 0.97
                            openAnim.restart()
                        } else {
                            openAnim.stop()
                            animHost.opacity = 1
                            animHost.scale = 1
                        }
                        Qt.callLater(() => {
                            if (OverviewService.overviewOpen)
                                keyHandler.forceActiveFocus()
                        })
                    } else {
                        openAnim.stop()
                        grab.active = false
                        animHost.opacity = 0
                        animHost.scale = 0.97
                    }
                }
            }

            // Transferir el grab al monitor recién enfocado.
            Connections {
                target: Hyprland

                function onFocusedMonitorChanged() {
                    if (!OverviewService.overviewOpen)
                        return
                    if (root.monitorIsFocused && !grab.active) {
                        grab.active = true
                    } else if (!root.monitorIsFocused && grab.active) {
                        grab.active = false
                    }
                }
            }

            // Retraso para que las superficies estén listas antes del grab.
            Timer {
                id: delayedGrabTimer
                interval: AppTheme.overviewRaceConditionDelay
                repeat: false
                onTriggered: {
                    if (!OverviewService.overviewOpen || !grab.canBeActive)
                        return
                    grab.active = true
                    keyHandler.forceActiveFocus()
                }
            }

            ParallelAnimation {
                id: openAnim
                NumberAnimation {
                    target: animHost
                    property: "opacity"
                    to: 1
                    duration: 160
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: animHost
                    property: "scale"
                    to: 1
                    duration: 160
                    easing.type: Easing.OutCubic
                }
            }

            // Mantener la superficie fullscreen para que el blur/backdrop no
            // queden limitados al tamaño del contenido.
            implicitWidth: screen.width
            implicitHeight: screen.height

            Item {
                id: keyHandler
                anchors.fill: parent
                visible: OverviewService.overviewOpen
                focus: OverviewService.overviewOpen
                z: 0

                Rectangle {
                    id: backdropLayer
                    anchors.fill: parent
                    visible: root.backdropEnabled
                    color: "#000000"
                    opacity: root.backdropOpacity
                    z: 0
                }

                // Clic fuera del panel: cierra el overview.
                MouseArea {
                    id: outsideClickCatcher
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    enabled: root.closeOnFocusLoss && OverviewService.overviewOpen && !OverviewService.interacting
                    z: 0
                    onPressed: mouse => {
                        if (OverviewService.interacting) {
                            mouse.accepted = true
                            return
                        }
                        OverviewService.close()
                        mouse.accepted = true
                    }
                }

                Keys.onPressed: event => {
                    if (!OverviewService.overviewOpen) {
                        event.accepted = false
                        return
                    }
                    if (overviewLoader.item && overviewLoader.item.handleKey(event)) {
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Escape) {
                        OverviewService.close()
                        event.accepted = true
                        return
                    }
                    event.accepted = false
                }
            }

            // Contenedor escalado para que el panel quepa en cualquier monitor.
            Item {
                id: fitHost
                visible: OverviewService.overviewOpen
                z: 1
                anchors.centerIn: parent
                width: overviewLoader.item ? overviewLoader.item.implicitWidth : 0
                height: overviewLoader.item ? overviewLoader.item.implicitHeight : 0
                scale: root.fitScale
                transformOrigin: Item.Center

                Item {
                    id: animHost
                    anchors.fill: parent
                    opacity: 0
                    scale: 0.97
                    transformOrigin: Item.Center

                    // Solo se instancia cuando se abre el overview (evita warnings
                    // de iconos con datos vacíos y trabajo de captura en idle).
                    Loader {
                        id: overviewLoader
                        anchors.fill: parent
                        active: OverviewService.overviewOpen
                        sourceComponent: OverviewWidget {
                            panelWindow: root
                            visible: true
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "overview"

        function toggle() { OverviewService.toggle() }
        function close() { OverviewService.close() }
        function open() { OverviewService.open() }
    }
}
