#!/usr/bin/env bash
# lock-wake.sh — se ejecuta al volver de suspensión (hypridle after_sleep_cmd).
#
# Hyprland puede no disparar los frame callbacks pendientes del cliente de
# ext-session-lock-v1 al despertar: la pantalla de bloqueo de Quickshell queda
# con el último frame y no se repinta hasta que algo fuerza un render (mover
# el ratón). Este script fuerza varios renders completos durante los primeros
# segundos tras el resume para que el lock se repinte de inmediato.
#
# Encender la pantalla también es necesario: DPMS puede quedar apagado.

set -u

# Hyprland acepta eval; los builds con Lua usan hl.dsp.*. Se intentan ambas
# formas para no atarse a una versión concreta.
hypr_eval() {
    hyprctl eval "$1" >/dev/null 2>&1 && return 0
    return 1
}

dpms_on() {
    hyprctl dispatch dpms on >/dev/null 2>&1 && return 0
    hypr_eval 'hl.dsp.dpms("on")' && return 0
    return 1
}

force_render() {
    hypr_eval 'hl.dsp.force_renderer_reload()' && return 0
    # Nombres de versiones anteriores.
    hyprctl dispatch force_rendererreload >/dev/null 2>&1 && return 0
    hyprctl dispatch forcerendererreload >/dev/null 2>&1 && return 0
    return 1
}

dpms_on
force_render

# Repetir con retardo: los outputs tardan un poco en estabilizarse tras el
# resume y un único render puede llegar antes de que la pantalla vuelva.
for delay in 0.4 1.0 2.0 3.2; do
    sleep "$delay"
    dpms_on
    force_render
done
