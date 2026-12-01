#!/usr/bin/env bash
# MO-EXP-03: reacciona a los anuncios de la prueba (en la salida de flutter test) con interrupciones reales por adb:
# minimizar 30 s y volver, o girar a horizontal 10 s y regresar. Toma un pantallazo en cada momento.
SALIDA="$1"; OUT="$2"; A="$HOME/Android/Sdk/platform-tools/adb -s A7UH025707001450"; PKG=uk.narinocultura.app
ROT_AUTO=$($A shell settings get system accelerometer_rotation | tr -d '\r'); ROT=$($A shell settings get system user_rotation | tr -d '\r')
restaurar() { $A shell settings put system accelerometer_rotation "$ROT_AUTO"; $A shell settings put system user_rotation "$ROT"; }
trap restaurar EXIT
n=0
tail -n0 -F "$SALIDA" 2>/dev/null | while read -r linea; do
  case "$linea" in
    *"MO-EXP-03 ACCION minimizar"*)
      sleep 2; $A exec-out screencap -p > "$OUT/1_carrito_antes.png"
      $A shell input keyevent KEYCODE_HOME; echo "$(date -u +%T) minimizada"; sleep 30
      $A shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; echo "$(date -u +%T) de vuelta"
      sleep 5; $A exec-out screencap -p > "$OUT/2_carrito_despues.png"; n=$((n+1));;
    *"MO-EXP-03 ACCION rotar"*)
      sleep 2; $A shell settings put system accelerometer_rotation 0; $A shell settings put system user_rotation 1
      echo "$(date -u +%T) horizontal"; sleep 6; $A exec-out screencap -p > "$OUT/3_pago_horizontal.png"; sleep 4
      $A shell settings put system user_rotation 0; echo "$(date -u +%T) vertical"; sleep 3
      $A exec-out screencap -p > "$OUT/4_pago_vertical.png"; n=$((n+1)); [ $n -ge 2 ] && exit 0;;
  esac
done
