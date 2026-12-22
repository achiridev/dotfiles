// core/AppState.qml
pragma Singleton
import Quickshell
import QtQuick
import QtQuick.Layouts

// import Quickshell.Services.Network // (NetworkManager)

QtObject {
    id: root
    Component.onCompleted: {
        console.log("===== APP STATE =====")
    }

    // ==========================================
    // MUSIC (Aeri / ytm-rs, Glassy Music y YouTube Music vía MPRIS)
    // ==========================================
    // Comando que lanza el reproductor de música.
    //   - Aeri (ytm-rs):  "ytm-rs" (principal)
    //   - Glassy Music:   "glassy-music-nankill" (respaldo)
    //   - Zen / Firefox:  "zen-browser" (o "firefox")
    //   - Brave dedicado: "brave --user-data-dir=$HOME/.config/brave-music"
    // La URL de music.youtube.com se concatena solo si musicOpenAppendUrl
    // (los reproductores nativos como ytm-rs no la necesitan).
    property string musicOpenCommand: "ytm-rs"
    property bool musicOpenAppendUrl: false

    // Selector de ventana de respaldo para enfocar el reproductor con hyprctl.
    // Hyprland 0.55+ usa dispatch Lua: hl.dsp.focus({window="<selector>"}).
    // El selector es regex full-match. MprisService elige uno más específico
    // según el player activo; esto es solo el fallback cuando no se reconoce.
    property string musicFocusSelector: "class:^(ytm-rs|glassymusic.nankill|firefox|zen|brave-browser|Brave-browser)$"

    // Apps nativas de música que no exponen xesam:url (se detectan por identidad,
    // desktopEntry o nombre de bus MPRIS).
    property list<string> musicNativePlayerIdentities: ["Aeri", "ytm-rs", "Glassy Music"]
    property list<string> musicNativePlayerDesktopEntries: ["ytm-rs", "glassy-music-nankill", "glassy-music"]
    property list<string> musicNativePlayerDbusTokens: ["ytm_rs", "glassy", "aeri"]

    // Familia Chromium (Brave) no expone la URL de la pestaña en MPRIS,
    // así que no podemos filtrar por dominio. Con una instancia dedicada
    // de música (proceso aparte) el filtro se delega a la identidad.
    // "Glassy Music" se mantiene como red de seguridad.
    property bool musicAllowChromiumBrowsers: true
    property list<string> musicTrustedBrowserIdentities: ["Brave", "Chromium", "Glassy Music"]

    // Duracións de animación del ecosistema musical (ms)
    property int musicAnimFast: 120
    property int musicAnimBase: 180
    property int musicAnimSlow: 260

    // ==========================================
    // MARCA DE AGUA "ACTIVAR LINUX" (estilo Windows)
    // ==========================================
    // 0 = desactivada, 1 = sobre el fondo (detrás de ventanas), 2 = delante de todo
    property int activateMode: 2

    // Ajustes de la marca (opcionales)
    property int activateMargin: 26
    property int activateTextSize: 24
    property int activateSubTextSize: 14

    // ==========================================
    // BRILLO (pantalla + teclado Acer RGB)
    // ==========================================
    // Dispositivo de retroiluminación principal (ver `brightnessctl -l`).
    property string brightnessDevice: "intel_backlight"

    // Script del módulo Acer Predator (brillo + RGB del teclado).
    // Repo: JafarAkhondali/acer-predator-turbo-and-rgb-keyboard-linux-module
    property string keyboardRgbScriptPath: "~/Descargas/acer-predator-turbo-and-rgb-keyboard-linux-module/facer_rgb.py"

//    // ==========================================
//    // 2. SISTEMA DE RED (CONNECTIVITY)
//    // ==========================================
//    property var networkInfo: NetworkService {
//        // Monitorea el estado de NetworkManager
//    }
//
//    // Retorna true si hay conexión activa a internet
//    readonly property bool isConnected: networkInfo.connectivity === NetworkConnectivity.Full
//
//    readonly property string networkName: {
//        if (!isConnected) return "Desconectado";
//        if (networkInfo.primaryConnection) {
//            return networkInfo.primaryConnection.id; // Retorna el SSID del Wi-Fi o "Wired"
//        }
//        return "Conectado";
//    }
//
//    readonly property string networkIcon: {
//        if (!isConnected) return "󰖪";
//        if (networkInfo.primaryConnection && networkInfo.primaryConnection.type.includes("wifi")) {
//            return "󰤨";
//        }
//        return "󰈀"; // Icono de Ethernet
//    }
}
