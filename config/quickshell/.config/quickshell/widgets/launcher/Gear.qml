// widgets/launcher/Gear.qml
// Engranaje principal del launcher: la SILUETA (Canvas) gira junto con los
// 8 cuadros de apps, soldados a la rueda (rueda real). El cuadro que asienta
// en el tope —(offset % N, con N = LauncherState.gearSize)— es el FOCO y
// muestra la app seleccionada.
//   - reposo: rot = -(offset % N) * step  (retargetable, easing OutCubic);
//     cada paso = un "clic de trinquete"; → gira ANTIHORARIO.
//   - búsqueda: "spin" de +360° (InOutCubic); al terminar se normaliza al
//     instante (la pose es idéntica mod 360).
// Mapeo del anillo: cuadro físico index i -> ringApps[página + i]; el cuadro
// (offset % N) queda arriba y es el foco (muestra ringApps[offset]). El rebase
// a página nueva (offset += N) hace snap del dial a orientación 0 con los datos
// de la página siguiente.
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.globals
import qs.services

Item {
    // ============================================================
    // MECÁNICA ROTACIÓN (reposo animado / spin manual retargetable)
    // La rotación del dial se mueve SOLO desde aquí (nunca hay un Behavior
    // sobre rotation) para poder teletransportar al normalizar el spin.
    // ============================================================

    id: root

    // === API (consumida por GearRoot / satélites) ===
    // El dial rota respecto a la posición dentro de la página. Para un gear
    // con página propia (pageBase), usa pageBase (múltiplo de 8 → %8==0 →
    // orientación 0 / primera app). Para el central, el offset global.
    readonly property int internalOffset: root.pageBase >= 0 ? root.pageBase : AppModel.offset
    property bool spinActive: false
    property real radius: AppTheme.launcherGearRadius
    property real toothH: AppTheme.launcherGearToothH
    property real durationRest: AppTheme.launcherAnimRest
    property real durationSpin: AppTheme.launcherAnimSpin
    readonly property real outerR: root.radius + root.toothH // la silueta define el bounding
    readonly property real dialRotation: disc.rotation // rotación del dial (la comparten los satélites)
    // Parametrización de posición/escala gestionada por GearRoot (transición
    // de cambio de página). `slotX/slotY` son las coordenadas del CENTRO del
    // gear en el plano del GearRoot; el root Item se desplaza a partir de ellas.
    // `gearScale` permite encoger/agrandar (1.0 central, ~0.33 lateral).
    // `crownVisible` oculta la corona de apps y la marca para rol de satélite.
    property real slotX: 0
    property real slotY: 0
    property real gearScale: 1.0
    property bool crownVisible: true
    // Página a mostrar en la corona (en múltiplos de 8). -1 = usar el offset
    // global (engranaje central). Permite que cada gear muestre una página
    // distinta durante la transición de cambio de página.
    property int pageBase: -1
    readonly property int crownPage: root.pageBase >= 0 ? root.pageBase : LauncherState.gearSize * Math.floor(AppModel.offset / LauncherState.gearSize)

    signal clickedSlot(var app)

    x: root.slotX - root.width / 2
    y: root.slotY - root.height / 2
    scale: root.gearScale
    Behavior on slotX { id: behX; enabled: true; NumberAnimation { duration: AppTheme.launcherGearTransitionMs; easing.type: Easing.InOutCubic } }
    Behavior on slotY { id: behY; enabled: true; NumberAnimation { duration: AppTheme.launcherGearTransitionMs; easing.type: Easing.InOutCubic } }
    Behavior on gearScale { id: behScale; enabled: true; NumberAnimation { duration: AppTheme.launcherGearTransitionMs; easing.type: Easing.InOutCubic } }

    // Coloca el gear en una posición/escala de forma INSTANTÁNEA (sin animar)
    // desactivando temporalmente los Behaviors. Se usa al recolocar un satélite
    // invisible: primero se lo salta al borde de la pantalla de su lado y luego
    // el Behavior lo desliza hacia adentro, evitando que cruce de lado a lado.
    function snap(sx, sy, sc) {
        behX.enabled = false;
        behY.enabled = false;
        behScale.enabled = false;
        root.slotX = sx;
        root.slotY = sy;
        root.gearScale = sc;
        behX.enabled = true;
        behY.enabled = true;
        behScale.enabled = true;
    }

    // Pose de reposo del dial (módulo N: la corona completa cubre 360°).
    // Negativa: *avanzar* (→) hace girar la rueda en sentido ANTIHORARIO.
    function restPose() {
        return -(root.internalOffset % LauncherState.gearSize) * LauncherState.step;
    }

    function poseTo(pose, animated) {
        // Camino corto: al cruzar de página el reposo salta de -315° a 0° (misma
        // pose visual, 45° de diferencia real). Sin esto la animación recorría
        // 315° hacia atrás.
        let target = pose;
        if (animated) {
            while (target - disc.rotation > 180)
                target -= 360;
            while (target - disc.rotation < -180)
                target += 360;
        }
        if (animated && target !== disc.rotation) {
            poseAnim.stop();
            poseAnim.from = disc.rotation;
            poseAnim.to = target;
            poseAnim.duration = root.durationRest;
            poseAnim.start();
        } else if (!animated) {
            disc.rotation = target;
        }
    }

    // Inicio de arrastre al entrar en modo búsqueda.
    function beginSpin() {
        root.spinActive = true;
        const base = root.restPose();
        root.poseTo(base, false);
        spinAnim.from = base;
        spinAnim.to = base + 360;
        spinAnim.duration = root.durationSpin;
        spinAnim.start();
    }

    // Re-encauza el spin cuando cambia el resultado durante la escritura:
    // se re-ancla al nuevo punto final (siempre base+360, vuelta adelante).
    function retargetSpin() {
        spinAnim.stop();
        spinAnim.from = disc.rotation;
        spinAnim.to = root.restPose() + 360;
        spinAnim.duration = root.durationSpin;
        spinAnim.restart();
    }

    function endSpin() {
        spinAnim.stop();
        poseAnim.stop();
        root.spinActive = false;
        disc.rotation = root.restPose();
    }

    // ============================================================
    // SILUETA: GearStyle es la fuente única (launcher + picker).
    // ============================================================
    width: root.outerR * 2
    height: root.outerR * 2
    // El reposo se dispara sobre internalOffset (la misma propiedad que lee
    // restPose()), no sobre AppModel.offset: así el valor está siempre fresco
    // cuando corre el handler y el diente focalizado asienta SIEMPRE arriba.
    // Usar restOffset (AppModel.offset) aquí provocaba leer un internalOffset
    // obsoleto y dejar el foco un diente a la izquierda/derecha del tope.
    onInternalOffsetChanged: {
        if (root.spinActive)
            root.retargetSpin();
        else
            root.poseTo(root.restPose(), true);
    }

    // ============================================================
    // DIAL (gira SOLO la silueta mecánica)
    // ============================================================
    Item {
        id: disc

        anchors.centerIn: parent
        width: parent.width
        height: parent.height

        // --- Silueta mecánica (geometría + paleta en GearStyle) ---
        Canvas {
            id: gearBody

            anchors.fill: parent
            antialiasing: true
            z: 0
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = gearBody.getContext("2d");
                ctx.reset();
                GearStyle.paintWheel(ctx, gearBody.width, gearBody.height, root.radius, root.toothH, LauncherState.gearSize);
            }

            Connections {
                function onPaletteChanged() {
                    gearBody.requestPaint();
                }

                target: AppTheme
            }

            // La geometría también puede cambiar en runtime (tema).
            Connections {
                function onRadiusChanged() {
                    gearBody.requestPaint();
                }

                function onToothHChanged() {
                    gearBody.requestPaint();
                }

                target: root
            }

        }

        // ============================================================
        // El antiguo rombo de foco se eliminó: vivía dentro del dial y
        // quedaba sobre el diente físico 0, no sobre el foco tras girar
        // (marcaba la app anterior). El foco se comunica con la tarjeta
        // resaltada + el hub central.
        // ============================================================

    }

    // ============================================================
    // CORONA: 8 cuadros soldados a la rueda que rotan con el dial en
    // bloque; el cuadro que asienta arriba ((offset % 8)) es el foco y
    // muestra ringApps[offset]. El wrapper `crownGroup` garantiza que
    // ocultar la corona (crownVisible=false) oculte de verdad los dientes:
    // `visible` sobre un Repeater no es fiable porque sus delegates se
    // re-padrean fuera de él.
    // ============================================================
    Item {
        id: crownGroup

        visible: root.crownVisible
        anchors.fill: parent

        Repeater {
            model: LauncherState.toothCount

            delegate: Item {
                id: cell

                // En búsqueda el anillo solo contiene resultados: no se envuelve
                // (evita repetir apps cuando hay menos de 8 coincidencias).
                readonly property int rawIndex: root.crownPage + index
                readonly property bool hasApp: {
                    const n = AppModel.ringCount;
                    if (n === 0)
                        return false;
                    if (AppModel.searchActive)
                        return cell.rawIndex >= 0 && cell.rawIndex < n;
                    return true;
                }

            // Origen en el centro del engranaje para coordenadas polares.
            x: disc.width / 2
            y: disc.height / 2
            width: 0
            height: 0

            GearSlot {
                angleDeg: -90 + index * LauncherState.step + disc.rotation
                orbitRadius: AppTheme.launcherSlotOrbit
                cellW: AppTheme.launcherSlotW
                cellH: AppTheme.launcherSlotH
                iconPx: AppTheme.launcherIconPx
                // Foco = cuadro de la página mostrada por este gear.
                isFocus: index === AppModel.mod(root.internalOffset, LauncherState.gearSize)
                // En los satélites (escala ~0.33) las etiquetas no se leen:
                // se ocultan para no apelmazar la corona.
                showLabel: root.gearScale > 0.55
                app: cell.hasApp ? AppModel.ringApps[AppModel.mod(cell.rawIndex, AppModel.ringCount)] : null
                onClicked: (app) => {
                    return root.clickedSlot(app);
                }
            }

            }
        }

    }

    // Animación de reposo: reasentamiento retargetable con easing OutCubic.
    NumberAnimation {
        id: poseAnim

        target: disc
        property: "rotation"
        duration: root.durationRest
        easing.type: Easing.OutCubic
    }

    // Rotación manual del "spin": vuelta completa de arrastre.
    NumberAnimation {
        id: spinAnim

        target: disc
        property: "rotation"
        duration: root.durationSpin
        easing.type: Easing.InOutCubic
    }

}
