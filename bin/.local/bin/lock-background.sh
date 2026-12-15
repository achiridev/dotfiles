#!/usr/bin/env bash
# lock-background.sh — Fondo del lock screen de Quickshell.
#
# Resuelve el wallpaper ACTUAL de waywallen (D-Bus + SQLite), toma una imagen
# estática (para GIF/vídeo usa el thumbnail o extrae un frame) y la deja
# desenfocada + oscurecida en caché, al tamaño de la pantalla.
#
# Uso:
#   lock-background.sh --width 1920 --height 1080 --blur 0.55 --dim 0.45
#
# Salida (stdout): ruta absoluta del JPEG generado. Diagnóstico por stderr.
# El caché está indexado por (wallpaper, tamaño, blur, dim), así que repetir
# la llamada con los mismos ajustes no vuelve a procesar la imagen.
set -uo pipefail

DB="$HOME/.local/share/waywallen/waywallen-v2.db"
THUMBS="$HOME/.cache/wallpaper_previews/thumbs"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/lock"

DAEMON="org.waywallen.waywallen.Daemon"
OBJ="/org/waywallen/waywallen/Daemon"
IFACE="org.waywallen.waywallen.Daemon1"

WIDTH=1920
HEIGHT=1080
BLUR=0.55
DIM=0.45
FORCE=0

die() { echo "lock-background: $*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
    case "$1" in
        --width)  WIDTH="${2:-}";  shift 2 ;;
        --height) HEIGHT="${2:-}"; shift 2 ;;
        --blur)   BLUR="${2:-}";   shift 2 ;;
        --dim)    DIM="${2:-}";    shift 2 ;;
        --force)  FORCE=1;         shift ;;
        -h|--help)
            sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) die "argumento desconocido: $1" ;;
    esac
done

[[ "$WIDTH" =~ ^[0-9]+$ ]] || die "width inválido"
[[ "$HEIGHT" =~ ^[0-9]+$ ]] || die "height inválido"

command -v magick >/dev/null 2>&1 || die "falta ImageMagick (magick)"
mkdir -p "$CACHE" || die "no se pudo crear $CACHE"

# ---------------------------------------------------------------------------
# 1. Wallpaper actual según waywallen
# ---------------------------------------------------------------------------
current_id() {
    busctl --user get-property "$DAEMON" "$OBJ" "$IFACE" CurrentWallpaperId 2>/dev/null \
        | sed -n 's/^s "\(.*\)"$/\1/p'
}

ID="$(current_id)"
[[ -z "$ID" ]] && ID="$(cat "$HOME/.cache/current_wallpaper" 2>/dev/null || true)"
[[ "$ID" =~ ^[0-9]+$ ]] || ID=""

WALL=""
if [[ -n "$ID" && -f "$DB" ]]; then
    WALL="$(sqlite3 -readonly "$DB" \
        "SELECT l.path || '/' || i.preview_path
           FROM item i JOIN library l ON l.id = i.library_id
          WHERE i.id = '$ID'
          LIMIT 1;" 2>/dev/null || true)"
fi

SRC=""
if [[ -n "$WALL" && -f "$WALL" ]]; then
    ext="${WALL##*.}"
    ext="${ext,,}"
    case "$ext" in
        jpg|jpeg|png|webp|avif|bmp|tif|tiff)
            SRC="$WALL"
            ;;
        *)
            # GIF animado / vídeo de Wallpaper Engine: se congela un frame.
            if [[ -n "$ID" && -f "$THUMBS/$ID.jpg" ]]; then
                SRC="$THUMBS/$ID.jpg"
            fi
            ;;
    esac
fi

if [[ -z "$SRC" && -n "$WALL" && -f "$WALL" ]]; then
    # Sin thumbnail: intentar el primer frame con ImageMagick (GIF) o ffmpeg.
    frame="$CACHE/frame-$ID.jpg"
    if [[ ! -f "$frame" ]]; then
        if magick "${WALL}[0]" -strip -quality 90 "$frame" 2>/dev/null; then
            :
        elif command -v ffmpeg >/dev/null 2>&1; then
            ffmpeg -y -loglevel error -i "$WALL" -frames:v 1 -q:v 2 "$frame" 2>/dev/null || true
        fi
    fi
    [[ -f "$frame" ]] && SRC="$frame"
fi

[[ -n "$SRC" && -f "$SRC" ]] || die "no se pudo resolver el wallpaper actual (id='${ID:-?}')"

# ---------------------------------------------------------------------------
# 2. Parámetros de render
# ---------------------------------------------------------------------------
read -r BLUR_PX DIM_PCT < <(awk -v b="$BLUR" -v d="$DIM" -v h="$HEIGHT" 'BEGIN {
    blur = b * (h / 1080.0) * 44.0;
    if (blur < 0) blur = 0;
    if (blur > 90) blur = 90;
    dim = d * 100.0;
    if (dim < 0) dim = 0;
    if (dim > 85) dim = 85;
    printf "%d %d\n", blur + 0.5, dim + 0.5;
}')

STAMP="$(stat -c %Y "$SRC" 2>/dev/null || echo 0)"
KEY="$(printf '%s|%s|%s|%s|%s|%s' "$SRC" "$STAMP" "$WIDTH" "$HEIGHT" "$BLUR_PX" "$DIM_PCT" \
    | md5sum | cut -d' ' -f1)"
OUT="$CACHE/bg-${WIDTH}x${HEIGHT}-${KEY:0:12}.jpg"

if [[ -f "$OUT" && $FORCE -eq 0 ]]; then
    echo "$OUT"
    exit 0
fi

# ---------------------------------------------------------------------------
# 3. Render con ImageMagick (resize + crop centrado + blur + dim)
# ---------------------------------------------------------------------------
TMP="$OUT.tmp.jpg"
ARGS=("$SRC" -auto-orient -resize "${WIDTH}x${HEIGHT}^" -gravity center \
      -extent "${WIDTH}x${HEIGHT}")
(( BLUR_PX > 0 )) && ARGS+=(-blur "0x${BLUR_PX}")
(( DIM_PCT > 0 )) && ARGS+=(-fill black -colorize "${DIM_PCT}%")
ARGS+=(-strip -quality 90 "$TMP")

if ! magick "${ARGS[@]}" 2>/dev/null; then
    rm -f "$TMP"
    die "ImageMagick falló al renderizar el fondo"
fi

mv -f "$TMP" "$OUT" || die "no se pudo publicar $OUT"

# Conservar solo las últimas generaciones.
ls -1t "$CACHE"/bg-*.jpg 2>/dev/null | tail -n +7 | xargs -r rm -f 2>/dev/null || true

echo "$OUT"
