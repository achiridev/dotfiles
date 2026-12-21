// widgets/overview/SpecialGear.qml
// Mini-engranaje para un special workspace (o para crear uno nuevo con "+").
// La silueta reutiliza GearStyle.paintMini (igual que el picker de wallpapers)
// y dentro lleva la preview circular de sus ventanas.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.globals
import qs.services

Item {
    id: root

    property string specialName: ""
    property bool isCreate: false
    property bool isActive: false
    property bool isDropTarget: false
    property var host: null
    property real size: AppTheme.overviewSpecialGearSize
    property real scale: AppTheme.overviewScale

    signal activated()
    signal dropped(var drop)
    signal dropEntered()
    signal dropExited()

    readonly property real toothH: Math.max(4, Math.min(root.size * 0.085, 12))
    readonly property real gearR: Math.max(4, root.size / 2 - root.toothH)
    readonly property real imgD: Math.max(12, (GearStyle.miniInnerRadius(root.gearR, root.toothH) - 2) * 2)
    readonly property real labelHeight: Math.max(16, AppTheme.fontSmall + 6)
    readonly property bool hoveredNow: hoverHandler.hovered

    readonly property var specialGeometry: {
        if (root.isCreate || !root.host)
            return null;
        return root.host.specialWorkspaceGeometry(root.specialName, root.host.monitor?.id);
    }
    readonly property bool hasRenderableGeometry: {
        const g = root.specialGeometry;
        return !!g && Number.isFinite(g.width) && Number.isFinite(g.height)
            && g.width > 0 && g.height > 0;
    }
    readonly property real fitScale: root.hasRenderableGeometry
        ? Math.min(root.imgD / root.specialGeometry.width, root.imgD / root.specialGeometry.height)
        : Math.max(0.01, root.scale || 1)
    readonly property real contentWidth: root.hasRenderableGeometry
        ? root.specialGeometry.width * root.fitScale
        : root.imgD
    readonly property real contentHeight: root.hasRenderableGeometry
        ? root.specialGeometry.height * root.fitScale
        : root.imgD

    readonly property var specialWindows: {
        if (root.isCreate || !root.host || !root.hasRenderableGeometry)
            return [];
        return (ToplevelManager.toplevels.values ?? []).filter((toplevel) => {
            if (!toplevel?.HyprlandToplevel) return false;
            const address = `0x${toplevel.HyprlandToplevel.address}`;
            const win = root.host.windowByAddress[address];
            if ((win?.monitor ?? -1) !== (root.host.monitor?.id ?? -1))
                return false;
            return root.host.specialWorkspaceName(win) === root.specialName;
        }).sort((a, b) => {
            const addrA = `0x${a?.HyprlandToplevel?.address ?? ""}`;
            const addrB = `0x${b?.HyprlandToplevel?.address ?? ""}`;
            return addrA.localeCompare(addrB);
        });
    }
    readonly property int specialWindowCount: (root.specialWindows ?? []).length

    property real focusProgress: (root.isActive || root.isDropTarget) ? 1.0 : (root.hoveredNow ? 0.55 : 0.0)

    implicitWidth: root.size
    implicitHeight: root.size + 4 + root.labelHeight
    width: root.size
    height: root.size + 4 + root.labelHeight

    Behavior on focusProgress {
        enabled: AppTheme.overviewAnimations
        NumberAnimation { duration: AppTheme.overviewAnimBase; easing.type: Easing.OutCubic }
    }

    // Clic en el engranaje (fuera de las ventanas preview): activa el special.
    // Declarado antes que el preview para que las ventanas internas reciban
    // sus propios clics/arrastres por encima.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    // ---- Silueta del engranaje ----
    Canvas {
        id: gearCanvas
        width: root.size
        height: root.size
        antialiasing: true
        transformOrigin: Item.Center
        scale: root.isDropTarget ? 1.06 : (root.isActive ? 1.05 : (root.hoveredNow ? 1.03 : 1.0))

        Behavior on scale {
            enabled: AppTheme.overviewAnimations
            NumberAnimation { duration: AppTheme.overviewAnimFast; easing.type: Easing.OutCubic }
        }

        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            GearStyle.paintMini(ctx, width, height, root.gearR, root.toothH,
                                AppTheme.overviewSpecialGearTeeth, root.focusProgress,
                                root.isActive, root.hoveredNow);
        }

        Connections {
            target: AppTheme
            function onPaletteChanged() { gearCanvas.requestPaint() }
        }
        Connections {
            target: root
            function onFocusProgressChanged() { gearCanvas.requestPaint() }
            function onIsActiveChanged() { gearCanvas.requestPaint() }
            function onHoveredNowChanged() { gearCanvas.requestPaint() }
        }
    }

    // ---- Preview circular ----
    // Máscara circular vía MultiEffect (no ClippingRectangle): éste usa un
    // ShaderEffectSource con hideSource, que oculta también el input de las
    // ventanas internas y sus clics/arrastres caían en el MouseArea del gear.
    Item {
        id: previewDisc
        x: (root.size - width) / 2
        y: (root.size - height) / 2
        width: root.imgD
        height: root.imgD

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Qt.alpha(AppTheme.bg, 0.88)
        }

        Item {
            id: discMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            layer.smooth: true

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "white"
            }
        }

        Item {
            id: discContent
            anchors.fill: parent
            layer.enabled: true
            layer.smooth: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: discMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            // Ventanas del special, escaladas dentro del disco
            Item {
                id: specialContent
                anchors.centerIn: parent
                visible: !root.isCreate && root.specialWindowCount > 0
                width: root.contentWidth
                height: root.contentHeight
                clip: true

                Repeater {
                    model: ScriptModel { values: root.specialWindows ?? [] }

                    delegate: WindowCard {
                        id: specialWindow
                        required property var modelData
                        required property int index

                        property var address: `0x${modelData.HyprlandToplevel.address}`
                        property int monitorId: windowData?.monitor
                        property var monitor: HyprlandData.monitors.find(m => m.id === monitorId)

                        windowData: root.host.windowByAddress[address]
                        toplevel: modelData
                        monitorData: monitor
                        widgetMonitorData: root.host.monitorData
                        scale: root.host.scale
                        availableWorkspaceWidth: root.contentWidth
                        availableWorkspaceHeight: root.contentHeight
                        positionBaseX: Number.isFinite(root.specialGeometry?.x)
                            ? root.specialGeometry.x
                            : ((monitor?.x ?? 0) + (monitor?.reserved?.[0] ?? 0))
                        positionBaseY: Number.isFinite(root.specialGeometry?.y)
                            ? root.specialGeometry.y
                            : ((monitor?.y ?? 0) + (monitor?.reserved?.[1] ?? 0))
                        geometryScaleX: root.fitScale / root.host.scale
                        geometryScaleY: root.fitScale / root.host.scale
                        xOffset: 0
                        yOffset: 0
                        widgetMonitorId: root.host.monitor.id
                        recaptureToken: root.host.previewRecaptureToken
                        animateSize: false
                        interactive: true
                        showChrome: false
                        dragLayer: root.host.windowDragLayer
                        dragRoot: root.host
                        homeParent: specialContent
                        homeZ: root.host.specialWindowZ(windowData)
                        z: root.host.specialWindowZ(windowData)

                        onActivated: (addr) => OverviewService.activateWindow(addr)
                        onMiddleClicked: (addr) => OverviewService.closeWindow(addr)
                        onDragStarted: root.host.beginDrag(specialWindow)
                        onDragFinished: root.host.finishDrag(specialWindow)
                    }
                }
            }

            // Signo "+" para el engranaje de crear
            Text {
                anchors.centerIn: parent
                visible: root.isCreate
                text: root.isDropTarget ? "Soltar" : "+"
                font.family: AppTheme.fontMono
                font.pixelSize: root.isDropTarget ? AppTheme.fontSmall : Math.round(root.imgD * 0.42)
                font.weight: Font.Bold
                color: root.isDropTarget ? AppTheme.accent : AppTheme.textSecondary
            }

            // Nombre del special cuando está vacío
            Text {
                anchors.centerIn: parent
                visible: !root.isCreate && root.specialWindowCount === 0
                width: parent.width - 8
                text: root.specialName
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                wrapMode: Text.Wrap
                maximumLineCount: 2
                font.family: AppTheme.fontMono
                font.pixelSize: AppTheme.fontSmall
                font.weight: Font.DemiBold
                color: Qt.alpha(AppTheme.fg, 0.55)
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: (root.isActive || root.isDropTarget) ? 2 : 1
            border.color: root.isDropTarget
                ? AppTheme.accent
                : (root.isActive ? Qt.alpha(AppTheme.accent, 0.85) : Qt.alpha(GearStyle.rimLight, 0.35))
        }
    }

    // ---- Etiqueta ----
    Text {
        x: 0
        y: root.size + 4
        width: root.size
        height: root.labelHeight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: root.isCreate ? "Nuevo" : root.specialName
        elide: Text.ElideRight
        font.family: AppTheme.fontMono
        font.pixelSize: AppTheme.fontSmall
        font.weight: (root.isActive || root.isDropTarget) ? Font.Bold : Font.Normal
        color: root.isDropTarget ? AppTheme.accent
            : (root.isActive ? AppTheme.accent : AppTheme.textSecondary)
    }

    HoverHandler {
        id: hoverHandler
    }

    DropArea {
        anchors.fill: parent
        onEntered: root.dropEntered()
        onExited: root.dropExited()
        onDropped: (drop) => root.dropped(drop)
    }
}
