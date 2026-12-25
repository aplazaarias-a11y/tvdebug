#!/usr/bin/env bash
# ¿Por que va lento este aparato? Mide antes de culpar al bloatware.
#
# En un stick de 8 GB (Xiaomi TV Stick 4K y parecidos) la causa numero uno
# NO suelen ser los paquetes de fabrica, sino el almacenamiento lleno: esa
# memoria flash barata se arrastra cuando queda poco sitio libre, y ningun
# 'pm disable-user' arregla eso.
# Este script solo lee. No cambia nada.
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/lib-common.sh"
need_device

echo "=== El aparato ==="
printf '  %-14s %s\n' "Modelo:"   "$(ash getprop ro.product.model)"
printf '  %-14s %s\n' "Marca:"    "$(ash getprop ro.product.manufacturer)"
printf '  %-14s %s\n' "Android:"  "$(ash getprop ro.build.version.release)"
printf '  %-14s %s\n' "Chip:"     "$(ash getprop ro.board.platform)"

echo
echo "=== Memoria RAM ==="
MEM="$(ash cat /proc/meminfo)"
MT=$(awk '/^MemTotal:/    {print $2; exit}' <<<"$MEM")
MA=$(awk '/^MemAvailable:/{print $2; exit}' <<<"$MEM")
[ -z "${MT:-}" ] || [ "$MT" = "0" ] && die "No he podido leer /proc/meminfo del aparato."
: "${MA:=0}"
printf '  %-14s %s MB\n' "Total:"       "$((MT/1024))"
printf '  %-14s %s MB\n' "Disponible:"  "$((MA/1024))"
PCT=$(( MA * 100 / MT ))
printf '  %-14s %s%%\n'  "Libre:"       "$PCT"

echo
echo "=== Almacenamiento (el sospechoso numero uno) ==="
DF="$(ash df /data | tail -1)"
AVAIL=$(awk '{print $4}' <<<"$DF")
USEPCT=$(awk '{print $5}' <<<"$DF")
case "${AVAIL:-}" in ''|*[!0-9]*) die "No he podido leer 'df /data'. Salida: $DF" ;; esac
AVAIL_MB=$(( AVAIL / 1024 ))
printf '  %-14s %s MB libres  (usado %s)\n' "/data:" "$AVAIL_MB" "$USEPCT"

echo
echo "=== Paquetes ==="
printf '  %-14s %s\n' "Activos:"      "$(ash pm list packages -e | wc -l | tr -d ' ')"
printf '  %-14s %s\n' "Desactivados:" "$(ash pm list packages -d | wc -l | tr -d ' ')"
printf '  %-14s %s\n' "Tuyos:"        "$(ash pm list packages -3 | wc -l | tr -d ' ')"

echo
echo "=============== VEREDICTO ==============="
VERDICT=0
if [ "$AVAIL_MB" -lt 1000 ]; then
  c_red "  ALMACENAMIENTO LLENO: solo $AVAIL_MB MB libres."
  echo "  Esta es la causa principal de la lentitud, casi seguro. La flash de"
  echo "  estos sticks se arrastra cuando queda poco sitio. Desactivar paquetes"
  echo "  NO lo arregla: hay que liberar espacio."
  echo
  echo "  Lo que de verdad ayuda, por orden:"
  echo "   1. Desinstalar apps que no uses (en el aparato, no por adb)"
  echo "   2. Vaciar la cache de las gordas: Ajustes > Apps > <app> > Borrar cache"
  echo "      (Netflix, YouTube y el navegador acumulan cientos de MB)"
  echo "   3. Apunta a dejar 2 GB libres como minimo"
  VERDICT=1
elif [ "$AVAIL_MB" -lt 2000 ]; then
  c_yel "  Almacenamiento justo: $AVAIL_MB MB libres. Ayuda liberar mas."
  VERDICT=1
else
  c_grn "  Almacenamiento OK: $AVAIL_MB MB libres."
fi

if [ "$PCT" -lt 15 ]; then
  c_red "  RAM AL LIMITE: solo el $PCT% disponible."
  echo "  Aqui si ayuda desactivar paquetes: cada servicio de fondo que quites"
  echo "  es RAM que no se pelea con la app que estas usando."
  VERDICT=1
elif [ "$PCT" -lt 25 ]; then
  c_yel "  RAM justa ($PCT% disponible). El debloat se va a notar."
else
  c_grn "  RAM OK ($PCT% disponible)."
fi

echo
if [ "$VERDICT" = "0" ]; then
  echo "  Ni el disco ni la RAM estan ahogados. Si aun asi va lento, el cuello"
  echo "  de botella es el procesador y eso no se arregla por software: el"
  echo "  debloat te dara menos de lo que esperas. Se honesto contigo mismo"
  echo "  antes de dedicarle una tarde."
else
  echo "  Empieza por lo marcado en rojo. El orden importa: liberar disco"
  echo "  primero, desactivar paquetes despues."
fi
