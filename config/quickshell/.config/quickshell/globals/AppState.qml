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
    // MUSIC (Glassy Music / YouTube Music via MPRIS)
    // ==========================================
    // Comando que lanza el reproductor de música.
    //   - Glassy Music:   "glassy-music-nankill" (app de YouTube Music)
    //   - Zen / Firefox:  "zen-browser" (o "firefox")
    //   - Brave dedicado: "brave --user-data-dir=$HOME/.config/brave-music"
    // (la URL de music.youtube.com se concatena al abrir desde el widget)
    property string musicOpenCommand: "glassy-music-nankill"

    // Selector de ventana para enfocar el reproductor con hyprctl.
    // Hyprland 0.55+ usa dispatch Lua: hl.dsp.focus({window="<selector>"}).
    // El selector es regex full-match (requiere .* alrededor); encaja con el
    // título de Glassy Music ("... | YouTube Music") y con el de la web.
    property string musicFocusSelector: "title:.*YouTube Music.*"

    // Familia Chromium (Brave) no expone la URL de la pestaña en MPRIS,
    // así que no podemos filtrar por dominio. Con una instancia dedicada
    // de música (proceso aparte) el filtro se delega a la identidad.
    // "Glassy Music" se añade como red de seguridad: si MPRIS pierde
    // xesam:url durante la carga de metadata, el widget no cae al estado vacío.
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
