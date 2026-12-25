#!/usr/bin/env bash
# Encuentra el espacio recuperable de las ACTUALIZACIONES de apps del sistema.
#
# Una app preinstalada vive en /system (o /product, /vendor), en una particion
# de solo lectura que no cuenta contra tu espacio libre. Cuando se actualiza,
# la version nueva se guarda en /data/app, ENCIMA de la de fabrica, y esa copia
# si ocupa tu disco. Revertirla ("desinstalar actualizaciones") devuelve ese
# espacio.
#
# Como se detecta: si 'pm path' de una app de sistema apunta a /data/app, tiene
# una actualizacion instalada y su tamaño es recuperable.
#
# OJO, lo que esto NO es: desactivar un paquete con 'pm disable-user' no libera
# disco. Impide que se ejecute, pero sigue ocupando lo mismo. Para liberar
# espacio hay que revertir actualizaciones o desinstalar.
#
# Este script solo lee. No revierte nada.
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/lib-common.sh"
need_device

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
echo "=== Buscando apps de sistema con actualizacion instalada ==="
echo "    (tarda, pregunta una por una)"
echo

TOTAL=0
ash pm list packages -s | sed 's/^package://' | tr -d '\r' | sort | while IFS= read -r p; do
  [ -z "$p" ] && continue
  AP="$(ash pm path "$p" 2>/dev/null | head -1 | sed 's/^package://' | tr -d '\r')"
  case "$AP" in
    /data/app/*) ;;            # tiene actualizacion -> recuperable
    *) continue ;;             # sigue en la particion de fabrica
  esac
  SZ="$(ash du -sk "$(dirname "$AP")" 2>/dev/null | awk '{print $1}')"
  case "${SZ:-}" in ''|*[!0-9]*) continue ;; esac
  printf '%6s MB  %s\n' "$((SZ/1024))" "$p"
done | sort -rn | tee "$TMP/found"

if [ ! -s "$TMP/found" ]; then
  echo
  c_grn "Ninguna app de sistema tiene actualizacion guardada en /data."
  echo "Por esta via no hay espacio que recuperar."
  exit 0
fi

SUM=$(awk '{s+=$1} END {print s+0}' "$TMP/found")
echo
c_yel "=== Recuperable por aqui: ~${SUM} MB ==="
cat <<'TIPS'

Como revertir una, EN EL APARATO:
   Ajustes > Aplicaciones > Ver todas > la app > los tres puntos (arriba)
   > "Desinstalar actualizaciones"

Lo que hay que saber antes:

  - La app vuelve a su version de fabrica, que puede ser muy antigua. Sigue
    funcionando, pero con menos cosas.
  - El espacio es TEMPORAL: tarde o temprano la Play Store la volvera a
    actualizar y lo ocupara otra vez. Es un respiro, no una solucion.
  - Empieza por las grandes que no sean criticas. NO revertir Play Services
    (com.google.android.gms) salvo que no quede otra: muchas apps se quejan
    hasta que se vuelve a actualizar.
TIPS
