// services/OverviewService.qml
// Estado global del workspace overview + todos los dispatchers de Hyprland.
// Nota: Quickshell v0.3.0 calcula usingLua a partir de `hyprctl j/status`,
// endpoint que no existe en Hyprland 0.56 (devuelve "unknown request"), así
// que usingLua siempre es false aunque Hyprland corra en modo Lua. Los
// dispatchers se escriben en sintaxis Lua, que es la que funciona (igual que
// en WorkspacesService).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    property bool overviewOpen: false
    // Verdadero mientras se arrastra una ventana dentro del overview: la
    // pérdida de foco no debe cerrarlo a mitad del drag.
    property bool interacting: false

    function open() {
        root.interacting = false
        root.overviewOpen = true
    }
    function close() {
        root.interacting = false
        root.overviewOpen = false
    }
    function toggle() {
        if (root.overviewOpen) root.close()
        else root.open()
    }

    // Activar = despachar el foco y cerrar el overview. El orden importa:
    // primero se enfoca el destino y luego se baja la capa para que el foco
    // vuelva a la ventana/workspace correcto.
    function activateWorkspace(id) {
        root.focusWorkspace(id)
        root.close()
    }

    function activateWindow(address) {
        root.focusWindow(address)
        root.close()
    }

    function activateSpecial(name) {
        root.toggleSpecial(name)
        root.close()
    }

    function focusWorkspace(id) {
        Hyprland.dispatch(`hl.dsp.focus({workspace = ${id}})`);
    }

    function focusWindow(address) {
        Hyprland.dispatch(`hl.dsp.focus({window = 'address:${address}'})`);
    }

    function closeWindow(address) {
        Hyprland.dispatch(`hl.dsp.window.close({window = 'address:${address}'})`);
    }

    function moveToWorkspace(address, id) {
        Hyprland.dispatch(`hl.dsp.window.move({workspace = ${id}, follow = false, window = 'address:${address}'})`);
    }

    function moveToSpecial(address, name) {
        Hyprland.dispatch(`hl.dsp.window.move({workspace = 'special:${name}', follow = false, window = 'address:${address}'})`);
    }

    function toggleSpecial(name) {
        Hyprland.dispatch(`hl.dsp.workspace.toggle_special('${name}')`);
    }
}
