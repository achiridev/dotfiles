// widgets/lock/LockBackground.qml
// Fondo del lock: wallpaper actual de waywallen (ya desenfocado/oscurecido
// por lock-background.sh) + viñeta, halos y scanlines dibujados en QML.
import QtQuick
import qs.globals
import qs.services

Item {
    id: root

    property string path: ""
    property real vignette: 0.55

    readonly property url source: {
        if (!root.path || root.path === "")
            return ""
        return root.path.indexOf("file://") === 0 ? root.path : "file://" + root.path
    }

    // Fondo base mientras no hay wallpaper resuelto.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#07060B" }
            GradientStop { position: 0.55; color: "#0B0710" }
            GradientStop { position: 1.0; color: "#050407" }
        }
    }

    Image {
        anchors.fill: parent
        source: root.source
        visible: root.source !== "" && status !== Image.Error
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // cache: el JPEG se decodifica una vez y se reutiliza al re-bloquear.
        cache: true
        smooth: true
        mipmap: false
    }

    // Tinte morado/rojo para que la escena no dependa de la paleta del fondo.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(LockStyle.purple, 0.10) }
            GradientStop { position: 0.50; color: Qt.alpha(LockStyle.black, 0.18) }
            GradientStop { position: 1.0; color: Qt.alpha(LockStyle.red, 0.10) }
        }
    }

    Canvas {
        id: shade
        // Se pinta a 1/4 de resolución y se escala: son degradados suaves y
        // así el primer frame del lock no bloquea el hilo de render.
        width: Math.max(2, Math.ceil(parent.width / 4))
        height: Math.max(2, Math.ceil(parent.height / 4))
        transform: Scale { xScale: 4; yScale: 4 }
        antialiasing: false

        onPaint: {
            const ctx = getContext("2d")
            LockStyle.paintVignette(ctx, width, height, root.vignette)
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        Connections {
            target: root
            function onVignetteChanged() { shade.requestPaint() }
        }
    }
}
