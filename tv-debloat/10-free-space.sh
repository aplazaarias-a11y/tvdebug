#!/usr/bin/env bash
# ¿Donde se ha ido el espacio, y que se puede recuperar sin borrar nada tuyo?
#
# Hace dos cosas:
#   1. Te ENSEÑA el reparto del disco por categorias (apps, datos, cache,
#      fotos, videos, descargas), para que sepas que borrar.
#   2. Vacia las CACHES, que es espacio que el sistema recupera solo y las
#      apps se rehacen. No borra ni una app ni un dato tuyo.
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/lib-common.sh"
need_device

free_mb() { ash df /data | tail -1 | awk '{printf "%.0f", $4/1024}'; }

mb() { # bytes -> MB, redondeado
  awk -v b="$1" 'BEGIN {printf "%.0f", b/1048576}'
}

echo "=== Reparto del disco ==="
DS="$(ash dumpsys diskstats 2>/dev/null)"
if [ -z "$DS" ]; then
  c_yel "  (este aparato no da 'dumpsys diskstats'; sigo con lo demas)"
else
  # Las categorias vienen como 'App Size: 1234567890' en bytes.
  printf '%s\n' "$DS" \
    | grep -E '^(App|Photos|Videos|Audio|Downloads|System|Other)[A-Za-z ]* Size: [0-9]+' \
    | while IFS= read -r line; do
        NAME="${line%%:*}"; VAL="${line##*: }"
        printf '%10s MB  %s\n' "$(mb "$VAL")" "$NAME"
      done | sort -rn
fi

BEFORE="$(free_mb)"
echo
echo "=== Espacio libre ahora: ${BEFORE} MB ==="

echo
echo "=== Vaciando caches (seguro: no borra apps ni datos) ==="
ash pm trim-caches 999G >/dev/null 2>&1
sleep 3
AFTER="$(free_mb)"
GAIN=$(( AFTER - BEFORE ))
echo "  Antes:  ${BEFORE} MB"
echo "  Ahora:  ${AFTER} MB"
if [ "$GAIN" -gt 0 ]; then
  c_grn "  Recuperados: ${GAIN} MB"
else
  c_yel "  Sin cambio. Las caches ya estaban vacias o el sistema no las suelta."
fi

echo
echo "=== Tus apps, de mas a menos grande ==="
echo "  (solo el tamaño del programa; sus datos y cache van aparte y"
echo "   suelen ser mayores, asi que esto es un minimo, no el total)"
echo
ash pm list packages -3 | sed 's/^package://' | tr -d '\r' | sort | while IFS= read -r p; do
  [ -z "$p" ] && continue
  AP="$(ash pm path "$p" 2>/dev/null | head -1 | sed 's/^package://' | tr -d '\r')"
  SZ=""
  [ -n "$AP" ] && SZ="$(ash du -sk "$(dirname "$AP")" 2>/dev/null | awk '{print $1}')"
  case "${SZ:-}" in
    ''|*[!0-9]*) printf '  %8s  %s\n' "?" "$p" ;;
    *)           printf '  %6s MB  %s\n' "$((SZ/1024))" "$p" ;;
  esac
done | sort -rn

echo
c_yel "=== Que hacer con esto ==="
cat <<'TIPS'
  Para liberar de verdad hay que desinstalar, y eso se hace EN EL APARATO,
  no por adb (asi no te cargas nada por error):
     Ajustes > Aplicaciones > Ver todas > elige una > Desinstalar

  Y para vaciar los datos de una que quieras conservar:
     Ajustes > Aplicaciones > la app > Borrar cache   (seguro)
     Ajustes > Aplicaciones > la app > Borrar datos   (la deja como recien
                                                       instalada: pierdes
                                                       sesiones y descargas)

  Objetivo: deja 2 GB libres como minimo. Por debajo de 1 GB, este stick
  se arrastra hagas lo que hagas.

  Lo que suele ocupar mas sin que te des cuenta: las descargas de Netflix y
  de YouTube para ver sin conexion, y cualquier app de IPTV o de video que
  guarde cache de reproduccion.
TIPS
