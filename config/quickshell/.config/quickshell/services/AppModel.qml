import QtQuick
import Quickshell
import Quickshell.Io
// services/AppModel.qml
// Datos del launcher Gear: escanea los .desktop (vía scripts/list-apps.sh) y
// mantiene `apps` (TODO, para el anillo y la búsqueda). `offset` es el índice
// en apps (app del foco). Toda la navegación del anillo y el lanzamiento viven
// aquí.
pragma Singleton

Singleton {
    id: root

    // ============================================================
    // CONFIG
    // ============================================================
    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string scriptsDir: homeDir + "/.config/quickshell/scripts"
    // ============================================================
    // ESTADO: apps
    // ============================================================
    property var apps: []
    // [{path, name, icon, exec, keywords, terminal}]
    property bool loaded: false
    property bool loading: false
    // Anillo: todas las apps en modo normal; durante una búsqueda, solo los
    // resultados coincidentes en orden de relevancia.
    property bool searchActive: false
    property var searchResults: []
    readonly property var ringApps: root.searchActive ? root.searchResults : root.apps
    readonly property int ringCount: root.ringApps.length

    // Activa/desactiva la vista filtrada del anillo. Pasar null (o undefined)
    // vuelve a la lista completa de apps.
    function setSearchResults(list) {
        const active = list !== null && list !== undefined;
        root.searchActive = active;
        root.searchResults = active ? list : [];
        root.offset = 0;
    }
    // ============================================================
    // ESTADO: anillo
    // offset ∈ [0, ringCount): app del hub (diente 0). El diente k (0..N-1)
    // muestra ringApps[mod(offset + k, ringCount)].
    // ============================================================
    property int offset: 0
    readonly property int count: root.apps.length
    property Process scanProcess
    property Process launchProcess
    property Process usageProcess

    function mod(a, b) {
        return ((a % b) + b) % b;
    }

    function refresh() {
        if (root.loading)
            return ;

        root.loading = true;
        root.loaded = false;
        scanProcess.command = ["bash", root.scriptsDir + "/list-apps.sh"];
        scanProcess.running = true;
    }

    // Vuelve al inicio del anillo (índice 0): se invoca cada vez que se abre
    // el launcher para que no arranque donde lo dejó la última apertura.
    function resetOffset() {
        root.offset = 0;
    }

    function parseApps(text) {
        const rows = text.split("\n");
        const out = [];
        for (let i = 0; i < rows.length; ++i) {
            const p = rows[i].split("\t");
            if (p.length < 6 || !p[1] || !p[3])
                continue;

            const icon = (p[2] || "").trim();
            out.push({
                "path": p[0],
                "name": p[1],
                "icon": icon || "application-x-executable",
                "exec": p[3],
                "keywords": p[4] || "",
                "terminal": p[5] === "1"
            });
        }
        // NO re-ordenar: `list-apps.sh` ya entrega el orden definitivo
        // (uso desc → nombre asc). Un sort aquí anularía el orden por uso.
        return out;
    }

    // ============================================================
    // ANILLO: navegación (sobre ringApps)
    // ============================================================
    function navigate(delta) {
        if (root.ringCount === 0)
            return ;

        root.offset = root.mod(root.offset + delta, root.ringCount);
    }

    function jump(delta) {
        if (root.ringCount === 0)
            return ;

        root.offset = root.mod(root.offset + delta, root.ringCount);
    }

    // App del hub (la seleccionada / foco).
    function focusApp() {
        if (root.ringCount === 0)
            return null;

        return root.ringApps[root.mod(root.offset, root.ringCount)];
    }

    // App del diente k (0..N-1); k=0 coincide con el hub.
    function appAt(k) {
        if (root.ringCount === 0)
            return null;

        return root.ringApps[root.mod(root.offset + k, root.ringCount)];
    }

    // Índice (en ringApps) asociado a un diente k.
    function indexAt(k) {
        return root.mod(root.offset + k, root.ringCount);
    }

    // Reorienta el anillo para que la app en el índice `idx` (de `apps`, como
    // lo entrega la búsqueda) quede en el hub.
    function alignToIndex(idx) {
        if (idx < 0 || idx >= root.apps.length)
            return ;

        const rx = root.ringApps.indexOf(root.apps[idx]);
        if (rx < 0)
            return ;

        root.offset = rx;
    }

    // ============================================================
    // LANZAR
    // ============================================================
    function launch(entry) {
        if (!entry)
            return ;

        // Lanzamiento DESACOPLADO (startDetached). Un Process "tracked"
        // (running=true) cierra la lectura de stdout/stderr: las apps que
        // escriben mucha salida (Electron/Chromium: Discord, Obsidian, Brave…)
        // morían al primer write por SIGPIPE, gio salía con 0 y el launcher se
        // cerraba sin abrir nada. startDetached lanza con /dev/null y fuera del
        // ciclo de vida de Quickshell: la app sobrevive.
        if (entry.path && entry.path.length > 0) {
            launchProcess.command = ["gio", "launch", entry.path];
            launchProcess.startDetached();
            root.recordUsage(entry.path);
        } else {
            launchProcess.command = ["sh", "-c", "exec " + entry.exec];
            launchProcess.startDetached();
        }
    }

    // Registra el lanzamiento para el orden por uso (fire-and-forget).
    function recordUsage(path) {
        if (!path || path.length === 0)
            return ;
        // Un único Process: si la escritura previa aún corre, descartar la
        // actualización en vez de machacar un proceso en marcha.
        if (usageProcess.running)
            return ;

        usageProcess.command = ["bash", root.scriptsDir + "/launcher-usage.sh", "add", path];
        usageProcess.running = true;
    }

scanProcess: Process {

        stdout: StdioCollector {
            id: scanCollector

            onStreamFinished: {
                root.loading = false;
                const parsed = root.parseApps(scanCollector.text);
                if (parsed.length > 0) {
                    root.apps = parsed;
                    if (root.ringCount > 0)
                        root.offset = root.mod(root.offset, root.ringCount);
                }
                root.loaded = true;
            }
        }

        onExited: {
            // Red de seguridad: si el stdout no llegó a emitir onStreamFinished,
            // libera igualmente el flag para no quedarnos en "Cargando apps…".
            if (root.loading)
                root.loading = false;
            if (!root.loaded)
                root.loaded = true;
        }

    }

    // Proceso de lanzamiento de apps. Vive en el Singleton (nunca se destruye
    // con la ventana del launcher). Todos los lanzamientos usan startDetached():
    // sin trackeo → sin cierre de canales ni kill por parte de Quickshell.
    launchProcess: Process {
    }

    usageProcess: Process {
        running: false
    }

}
