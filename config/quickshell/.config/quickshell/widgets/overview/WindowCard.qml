// widgets/overview/WindowCard.qml
// Tarjeta que representa una ventana dentro del overview: preview en vivo
// (ScreencopyView) o badge de icono, chip de título, borde de selección y
// posicionamiento escalado desde la geometría real de la ventana (at/size).
import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.globals
import qs.services

Item {
    id: root

    property var toplevel
    property var windowData
    property var monitorData
    property var widgetMonitorData
    property real scale: AppTheme.overviewScale
    property real availableWorkspaceWidth
    property real availableWorkspaceHeight
    property int widgetMonitorId: 0
    property int recaptureToken: 0
    property real xOffset: 0
    property real yOffset: 0
    property real geometryScaleX: 1
    property real geometryScaleY: 1

    // Reparenting al layer de drag superior (ventanas de special workspaces,
    // que viven recortadas dentro del engranaje).
    property Item dragLayer
    property Item homeParent
    property real homeZ: 0
    // Item estable para convertir la posición del puntero a coordenadas de
    // pantalla/panel aunque la tarjeta se reparente durante el drag.
    property Item dragRoot
    property bool detached: false
    property real detachedX: 0
    property real detachedY: 0

    property bool animateSize: true
    property bool interactive: true
    property bool showChrome: true
    property bool selected: false
    property bool hovered: false
    property bool pressed: false
    property bool dragInProgress: false
    property bool suspendPositionAnimation: false
    property bool initialized: false
    property bool previewCaptureEnabled: true
    property int previewRetryCount: 0

    // Desplazamiento manual durante el drag: mantiene vivos los bindings de
    // x/y (initX/initY) para que la tarjeta siga a los datos de Hyprland.
    property real dragDeltaX: 0
    property real dragDeltaY: 0

    signal dragStarted()
    signal dragFinished()
    signal activated(string address)
    signal middleClicked(string address)

    // Origen de coordenadas: esquina del monitor + barra reservada.
    property real positionBaseX: (monitorData?.x ?? 0) + (monitorData?.reserved?.[0] ?? 0)
    property real positionBaseY: (monitorData?.y ?? 0) + (monitorData?.reserved?.[1] ?? 0)

    // Corrección de proporción cuando el monitor está rotado o escalado.
    readonly property real widthRatio: {
        if (!widgetMonitorData || !monitorData)
            return 1;
        const widgetWidth = (widgetMonitorData.transform % 2 === 1) ? (widgetMonitorData.height ?? 1) : (widgetMonitorData.width ?? 1);
        const sourceWidth = (monitorData.transform % 2 === 1) ? (monitorData.height ?? 1) : (monitorData.width ?? 1);
        const sourceScale = monitorData.scale ?? 1;
        const widgetScale = widgetMonitorData.scale ?? 1;
        return (widgetWidth * sourceScale) / (sourceWidth * widgetScale);
    }
    readonly property real heightRatio: {
        if (!widgetMonitorData || !monitorData)
            return 1;
        const widgetHeight = (widgetMonitorData.transform % 2 === 1) ? (widgetMonitorData.width ?? 1) : (widgetMonitorData.height ?? 1);
        const sourceHeight = (monitorData.transform % 2 === 1) ? (monitorData.width ?? 1) : (monitorData.height ?? 1);
        const sourceScale = monitorData.scale ?? 1;
        const widgetScale = widgetMonitorData.scale ?? 1;
        return (widgetHeight * sourceScale) / (sourceHeight * widgetScale);
    }

    readonly property real initX: Math.max(((windowData?.at?.[0] ?? 0) - root.positionBaseX) * root.scale * geometryScaleX, 0) + xOffset
    readonly property real initY: Math.max(((windowData?.at?.[1] ?? 0) - root.positionBaseY) * root.scale * geometryScaleY, 0) + yOffset
    readonly property real targetWindowWidth: (windowData?.size?.[0] ?? 100) * root.scale * geometryScaleX
    readonly property real targetWindowHeight: (windowData?.size?.[1] ?? 100) * root.scale * geometryScaleY

    readonly property bool previewsEnabled: AppTheme.overviewPreviewsEnabled
    readonly property string previewMode: {
        const mode = `${AppTheme.overviewPreviewMode ?? "live"}`.trim().toLowerCase();
        return (mode === "event" || mode === "snapshot") ? "event" : "live";
    }
    readonly property bool livePreviewEnabled: previewsEnabled && previewMode === "live"

    // Solo capturamos ventanas del monitor del widget y mientras el overview está abierto.
    readonly property bool shouldCapturePreview: {
        if (!OverviewService.overviewOpen || !root.previewsEnabled || !root.toplevel)
            return false;
        return (windowData?.monitor ?? -1) === widgetMonitorId;
    }
    readonly property bool previewVisible: root.shouldCapturePreview && root.previewCaptureEnabled

    // Icono de la aplicación desde su .desktop (por class).
    readonly property var entry: {
        DesktopEntries.applications.values; // re-run cuando cambia el índice de aplicaciones
        return DesktopEntries.heuristicLookup(windowData?.class);
    }
    readonly property string iconName: {
        const raw = `${entry?.icon ?? ""}`.trim();
        const withoutProviderPrefix = raw.replace(/^image:\/\/icon\//, "");
        const withoutQuery = withoutProviderPrefix.split("?")[0].trim();
        return withoutQuery.length > 0 ? withoutQuery : "application-x-executable";
    }
    readonly property var iconPath: Quickshell.iconPath(iconName, "image-missing")
    readonly property string windowTitle: `${windowData?.title ?? windowData?.class ?? ""}`

    readonly property real srcAspect: {
        const w = root.windowData?.size?.[0] ?? 0;
        const h = root.windowData?.size?.[1] ?? 0;
        return (w > 0 && h > 0) ? (w / h) : 1;
    }
    readonly property real cardRadius: Math.max(4, AppTheme.radiusLarge * root.scale)
    readonly property real badgeSize: Math.max(14, Math.min(26, Math.min(root.width, root.height) * 0.26))

    x: (root.detached ? root.detachedX : root.initX) + root.dragDeltaX
    y: (root.detached ? root.detachedY : root.initY) + root.dragDeltaY
    width: Math.min(root.targetWindowWidth, root.availableWorkspaceWidth)
    height: Math.min(root.targetWindowHeight, root.availableWorkspaceHeight)

    // Ocultamos la tarjeta si en su workspace hay una ventana fullscreen.
    visible: {
        const thisWsId = windowData?.workspace?.id;
        const win = windowData;
        if (win && (win.fullscreen ?? 0) > 0) return true;
        if (thisWsId === undefined) return true;
        return !HyprlandData.windowList.some(w =>
            w.workspace?.id === thisWsId && (w.fullscreen ?? 0) > 0 && w.address !== win?.address);
    }

    clip: true
    Component.onCompleted: Qt.callLater(() => root.initialized = true)

    Behavior on x {
        enabled: root.initialized && !root.dragInProgress && !root.suspendPositionAnimation && AppTheme.overviewAnimations
        NumberAnimation { duration: AppTheme.overviewAnimBase; easing.type: Easing.OutCubic }
    }
    Behavior on y {
        enabled: root.initialized && !root.dragInProgress && !root.suspendPositionAnimation && AppTheme.overviewAnimations
        NumberAnimation { duration: AppTheme.overviewAnimBase; easing.type: Easing.OutCubic }
    }
    Behavior on width {
        enabled: root.initialized && root.animateSize && !root.dragInProgress && !root.suspendPositionAnimation && AppTheme.overviewAnimations
        NumberAnimation { duration: AppTheme.overviewAnimBase; easing.type: Easing.OutCubic }
    }
    Behavior on height {
        enabled: root.initialized && root.animateSize && !root.dragInProgress && !root.suspendPositionAnimation && AppTheme.overviewAnimations
        NumberAnimation { duration: AppTheme.overviewAnimBase; easing.type: Easing.OutCubic }
    }

    // Fondo opaco de la tarjeta (siempre visible, también para ventanas de
    // otro monitor que no tienen preview).
    Rectangle {
        anchors.fill: parent
        radius: root.cardRadius
        color: Qt.alpha(AppTheme.color0, 0.94)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(Qt.lighter(AppTheme.color0, 1.10), 0.95) }
            GradientStop { position: 1.0; color: Qt.alpha(AppTheme.color0, 0.95) }
        }
    }

    // En modo "event" recapturamos destruyendo y recreando el ScreencopyView:
    // reutilizar el contexto tras un movewindow deja a Hyprland la sesión
    // screencopy en estado inválido y la tarjeta queda gris sin preview.
    Loader {
        id: windowPreviewLoader
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height * root.srcAspect)
        height: Math.min(parent.height, parent.width / root.srcAspect)
        visible: root.previewVisible
        active: root.previewVisible

        onLoaded: previewWatchdogTimer.restart()

        sourceComponent: ScreencopyView {
            anchors.fill: parent
            captureSource: root.toplevel
            live: root.livePreviewEnabled

            onHasContentChanged: {
                if (hasContent) {
                    root.previewRetryCount = 0;
                } else if (root.previewVisible) {
                    root.retryCapture();
                }
            }
        }
    }

    // Icono grande tenue cuando no hay preview disponible.
    Image {
        anchors.centerIn: parent
        visible: !root.previewVisible
        source: root.iconPath
        sourceSize: Qt.size(128, 128)
        width: Math.max(14, Math.min(root.width, root.height) * 0.46)
        height: width
        opacity: 0.28
    }

    // Badge de icono arriba a la izquierda.
    Rectangle {
        visible: root.showChrome
        x: 5
        y: 5
        width: root.badgeSize
        height: root.badgeSize
        radius: Math.max(3, root.badgeSize * 0.24)
        color: Qt.alpha(AppTheme.bg, 0.84)
        border.width: 1
        border.color: Qt.alpha(GearStyle.rimLight, 0.42)

        Image {
            anchors.fill: parent
            anchors.margins: 3
            source: root.iconPath
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
    }

    // Chip con el título al hacer hover o cuando está seleccionada.
    Rectangle {
        visible: root.showChrome && (root.hovered || root.selected)
                 && root.windowTitle.length > 0 && root.height > 38
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        anchors.bottomMargin: 4
        height: titleText.implicitHeight + 6
        radius: Math.max(3, root.cardRadius - 2)
        color: Qt.alpha(AppTheme.bg, 0.88)
        border.width: 1
        border.color: root.selected
            ? Qt.alpha(AppTheme.accent, 0.55)
            : Qt.alpha(GearStyle.rimLight, 0.28)

        Text {
            id: titleText
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            verticalAlignment: Text.AlignVCenter
            text: root.windowTitle
            elide: Text.ElideRight
            maximumLineCount: 1
            font.family: AppTheme.fontLayout
            font.pixelSize: AppTheme.fontTiny
            color: AppTheme.fg
        }
    }

    // Overlay de estado (hover/pressed) y borde de acento/selección.
    Rectangle {
        z: 20
        anchors.fill: parent
        radius: root.cardRadius
        color: root.selected
            ? Qt.alpha(AppTheme.accent, root.pressed ? 0.20 : 0.08)
            : root.pressed
                ? Qt.alpha(AppTheme.fg, 0.16)
                : root.hovered
                    ? Qt.alpha(AppTheme.fg, 0.08)
                    : "transparent"
        border.width: root.selected ? 2 : (root.hovered ? 1 : 0)
        border.color: root.selected
            ? AppTheme.accent
            : Qt.alpha(AppTheme.color4, 0.75)

        Behavior on color {
            enabled: AppTheme.overviewAnimations
            ColorAnimation { duration: AppTheme.overviewAnimFast }
        }
    }

    Drag.active: dragArea.dragging
    Drag.source: root
    Drag.hotSpot.x: dragArea.pressX
    Drag.hotSpot.y: dragArea.pressY

    MouseArea {
        id: dragArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        property bool dragging: false
        property bool suppressClick: false
        property real pressX: 0
        property real pressY: 0
        property real pressRootX: 0
        property real pressRootY: 0

        onEntered: root.hovered = true
        onExited: root.hovered = false

        onPressed: (mouse) => {
            root.pressed = true;
            if (mouse.button !== Qt.LeftButton) {
                dragArea.dragging = false;
                return;
            }
            dragArea.suppressClick = false;
            dragArea.pressX = mouse.x;
            dragArea.pressY = mouse.y;
            const p = root.mapToItem(root.dragRoot ?? root.parent, mouse.x, mouse.y);
            dragArea.pressRootX = p.x;
            dragArea.pressRootY = p.y;
        }

        onPositionChanged: (mouse) => {
            if (!root.pressed || dragArea.dragging === false) {
                // Solo el botón izquierdo inicia un drag.
                if (!mouse.buttons || !(mouse.buttons & Qt.LeftButton))
                    return;
            }
            if (!(mouse.buttons & Qt.LeftButton))
                return;
            const p = root.mapToItem(root.dragRoot ?? root.parent, mouse.x, mouse.y);
            const dx = p.x - dragArea.pressRootX;
            const dy = p.y - dragArea.pressRootY;
            if (!dragArea.dragging) {
                if (Math.hypot(dx, dy) < 8)
                    return;
                dragArea.dragging = true;
                dragArea.suppressClick = true;
                root.dragInProgress = true;
                root.moveToDragLayer();
                root.dragStarted();
            }
            root.dragDeltaX = dx;
            root.dragDeltaY = dy;
        }

        onReleased: (mouse) => {
            root.pressed = false;
            if (!dragArea.dragging)
                return;
            // Finalizar antes de soltar Drag.active: al desactivarlo Qt emite
            // onExited a los DropArea y se perdería el destino del drop.
            root.dragFinished();
            dragArea.dragging = false;
        }

        onCanceled: {
            root.pressed = false;
            if (dragArea.dragging) {
                dragArea.dragging = false;
                root.dragFinished();
            }
        }

        onClicked: (event) => {
            if (dragArea.suppressClick) {
                dragArea.suppressClick = false;
                event.accepted = true;
                return;
            }
            if (!root.windowData)
                return;
            if (event.button === Qt.LeftButton) {
                root.activated(root.windowData.address);
                event.accepted = true;
            } else if (event.button === Qt.MiddleButton) {
                root.middleClicked(root.windowData.address);
                event.accepted = true;
            }
        }
    }

    // En modo "event" recapturamos las previews cuando cambian las ventanas.
    function refreshCapture() {
        if (!OverviewService.overviewOpen || root.livePreviewEnabled || !root.previewsEnabled)
            return;
        root.previewRetryCount = 0;
        root.restartPreview(AppTheme.overviewPreviewRecaptureDelayMs);
    }

    function restartPreview(delay) {
        if (!root.previewVisible)
            return;
        root.previewCaptureEnabled = false;
        previewResetTimer.interval = Math.max(0, delay);
        previewResetTimer.restart();
    }

    // Hyprland puede rechazar la captura justo tras mover/redimensionar una
    // ventana (la sesión expira con hasContent=false). Reintentamos con backoff.
    function retryCapture() {
        if (!OverviewService.overviewOpen || !root.previewVisible)
            return;
        if (root.previewRetryCount >= 4) {
            root.previewCaptureEnabled = false;
            return;
        }
        root.previewRetryCount += 1;
        const delay = AppTheme.overviewPreviewRecaptureDelayMs * Math.pow(1.8, root.previewRetryCount);
        root.restartPreview(delay);
    }

    function resetDrag() {
        root.dragDeltaX = 0;
        root.dragDeltaY = 0;
        root.dragInProgress = false;
        root.pressed = false;
        dragArea.dragging = false;
    }

    function moveToDragLayer() {
        if (!root.dragLayer || root.parent === root.dragLayer)
            return;
        const mapped = root.mapToItem(root.dragLayer, 0, 0);
        root.suspendPositionAnimation = true;
        root.detachedX = mapped.x;
        root.detachedY = mapped.y;
        root.detached = true;
        root.parent = root.dragLayer;
        Qt.callLater(() => root.suspendPositionAnimation = false);
    }

    function returnToHomeParent() {
        if (!root.detached && root.parent === root.homeParent)
            return;
        if (!root.homeParent)
            return;
        root.suspendPositionAnimation = true;
        root.parent = root.homeParent;
        root.z = root.homeZ;
        root.detached = false;
        Qt.callLater(() => root.suspendPositionAnimation = false);
    }

    Timer {
        id: previewResetTimer
        interval: AppTheme.overviewPreviewRecaptureDelayMs
        repeat: false
        onTriggered: root.previewCaptureEnabled = true
    }

    // Si ScreencopyView falla antes de recibir el primer frame, hasContent se
    // queda en false y no emite cambios; este watchdog relanza la captura.
    Timer {
        id: previewWatchdogTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (!root.previewVisible)
                return;
            const view = windowPreviewLoader.item;
            if (view && !view.hasContent)
                root.retryCapture();
        }
    }

    onRecaptureTokenChanged: {
        if (recaptureToken > 0) {
            root.previewRetryCount = 0;
            root.refreshCapture();
        }
    }
}
