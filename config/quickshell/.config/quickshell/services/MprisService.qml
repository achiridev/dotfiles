// services/MprisService.qml
// Servicio MPRIS orientado a YouTube Music.
//
// Filtra los players del bus para quedarse con la música de YouTube Music:
//   - Apps nativas sin xesam:url: Aeri/ytm-rs (identidad "Aeri", desktopEntry
//     "ytm-rs") y Glassy Music (identidad "Glassy Music", respaldo).
//   - Firefox/Zen exponen "xesam:url" (la URL de la pestaña) en metadata, así que
//     detectamos con exactitud music.youtube.com y nunca videos de youtube.com.
//   - Chromium/Brave NO exponen la URL de la pestaña (bug conocido); se aceptan
//     únicamente si su identidad está en la allowlist y usas una instancia
//     dedicada de música (proceso aparte = bus MPRIS propio).
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

import qs.globals

Singleton {
    id: root

    // ================================================================
    // Players y filtrado
    // ================================================================

    readonly property bool hasActivePlasmaIntegration: Mpris.players.values.some(
        p => p.dbusName?.startsWith("org.mpris.MediaPlayer2.plasma-browser-integration")
    )

    // Excluye buses "fantasma" que solo duplican metadata:
    // playerctld (proxea el player actual) y los duplicados nativos cuando
    // plasma-browser-integration ya expone el mismo contenido.
    function isRealPlayer(p) {
        if (!p) return false;
        return (
            !(root.hasActivePlasmaIntegration && p.dbusName?.startsWith("org.mpris.MediaPlayer2.firefox"))
            && !(root.hasActivePlasmaIntegration && p.dbusName?.startsWith("org.mpris.MediaPlayer2.chromium"))
            && !p.dbusName?.startsWith("org.mpris.MediaPlayer2.playerctld")
            && !(p.dbusName?.endsWith(".mpd") && !p.dbusName.endsWith("MediaPlayer2.mpd"))
        );
    }

    // Normaliza texto para comparaciones de identidad/desktopEntry/bus.
    function norm(s) {
        return (s ?? "").toString().trim().toLowerCase();
    }

    function matchesAny(list, value) {
        const v = root.norm(value);
        if (v.length === 0 || !list) return false;
        for (let i = 0; i < list.length; i++) {
            if (root.norm(list[i]) === v) return true;
        }
        return false;
    }

    // ytm-rs / Aeri: identidad "Aeri", desktopEntry "ytm-rs", bus ...ytm_rs.
    function isYtmRs(p) {
        if (!p) return false;
        const id = root.norm(p.identity);
        const entry = root.norm(p.desktopEntry);
        const bus = root.norm(p.dbusName);
        return id === "aeri"
            || id === "ytm-rs"
            || entry === "ytm-rs"
            || bus.includes("ytm_rs");
    }

    // Glassy Music (Electron/Chromium): identidad "Glassy Music",
    // desktopEntry glassy-music-nankill, bus ...glassy...
    function isGlassyMusic(p) {
        if (!p) return false;
        const id = root.norm(p.identity);
        const entry = root.norm(p.desktopEntry);
        const bus = root.norm(p.dbusName);
        return id === "glassy music"
            || entry.startsWith("glassy")
            || bus.includes("glassy");
    }

    // Apps nativas que no exponen xesam:url (ytm-rs, Glassy Music) o que
    // coinciden con las listas configuradas en AppState.
    function isNativeMusicPlayer(p) {
        if (!p) return false;
        if (root.isYtmRs(p) || root.isGlassyMusic(p)) return true;
        if (root.matchesAny(AppState.musicNativePlayerIdentities, p.identity)) return true;
        if (root.matchesAny(AppState.musicNativePlayerDesktopEntries, p.desktopEntry)) return true;
        const bus = root.norm(p.dbusName);
        for (let i = 0; i < AppState.musicNativePlayerDbusTokens.length; i++) {
            const token = root.norm(AppState.musicNativePlayerDbusTokens[i]);
            if (token.length > 0 && bus.includes(token)) return true;
        }
        return false;
    }

    // El corazón del requisito "solo YouTube Music":
    //   1. Si hay xesam:url (Firefox/Zen, plasma-integration) manda la URL.
    //   2. Apps nativas sin URL (Aeri/ytm-rs, Glassy Music) se aceptan.
    //   3. Chromium/Brave sin URL: allowlist (instancia dedicada de música).
    function isYouTubeMusic(p) {
        if (!p) return false;
        const url = p.metadata?.["xesam:url"] ?? "";
        if (typeof url === "string" && url.length > 0) {
            return url.startsWith("https://music.youtube.com/") || url.startsWith("http://music.youtube.com/");
        }
        if (root.isNativeMusicPlayer(p)) return true;
        return AppState.musicAllowChromiumBrowsers
            && root.matchesAny(AppState.musicTrustedBrowserIdentities, p.identity);
    }

    function isMusicPlayer(p) {
        return root.isRealPlayer(p) && root.isYouTubeMusic(p);
    }

    function musicPlayers() {
        return Mpris.players.values.filter(p => root.isMusicPlayer(p));
    }

    // Prioridad cuando hay varios players de música a la vez:
    // ytm-rs (principal) > Glassy Music (respaldo) > navegador.
    function playerPriority(p) {
        if (root.isYtmRs(p)) return 0;
        if (root.isGlassyMusic(p)) return 1;
        return 2;
    }

    // ================================================================
    // Player activo (patrón end-4/dots-hyprland adaptado)
    // ================================================================

    property MprisPlayer trackedPlayer: null
    readonly property MprisPlayer activePlayer: root.trackedPlayer ?? root.musicPlayers()[0] ?? null
    property bool __reverse: false

    signal trackChanged(bool reverse)

    function nextCandidate() {
        const players = root.musicPlayers();
        let best = null;
        for (const p of players) {
            if (!p.isPlaying) continue;
            if (best === null || root.playerPriority(p) < root.playerPriority(best)) best = p;
        }
        if (best !== null) return best;
        for (const p of players) {
            if (best === null || root.playerPriority(p) < root.playerPriority(best)) best = p;
        }
        return best;
    }

    function shouldTakeOver(p) {
        if (!root.isMusicPlayer(p)) return false;
        const current = root.trackedPlayer;
        if (current === p) return true;
        if (!p.isPlaying) return current === null;
        if (current === null || !current.isPlaying) return true;
        return root.playerPriority(p) < root.playerPriority(current);
    }

    function __reevaluate(p) {
        if (!root.isMusicPlayer(p)) return;
        if (root.shouldTakeOver(p)) root.setActive(p);
        if (root.activePlayer === p) root.updateTrack();
    }

    function setActive(p) {
        if (!root.isMusicPlayer(p)) return;
        const players = root.musicPlayers();
        const prevIdx = players.indexOf(root.trackedPlayer);
        const newIdx = players.indexOf(p);
        root.__reverse = prevIdx >= 0 && newIdx >= 0 && newIdx < prevIdx;
        root.trackedPlayer = p;
    }

    // Sigue a cada player real; solo asigna si es de música.
    Instantiator {
        model: Mpris.players

        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData

            Component.onCompleted: {
                if (root.shouldTakeOver(modelData)) root.setActive(modelData);
            }

            Component.onDestruction: {
                if (root.trackedPlayer === modelData) {
                    root.trackedPlayer = root.nextCandidate();
                }
            }

            function onPlaybackStateChanged() {
                if (!root.isMusicPlayer(modelData)) return;
                if (modelData.isPlaying) {
                    if (root.shouldTakeOver(modelData)) root.setActive(modelData);
                }
            }

            // La identidad/desktopEntry/metadata pueden llegar después del
            // registro del bus (sobre todo al arrancar la app): reevaluar.
            function onIdentityChanged() { root.__reevaluate(modelData); }
            function onDesktopEntryChanged() { root.__reevaluate(modelData); }
            function onMetadataChanged() { root.__reevaluate(modelData); }
        }
    }

    Connections {
        target: root.activePlayer

        function onPostTrackChanged() { root.updateTrack(); }
        function onTrackArtUrlChanged() {
            // La carátula puede llegar DESPUÉS del resto de la metadata
            // (cantata y otros mandan cover updates antes que el track).
            const r = root.__reverse;
            root.updateTrack();
            root.__reverse = r;
        }
        function onMetadataChanged() { root.updateTrack(); }
    }

    onActivePlayerChanged: root.updateTrack()
    onTrackedPlayerChanged: root.updateTrack()
    Component.onCompleted: root.updateTrack()

    // ================================================================
    // Track activo
    // ================================================================

    function videoId(p) {
        if (!p) return "";
        const url = p.metadata?.["xesam:url"] ?? "";
        if (typeof url !== "string") return "";
        const m = url.match(/[?&]v=([A-Za-z0-9_-]{11})/);
        return m ? m[1] : "";
    }

    property var activeTrack: ({
        uniqueId: 0,
        title: "",
        artist: "",
        album: "",
        artUrl: "",
        fallbackArtUrl: "",
        videoId: "",
    })

    function updateTrack() {
        const p = root.activePlayer;
        const vid = root.videoId(p);
        root.activeTrack = {
            uniqueId: p?.uniqueId ?? 0,
            title: p?.trackTitle ?? "",
            artist: p?.trackArtist ?? "",
            album: p?.trackAlbum ?? "",
            artUrl: p?.trackArtUrl ?? "",
            fallbackArtUrl: vid ? "https://i.ytimg.com/vi/" + vid + "/hqdefault.jpg" : "",
            videoId: vid,
        };
        root.trackChanged(root.__reverse);
        root.__reverse = false;
    }

    // Arte efectivo: el que manda el player o el fallback por videoId.
    readonly property string effectiveArtUrl: {
        const t = root.activeTrack;
        if (t.artUrl && t.artUrl.length > 0) return t.artUrl;
        return t.fallbackArtUrl;
    }

    // ================================================================
    // Posición / duración (en segundos)
    // ================================================================

    readonly property double position: root.activePlayer?.position ?? 0
    // length solo se confía cuando la metadata trae mpris:length: si falta
    // (streams en vivo, o metadata incompleta), quickshell devuelve la posición
    // actual como length, lo que rompía el total y la barra.
    readonly property bool lengthSupported: root.activePlayer?.lengthSupported ?? false
    readonly property double length: (root.activePlayer && root.lengthSupported) ? root.activePlayer.length : 0
    readonly property bool canSeek: root.activePlayer?.canSeek ?? false
    readonly property bool positionSupported: root.activePlayer?.positionSupported ?? false

    readonly property double positionRatio: root.length > 0
        ? Math.max(0, Math.min(1, root.position / root.length))
        : 0

    readonly property string positionLabel: root.formatTime(root.position)
    readonly property string lengthLabel: root.lengthSupported ? root.formatTime(root.length) : "--:--"

    function formatTime(secs) {
        if (!isFinite(secs) || secs < 0) return "0:00";
        const m = Math.floor(secs / 60);
        const s = Math.floor(secs % 60);
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    // position no es reactiva por defecto (documentado en quickshell); se
    // emite positionChanged 1 vez por segundo mientras hay player activo.
    // `running` se enlaza al player: el tick no corre sin MPRIS activo.
    Timer {
        interval: 1000
        running: root.activePlayer !== null
        repeat: true
        onTriggered: {
            const p = root.activePlayer;
            if (p && p.positionSupported) p.positionChanged();
        }
    }

    // ================================================================
    // Estado de control
    // ================================================================

    readonly property bool isPlaying: root.activePlayer?.isPlaying ?? false
    readonly property bool canControl: root.activePlayer?.canControl ?? false
    readonly property bool canTogglePlaying: root.activePlayer?.canTogglePlaying ?? false
    readonly property bool canGoNext: root.activePlayer?.canGoNext ?? false
    readonly property bool canGoPrevious: root.activePlayer?.canGoPrevious ?? false
    readonly property bool volumeSupported: root.activePlayer?.volumeSupported ?? false
    readonly property bool shuffleSupported: root.activePlayer?.shuffleSupported ?? false
    readonly property bool loopSupported: root.activePlayer?.loopSupported ?? false
    readonly property double volume: root.activePlayer?.volume ?? 0
    readonly property bool shuffle: root.activePlayer?.shuffle ?? false
    readonly property var loopState: root.activePlayer?.loopState ?? MprisLoopState.None

    // ================================================================
    // Acciones
    // ================================================================

    function togglePlaying() {
        const p = root.activePlayer;
        if (p && p.canTogglePlaying) p.togglePlaying();
    }

    function next() {
        const p = root.activePlayer;
        if (p && p.canGoNext) p.next();
    }

    function previous() {
        const p = root.activePlayer;
        if (p && p.canGoPrevious) p.previous();
    }

    function seekTo(secs) {
        const p = root.activePlayer;
        // En Quickshell `position` es una propiedad con setter (setPosition
        // en C++), no un método QML invocable.
        if (p && p.canSeek && p.positionSupported) p.position = secs;
    }

    function setVolume(v) {
        const p = root.activePlayer;
        if (p && p.volumeSupported && p.canControl) {
            // `volume` es propiedad con setter (setVolume en C++); llamar a
            // p.setVolume() desde QML lanzaba TypeError.
            p.volume = Math.max(0, Math.min(1, v));
        }
    }

    function toggleShuffle() {
        const p = root.activePlayer;
        if (p && p.shuffleSupported && p.canControl) p.shuffle = !p.shuffle;
    }

    function cycleLoop() {
        const p = root.activePlayer;
        if (!p || !p.loopSupported || !p.canControl) return;
        p.loopState = p.loopState === MprisLoopState.None
            ? MprisLoopState.Playlist
            : p.loopState === MprisLoopState.Playlist
                ? MprisLoopState.Track
                : MprisLoopState.None;
    }

    // ================================================================
    // Abrir / enfocar YouTube Music
    // ================================================================

    property Process openProcess: Process { running: false }
    property Process miscProcess: Process { running: false }

    function __expand(str) {
        const home = Quickshell.env("HOME") ?? "";
        return str.replace(/\$HOME/g, home).replace(/^~(?=\/)/, home);
    }

    function openYouTubeMusic() {
        const parts = AppState.musicOpenCommand.split(/\s+/).filter(s => s.length > 0).map(root.__expand);
        if (AppState.musicOpenAppendUrl) parts.push("https://music.youtube.com/");
        root.openProcess.running = false;
        root.openProcess.command = parts;
        root.openProcess.running = true;
    }

    // Regex de clase de ventana (Hyprland) según el player activo.
    // Se evitan escapes Lua (\) usando clases sin caracteres especiales.
    function windowClassRegex(p) {
        if (!p) return "";
        if (root.isYtmRs(p)) return "^ytm-rs$";
        if (root.isGlassyMusic(p)) return "^glassymusic.nankill$";
        const id = root.norm(p.identity);
        if (id.includes("firefox")) return "^(firefox|firefox-esr)$";
        if (id.includes("zen")) return "^(zen|zen-browser)$";
        if (id.includes("brave")) return "^[Bb]rave[-bB]rowser$";
        if (id.includes("chromium")) return "^[Cc]hromium$";
        return "";
    }

    function focusPlayer() {
        let selector = AppState.musicFocusSelector;
        const cls = root.windowClassRegex(root.activePlayer);
        if (cls.length > 0) selector = "class:" + cls;
        if (selector === "") return;
        root.miscProcess.running = false;
        // Hyprland 0.55+ usa dispatch Lua; la sintaxis legacy
        // (focuswindow class:...) falla en silencio.
        root.miscProcess.command = [
            "hyprctl", "dispatch",
            'hl.dsp.focus({window="' + selector + '"})'
        ];
        root.miscProcess.running = true;
    }
}
