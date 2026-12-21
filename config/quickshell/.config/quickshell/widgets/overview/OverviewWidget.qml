// widgets/overview/OverviewWidget.qml
// Contenido del workspace overview: panel mecánico con cabecera de engranaje,
// cuadrícula 2×5 de placas con engranaje grabado, ventanas encima, franja de
// special workspaces como mini-engranajes, selección por teclado/rueda y
// drag & drop.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

import qs.globals
import qs.services
import qs.widgets.overview

Item {
    id: root
    required property var panelWindow
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(panelWindow.screen)
    readonly property var toplevels: ToplevelManager.toplevels
    readonly property int workspacesShown: AppTheme.overviewRows * AppTheme.overviewColumns
    readonly property int effectiveActiveWorkspaceId: Math.max(1, Math.min(100, monitor?.activeWorkspace?.id ?? 1))
    readonly property int groupStart: root.workspaceGroup * root.workspacesShown + 1
    readonly property int groupEnd: root.groupStart + root.workspacesShown - 1
    readonly property int maxWorkspaceGroup: 9

    property bool monitorIsFocused: (Hyprland.focusedMonitor?.name == monitor?.name)
    property var windowByAddress: HyprlandData.windowByAddress
    property var workspaceIds: HyprlandData.workspaceIds
    property var monitorData: HyprlandData.monitors.find(m => m.id === root.monitor?.id)
    property real scale: AppTheme.overviewScale
    property color activeBorderColor: AppTheme.accent

    // Selección (cursor del teclado). No cambia de workspace hasta Enter/clic.
    property int workspaceGroup: Math.floor((root.effectiveActiveWorkspaceId - 1) / root.workspacesShown)
    property int selectedWorkspaceId: root.effectiveActiveWorkspaceId
    property string selectedWindowAddress: ""

    // Drag & drop
    property bool draggingActive: false
    property string draggingAddress: ""
    property int draggingFromWorkspace: -1
    property int draggingTargetWorkspace: -1
    property string draggingTargetSpecialWorkspace: ""
    property int previewRecaptureToken: 0

    readonly property bool showSpecialWorkspaces: AppTheme.overviewShowSpecialWorkspaces
    readonly property real workspaceSpacing: AppTheme.overviewSpacing
    // Capa superior para arrastrar ventanas de specials fuera de su recorte.
    readonly property alias windowDragLayer: windowDragLayerItem
    readonly property real panelOpacity: Math.max(0, Math.min(1, AppTheme.overviewPanelOpacity))
    readonly property bool previewsEnabled: AppTheme.overviewPreviewsEnabled

    // ───── Geometría del panel ─────
    readonly property real monLogicalWidth: ((root.monitor?.width ?? 1920) / (root.monitor?.scale ?? 1))
    readonly property real monLogicalHeight: ((root.monitor?.height ?? 1080) / (root.monitor?.scale ?? 1))
    readonly property bool rotated: ((root.monitor?.transform ?? 0) % 2) === 1
    readonly property real monWidth: root.rotated ? root.monLogicalHeight : root.monLogicalWidth
    readonly property real monHeight: root.rotated ? root.monLogicalWidth : root.monLogicalHeight
    readonly property real reservedLeft: root.monitorData?.reserved?.[0] ?? 0
    readonly property real reservedRight: root.monitorData?.reserved?.[2] ?? 0
    readonly property real reservedTop: root.monitorData?.reserved?.[1] ?? 0
    readonly property real reservedBottom: root.monitorData?.reserved?.[3] ?? 0
    readonly property real workspaceImplicitWidth: Math.max(80, Math.round((root.monWidth - root.reservedLeft - root.reservedRight) * root.scale))
    readonly property real workspaceImplicitHeight: Math.max(60, Math.round((root.monHeight - root.reservedTop - root.reservedBottom) * root.scale))
    readonly property real gridWidth: AppTheme.overviewColumns * root.workspaceImplicitWidth
                                          + (AppTheme.overviewColumns - 1) * root.workspaceSpacing
    readonly property real tileRadius: Math.max(8, Math.min(AppTheme.radiusLarge, Math.min(root.workspaceImplicitWidth, root.workspaceImplicitHeight) * 0.14))

    // ───── Special workspaces ─────
    readonly property var allWorkspaces: HyprlandData.allWorkspaces
    readonly property string createSpecialWorkspaceTarget: "__create_special_workspace__"
    readonly property real specialTileSize: AppTheme.overviewSpecialGearSize
    readonly property real specialTileHeight: root.specialTileSize + 4 + Math.max(16, AppTheme.fontSmall + 6)
    readonly property real specialStripPadding: 12
    readonly property real specialStripTitleHeight: AppTheme.fontSmall
    readonly property real specialStripTitleGap: 8
    readonly property real specialFlowGap: 12

    readonly property var monitorSpecialWorkspaceNames: {
        const names = [];
        for (const ws of (root.allWorkspaces ?? [])) {
            const name = `${ws?.name ?? ""}`;
            if (!name.startsWith("special:")) continue;
            if (`${ws?.monitor ?? ""}` !== `${root.monitor?.name ?? ""}`) continue;
            names.push(name.slice(8));
        }
        return names;
    }

    readonly property var specialWorkspaceNamesFromWindows: {
        const names = [];
        for (const addr in root.windowByAddress) {
            const win = root.windowByAddress[addr];
            if ((win?.monitor ?? -1) !== (root.monitor?.id ?? -1)) continue;
            const wsName = `${win?.workspace?.name ?? ""}`;
            if (!wsName.startsWith("special:")) continue;
            names.push(wsName.slice(8));
        }
        return names;
    }

    readonly property var visibleSpecialWorkspaces: {
        if (!root.showSpecialWorkspaces) return [];
        const out = [];
        const pushUnique = (value) => {
            const cleaned = `${value ?? ""}`.trim();
            if (cleaned.length === 0 || out.includes(cleaned)) return;
            out.push(cleaned);
        };
        for (const ws of WorkspacesService.visibleWorkspaces) {
            if (ws === "special") pushUnique("magic");
        }
        for (const name of root.monitorSpecialWorkspaceNames) pushUnique(name);
        for (const name of root.specialWorkspaceNamesFromWindows) pushUnique(name);
        return out;
    }

    readonly property string activeSpecialWorkspaceName: {
        const sw = root.monitorData?.specialWorkspace;
        const name = `${sw?.name ?? ""}`;
        return name.startsWith("special:") ? name.slice(8) : "";
    }

    // ───── Filas visibles y celdas ─────
    property var rowsWithContent: {
        if (!AppTheme.overviewHideEmptyRows) return null;
        const rows = new Set();
        const first = root.groupStart;
        const last = root.groupEnd;
        const mark = (id) => {
            if (Number.isFinite(id) && id >= first && id <= last)
                rows.add(root.getWorkspaceRow(id));
        };
        mark(root.effectiveActiveWorkspaceId);
        mark(root.selectedWorkspaceId);
        if (root.draggingTargetWorkspace >= 0) mark(root.draggingTargetWorkspace);
        for (const addr in root.windowByAddress) {
            const win = root.windowByAddress[addr];
            if (!win || root.isSpecialWorkspace(win)) continue;
            mark(win.workspace?.id);
        }
        if (rows.size === 0) rows.add(0);
        return rows;
    }

    readonly property var visibleRowIndices: {
        const out = [];
        if (!AppTheme.overviewHideEmptyRows) {
            for (let i = 0; i < AppTheme.overviewRows; ++i) out.push(i);
            return out;
        }
        const rows = root.rowsWithContent;
        for (let i = 0; i < AppTheme.overviewRows; ++i) {
            if (rows instanceof Set && rows.has(i)) out.push(i);
        }
        if (out.length === 0) out.push(0);
        return out;
    }

    readonly property var gridCells: {
        const out = [];
        for (let vi = 0; vi < root.visibleRowIndices.length; ++vi) {
            const row = root.visibleRowIndices[vi];
            for (let col = 0; col < AppTheme.overviewColumns; ++col) {
                out.push({
                    wsId: root.groupStart + row * AppTheme.overviewColumns + col,
                    row: row,
                    col: col,
                    visRow: vi
                });
            }
        }
        return out;
    }

    readonly property real gridHeight: root.visibleRowIndices.length * root.workspaceImplicitHeight
                                        + Math.max(0, root.visibleRowIndices.length - 1) * root.workspaceSpacing
    readonly property real contentWidth: Math.max(root.gridWidth, 420)
    readonly property int groupWindowCount: root.groupWindows.length

    // ───── Ventanas del grupo visible ─────
    readonly property var groupWindows: {
        const minWs = root.groupStart;
        const maxWs = root.groupEnd;
        const list = [];
        for (const toplevel of (ToplevelManager.toplevels.values ?? [])) {
            if (!toplevel?.HyprlandToplevel) continue;
            const address = `0x${toplevel.HyprlandToplevel.address}`;
            const win = root.windowByAddress[address];
            if (!win || root.isSpecialWorkspace(win)) continue;
            const wsId = win.workspace?.id;
            if (!(wsId >= minWs && wsId <= maxWs)) continue;
            list.push(toplevel);
        }
        return list.sort((a, b) => {
            const addrA = `0x${a?.HyprlandToplevel?.address ?? ""}`;
            const addrB = `0x${b?.HyprlandToplevel?.address ?? ""}`;
            const winA = root.windowByAddress[addrA];
            const winB = root.windowByAddress[addrB];
            if (winA?.pinned !== winB?.pinned) return winA?.pinned ? 1 : -1;
            if (winA?.floating !== winB?.floating) return winA?.floating ? 1 : -1;
            return (winB?.focusHistoryID ?? 0) - (winA?.focusHistoryID ?? 0);
        });
    }

    implicitWidth: root.contentWidth + AppTheme.overviewPanelPadding * 2
    implicitHeight: contentLayout.implicitHeight + AppTheme.overviewPanelPadding * 2

    Component.onCompleted: {
        root.workspaceGroup = Math.floor((root.effectiveActiveWorkspaceId - 1) / root.workspacesShown);
        root.selectedWorkspaceId = root.effectiveActiveWorkspaceId;
        root.selectedWindowAddress = "";
    }

    // En modo "event" pedimos recapturar las previews cuando cambian las ventanas.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!OverviewService.overviewOpen || !root.previewsEnabled)
                return;
            if (AppTheme.overviewPreviewMode !== "event")
                return;
            const eventName = `${event?.name ?? event?.event ?? event?.type ?? ""}`;
            if (["closewindow", "openwindow", "movewindow", "movewindowv2", "windowtitle"].includes(eventName))
                root.previewRecaptureToken += 1;
        }
    }

    // ───── Helpers de geometría / datos ─────
    function getWorkspaceRow(workspaceId) {
        if (!Number.isFinite(workspaceId)) return 0;
        return Math.floor((workspaceId - 1) / AppTheme.overviewColumns) % AppTheme.overviewRows;
    }

    function getWorkspaceColumn(workspaceId) {
        if (!Number.isFinite(workspaceId)) return 0;
        return (workspaceId - 1) % AppTheme.overviewColumns;
    }

    function visibleRowIndex(rowIndex) {
        const idx = root.visibleRowIndices.indexOf(rowIndex);
        return idx >= 0 ? idx : 0;
    }

    function cellX(wsId) {
        return root.getWorkspaceColumn(wsId) * (root.workspaceImplicitWidth + root.workspaceSpacing);
    }

    function cellY(wsId) {
        const row = root.getWorkspaceRow(wsId);
        return root.visibleRowIndex(row) * (root.workspaceImplicitHeight + root.workspaceSpacing);
    }

    function isSpecialWorkspace(windowData) {
        const wsName = `${windowData?.workspace?.name ?? ""}`;
        return wsName.startsWith("special:");
    }

    function specialWorkspaceName(windowData) {
        const wsName = `${windowData?.workspace?.name ?? ""}`;
        return wsName.startsWith("special:") ? wsName.slice(8) : "";
    }

    function nextSpecialWorkspaceName() {
        const taken = new Set();
        for (const name of root.visibleSpecialWorkspaces)
            taken.add(`${name ?? ""}`.trim().toLowerCase());
        const base = "stash";
        if (!taken.has(base)) return base;
        let index = 2;
        while (taken.has(`${base}-${index}`)) index += 1;
        return `${base}-${index}`;
    }

    // Orden de apilado: pinned > floating > foco reciente.
    function specialWindowZ(win) {
        const pinned = win?.pinned ? 200000 : 0;
        const floating = win?.floating ? 100000 : 0;
        const focus = 10000 - (win?.focusHistoryID ?? 9999);
        return pinned + floating + focus;
    }

    // Caja que agrupa las ventanas de un special workspace (para ajustar la escala).
    function specialWorkspaceGeometry(name, monitorId) {
        const trimmedName = `${name ?? ""}`.trim();
        const currentMonitorId = monitorId ?? -1;
        let minX = null, minY = null, maxX = null, maxY = null;
        for (const addr in root.windowByAddress) {
            const win = root.windowByAddress[addr];
            if ((win?.monitor ?? -1) !== currentMonitorId) continue;
            if (root.specialWorkspaceName(win) !== trimmedName) continue;
            const atX = win?.at?.[0];
            const atY = win?.at?.[1];
            const width = win?.size?.[0];
            const height = win?.size?.[1];
            if (!Number.isFinite(atX) || !Number.isFinite(atY)) continue;
            if (!Number.isFinite(width) || !Number.isFinite(height)) continue;
            minX = minX === null ? atX : Math.min(minX, atX);
            minY = minY === null ? atY : Math.min(minY, atY);
            maxX = maxX === null ? (atX + width) : Math.max(maxX, atX + width);
            maxY = maxY === null ? (atY + height) : Math.max(maxY, atY + height);
        }
        return {
            x: minX,
            y: minY,
            width: (minX !== null && maxX !== null) ? Math.max(1, maxX - minX) : null,
            height: (minY !== null && maxY !== null) ? Math.max(1, maxY - minY) : null
        };
    }

    function specialIsActive(name) {
        return root.activeSpecialWorkspaceName === `${name ?? ""}`.trim();
    }

    // ───── Modelo de selección ─────
    function setSelectedWorkspace(id, clearWindow) {
        if (!Number.isFinite(id) || id < 1 || id > 100) return;
        const group = Math.floor((id - 1) / root.workspacesShown);
        if (group !== root.workspaceGroup)
            root.workspaceGroup = group;
        root.selectedWorkspaceId = id;
        if (clearWindow !== false)
            root.selectedWindowAddress = "";
    }

    function moveSelection(dCol, dRow) {
        const col = root.getWorkspaceColumn(root.selectedWorkspaceId);
        const row = root.getWorkspaceRow(root.selectedWorkspaceId);
        let nextCol = col;
        let nextRow = row;
        if (dCol !== 0) {
            nextCol = (col + dCol + AppTheme.overviewColumns) % AppTheme.overviewColumns;
        }
        if (dRow !== 0) {
            // Navega por todas las filas, no sólo por las visibles: al entrar
            // en una fila vacía oculta, la selección la vuelve a mostrar.
            nextRow = (row + dRow + AppTheme.overviewRows) % AppTheme.overviewRows;
        }
        const targetId = root.groupStart + nextRow * AppTheme.overviewColumns + nextCol;
        root.setSelectedWorkspace(targetId, true);
    }

    function moveSelectionLinear(delta) {
        if (!delta) return;
        const idx = Math.max(0, Math.min(root.workspacesShown - 1, root.selectedWorkspaceId - root.groupStart));
        const next = (idx + delta + root.workspacesShown) % root.workspacesShown;
        root.setSelectedWorkspace(root.groupStart + next, true);
    }

    function windowAddressesInWorkspace(wsId) {
        const list = [];
        for (const addr in root.windowByAddress) {
            const win = root.windowByAddress[addr];
            if (!win || root.isSpecialWorkspace(win)) continue;
            if (win.workspace?.id !== wsId) continue;
            if (win.mapped === false) continue;
            list.push(addr);
        }
        return list.sort((a, b) => {
            const wa = root.windowByAddress[a];
            const wb = root.windowByAddress[b];
            const ay = wa?.at?.[1] ?? 0;
            const by = wb?.at?.[1] ?? 0;
            if (ay !== by) return ay - by;
            const ax = wa?.at?.[0] ?? 0;
            const bx = wb?.at?.[0] ?? 0;
            if (ax !== bx) return ax - bx;
            return `${a}`.localeCompare(`${b}`);
        });
    }

    function cycleWindows(dir) {
        const wsId = root.selectedWorkspaceId;
        const list = root.windowAddressesInWorkspace(wsId);
        if (list.length === 0) {
            // Sin ventanas: avanzar la selección al workspace siguiente/anterior.
            root.moveSelectionLinear(dir > 0 ? 1 : -1);
            return;
        }
        const currentIdx = list.indexOf(root.selectedWindowAddress);
        let nextIdx;
        if (currentIdx < 0)
            nextIdx = dir > 0 ? 0 : list.length - 1;
        else
            nextIdx = (currentIdx + dir + list.length) % list.length;
        root.selectedWindowAddress = list[nextIdx];
    }

    function changeGroup(delta) {
        const nextGroup = Math.max(0, Math.min(root.maxWorkspaceGroup, root.workspaceGroup + delta));
        if (nextGroup === root.workspaceGroup) return;
        root.workspaceGroup = nextGroup;
        root.selectedWorkspaceId = root.groupStart;
        root.selectedWindowAddress = "";
    }

    function handleKey(event) {
        const key = event.key;
        if (key === Qt.Key_Escape) {
            if (root.selectedWindowAddress !== "") {
                root.selectedWindowAddress = "";
                return true;
            }
            OverviewService.close();
            return true;
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
            if (root.selectedWindowAddress !== "" && root.windowByAddress[root.selectedWindowAddress]) {
                OverviewService.activateWindow(root.selectedWindowAddress);
            } else {
                OverviewService.activateWorkspace(root.selectedWorkspaceId);
            }
            return true;
        }
        if (key === Qt.Key_Left || key === Qt.Key_H) {
            root.moveSelection(-1, 0);
            return true;
        }
        if (key === Qt.Key_Right || key === Qt.Key_L) {
            root.moveSelection(1, 0);
            return true;
        }
        if (key === Qt.Key_Up || key === Qt.Key_K) {
            root.moveSelection(0, -1);
            return true;
        }
        if (key === Qt.Key_Down || key === Qt.Key_J) {
            root.moveSelection(0, 1);
            return true;
        }
        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            const backwards = key === Qt.Key_Backtab || ((event.modifiers & Qt.ShiftModifier) !== 0);
            root.cycleWindows(backwards ? -1 : 1);
            return true;
        }
        if (key === Qt.Key_PageUp) {
            root.changeGroup(-1);
            return true;
        }
        if (key === Qt.Key_PageDown) {
            root.changeGroup(1);
            return true;
        }
        if (key === Qt.Key_Home) {
            root.workspaceGroup = Math.floor((root.effectiveActiveWorkspaceId - 1) / root.workspacesShown);
            root.selectedWorkspaceId = root.effectiveActiveWorkspaceId;
            root.selectedWindowAddress = "";
            return true;
        }
        if (key >= Qt.Key_1 && key <= Qt.Key_9) {
            const position = key - Qt.Key_0;
            if (position <= root.workspacesShown)
                root.setSelectedWorkspace(root.groupStart + position - 1, true);
            return true;
        }
        if (key === Qt.Key_0) {
            if (root.workspacesShown >= 10)
                root.setSelectedWorkspace(root.groupStart + 9, true);
            return true;
        }
        return false;
    }

    // ───── Drag & drop ─────
    function beginDrag(card) {
        root.draggingActive = true;
        root.draggingAddress = card.windowData?.address ?? "";
        root.draggingFromWorkspace = card.windowData?.workspace?.id ?? -1;
        root.draggingTargetWorkspace = -1;
        root.draggingTargetSpecialWorkspace = "";
        OverviewService.interacting = true;
    }

    function setDropTargetWorkspace(id) {
        if (!root.draggingActive) return;
        root.draggingTargetSpecialWorkspace = "";
        root.draggingTargetWorkspace = id;
    }

    function clearDropTargetWorkspace(id) {
        if (root.draggingTargetWorkspace === id)
            root.draggingTargetWorkspace = -1;
    }

    function setDropTargetSpecial(name) {
        if (!root.draggingActive) return;
        root.draggingTargetWorkspace = -1;
        root.draggingTargetSpecialWorkspace = name;
    }

    function clearDropTargetSpecial(name) {
        if (root.draggingTargetSpecialWorkspace === name)
            root.draggingTargetSpecialWorkspace = "";
    }

    function finishDrop(drop, targetWs, targetSpecial) {
        if (!root.draggingActive) return;
        const source = drop?.source;
        if (!source || !source.windowData) return;
        root.finishDrag(source, targetWs, targetSpecial);
    }

    function finishDrag(card, explicitTargetWs, explicitTargetSpecial) {
        if (!root.draggingActive) return;
        const addr = card.windowData?.address ?? root.draggingAddress;
        const sourceWs = card.windowData?.workspace?.id ?? root.draggingFromWorkspace;
        const sourceSpecial = root.specialWorkspaceName(card.windowData);
        const targetWs = explicitTargetWs !== undefined ? explicitTargetWs : root.draggingTargetWorkspace;
        const targetSpecial = explicitTargetSpecial !== undefined ? explicitTargetSpecial : root.draggingTargetSpecialWorkspace;

        root.draggingActive = false;
        root.draggingAddress = "";
        root.draggingFromWorkspace = -1;
        root.draggingTargetWorkspace = -1;
        root.draggingTargetSpecialWorkspace = "";
        OverviewService.interacting = false;
        if (card.returnToHomeParent)
            card.returnToHomeParent();
        card.resetDrag();

        if (!addr) return;
        if (targetSpecial === root.createSpecialWorkspaceTarget) {
            OverviewService.moveToSpecial(addr, root.nextSpecialWorkspaceName());
        } else if (targetSpecial !== "" && targetSpecial !== sourceSpecial) {
            OverviewService.moveToSpecial(addr, targetSpecial);
        } else if (targetWs >= 1 && targetWs !== sourceWs) {
            OverviewService.moveToWorkspace(addr, targetWs);
            root.setSelectedWorkspace(targetWs, true);
        }
    }

    // ════════════════════════════════════════════════════════════
    // PANEL
    // ════════════════════════════════════════════════════════════
    Rectangle {
        id: overviewBackground
        anchors.fill: parent
        radius: Math.max(14, AppTheme.radiusLarge + AppTheme.overviewPanelPadding * 0.5)
        clip: true
        color: Qt.alpha(AppTheme.bg, root.panelOpacity)
        border.width: 1
        border.color: Qt.alpha(GearStyle.rimLight, 0.38)

        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Qt.alpha(Qt.lighter(AppTheme.bg, 1.08), root.panelOpacity)
            }
            GradientStop {
                position: 0.55
                color: Qt.alpha(AppTheme.bg, root.panelOpacity)
            }
            GradientStop {
                position: 1.0
                color: Qt.alpha(GearStyle.shadow, Math.min(1, root.panelOpacity + 0.02))
            }
        }

        // Decoración mecánica (marca de agua + engranajes de esquina).
        OverviewCornerGears {
            anchors.fill: parent
            z: 0
        }

        // Evita que los clicks sobre el panel lleguen al outsideClickCatcher.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: (mouse) => mouse.accepted = true
        }

        ColumnLayout {
            id: contentLayout
            anchors.centerIn: parent
            width: root.contentWidth
            spacing: root.workspaceSpacing + 6
            z: 1

            OverviewHeader {
                Layout.fillWidth: true
                selectedNumber: root.selectedWorkspaceId
                activeNumber: root.effectiveActiveWorkspaceId
                groupStart: root.groupStart
                groupEnd: root.groupEnd
                windowCount: root.groupWindowCount
                monitorName: `${root.monitor?.name ?? ""}`
            }

            Item {
                id: gridLayer
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: root.gridWidth
                Layout.preferredHeight: root.gridHeight

                Grid {
                    id: workspaceGrid
                    anchors.fill: parent
                    columns: AppTheme.overviewColumns
                    rowSpacing: root.workspaceSpacing
                    columnSpacing: root.workspaceSpacing

                    Repeater {
                        model: root.gridCells

                        delegate: WorkspaceTile {
                            id: tile
                            required property var modelData

                            width: root.workspaceImplicitWidth
                            workspaceId: modelData.wsId
                            height: root.workspaceImplicitHeight
                            isActive: tile.workspaceId === root.effectiveActiveWorkspaceId
                            isSelected: tile.workspaceId === root.selectedWorkspaceId
                            isDropTarget: root.draggingTargetWorkspace === tile.workspaceId
                            transformOrigin: Item.Center
                            scale: tile.isSelected ? AppTheme.overviewSelectedScale : 1.0
                            z: tile.isSelected ? 4 : 1

                            Behavior on scale {
                                enabled: AppTheme.overviewAnimations
                                NumberAnimation {
                                    duration: AppTheme.overviewAnimFast
                                    easing.type: Easing.OutCubic
                                }
                            }

                            onActivated: OverviewService.activateWorkspace(tile.workspaceId)
                            onDropEntered: root.setDropTargetWorkspace(tile.workspaceId)
                            onDropExited: root.clearDropTargetWorkspace(tile.workspaceId)
                            onDropped: (drop) => root.finishDrop(drop, tile.workspaceId, "")
                        }
                    }
                }

                // Capa de ventanas (encima de las placas) y aros/badges (encima
                // de las ventanas para que nunca queden tapados).
                Item {
                    id: windowLayer
                    anchors.fill: parent
                    z: 2

                    Repeater {
                        model: ScriptModel { values: root.groupWindows }

                        delegate: WindowCard {
                            id: window
                            required property var modelData
                            required property int index

                            property string address: `0x${window.modelData.HyprlandToplevel.address}`
                            property var windowMonitor: HyprlandData.monitors.find(m => m.id === windowData?.monitor)

                            windowData: root.windowByAddress[window.address]
                            toplevel: window.modelData
                            monitorData: window.windowMonitor
                            widgetMonitorData: root.monitorData
                            scale: root.scale
                            availableWorkspaceWidth: root.workspaceImplicitWidth
                            availableWorkspaceHeight: root.workspaceImplicitHeight
                            widgetMonitorId: root.monitor?.id ?? 0
                            recaptureToken: root.previewRecaptureToken
                            dragRoot: root
                            xOffset: root.cellX(windowData?.workspace?.id)
                            yOffset: root.cellY(windowData?.workspace?.id)
                            selected: root.selectedWindowAddress === (windowData?.address ?? window.address)
                            z: (root.draggingActive && windowData?.address === root.draggingAddress) ? 1000 : (10 + index)

                            onActivated: (addr) => OverviewService.activateWindow(addr)
                            onMiddleClicked: (addr) => {
                                OverviewService.closeWindow(addr);
                                if (root.selectedWindowAddress === addr)
                                    root.selectedWindowAddress = "";
                            }
                            onDragStarted: root.beginDrag(window)
                            onDragFinished: root.finishDrag(window)
                        }
                    }

                    Repeater {
                        model: root.gridCells

                        delegate: WorkspaceOverlay {
                            id: overlay
                            required property var modelData

                            workspaceId: modelData.wsId
                            x: root.cellX(modelData.wsId)
                            y: root.cellY(modelData.wsId)
                            width: root.workspaceImplicitWidth
                            height: root.workspaceImplicitHeight
                            scale: modelData.wsId === root.selectedWorkspaceId
                                ? AppTheme.overviewSelectedScale : 1.0
                            transformOrigin: Item.Center
                            z: 500
                            isActive: modelData.wsId === root.effectiveActiveWorkspaceId
                            isSelected: modelData.wsId === root.selectedWorkspaceId
                        }
                    }
                }
            }

            // ───── Franja de special workspaces ─────
            Item {
                id: specialSection
                visible: root.showSpecialWorkspaces
                Layout.fillWidth: true
                Layout.preferredHeight: specialSection.visible ? specialPlate.implicitHeight : 0

                Rectangle {
                    id: specialPlate
                    width: parent.width
                    implicitHeight: specialFlow.implicitHeight + root.specialStripPadding * 2
                                     + root.specialStripTitleHeight + root.specialStripTitleGap
                    radius: Math.max(10, AppTheme.radiusLarge)
                    color: Qt.alpha(Qt.lighter(AppTheme.bg, 1.06), Math.max(0, Math.min(1, AppTheme.overviewWorkspaceOpacity)))
                    border.width: 1
                    border.color: Qt.alpha(GearStyle.rimLight, 0.28)

                    Text {
                        x: root.specialStripPadding
                        y: root.specialStripPadding
                        text: "SPECIAL WORKSPACES"
                        font.family: AppTheme.fontMono
                        font.pixelSize: AppTheme.fontSmall
                        font.weight: Font.Bold
                        font.letterSpacing: 1.4
                        color: AppTheme.textSecondary
                    }

                    Flow {
                        id: specialFlow
                        x: root.specialStripPadding
                        y: root.specialStripPadding + root.specialStripTitleHeight + root.specialStripTitleGap
                        width: Math.max(1, specialPlate.width - root.specialStripPadding * 2)
                        spacing: root.specialFlowGap

                        Repeater {
                            model: root.visibleSpecialWorkspaces

                            delegate: SpecialGear {
                                required property string modelData
                                specialName: modelData
                                host: root
                                isActive: root.specialIsActive(modelData)
                                isDropTarget: root.draggingTargetSpecialWorkspace === modelData
                                onActivated: OverviewService.activateSpecial(specialName)
                                onDropEntered: root.setDropTargetSpecial(specialName)
                                onDropExited: root.clearDropTargetSpecial(specialName)
                                onDropped: (drop) => root.finishDrop(drop, -1, modelData)
                            }
                        }

                        SpecialGear {
                            host: root
                            isCreate: true
                            isDropTarget: root.draggingTargetSpecialWorkspace === root.createSpecialWorkspaceTarget
                            onActivated: OverviewService.activateSpecial(root.nextSpecialWorkspaceName())
                            onDropEntered: root.setDropTargetSpecial(root.createSpecialWorkspaceTarget)
                            onDropExited: root.clearDropTargetSpecial(root.createSpecialWorkspaceTarget)
                            onDropped: (drop) => root.finishDrop(drop, -1, root.createSpecialWorkspaceTarget)
                        }
                    }
                }
            }
        }

        // Capa de drag por encima de todo el panel (ventanas de specials).
        Item {
            id: windowDragLayerItem
            anchors.fill: parent
            z: 20
        }
    }

    // Rueda del ratón: mueve el cursor de selección en orden de lectura.
    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (event) => {
            if (OverviewService.interacting) return;
            const deltaY = event.angleDelta.y;
            if (!deltaY) return;
            root.moveSelectionLinear(deltaY > 0 ? -1 : 1);
            event.accepted = true;
        }
    }
}
