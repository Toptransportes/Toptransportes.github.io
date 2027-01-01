#!/bin/bash
# Corrida no emulador: app aberto, outro app por cima e tela apagada
cd "$(dirname "$0")"; S=saida; P=br.com.toptransportes.motorista; LA=-29.1667; i=0
geo(){ for k in $(seq $1); do i=$((i+1)); adb emu geo fix -51.5165 $(python3 -c "print($LA+$i*.00018)") 600 10 39 >/dev/null; sleep 1; done; }
js(){ node cdp.js "$1"; }
fwd(){ adb forward tcp:9333 localabstract:webview_devtools_remote_$(adb shell pidof $P | tr -d '\r'); }
adb install -r $S/teste.apk; for x in ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION POST_NOTIFICATIONS; do adb shell pm grant $P android.permission.$x; done
adb shell appops set $P SYSTEM_ALERT_WINDOW allow; geo 2; adb logcat -c; adb shell am start -W -n $P/.Tela; sleep 10; fwd
adb exec-out screencap -p > $S/1-tarifa.png
js "window.confirm=()=>true;\$('c-nome').value='Teste';\$('save').click();'ok'"; geo 8; js "\$('gps').textContent"; js "\$('go').click();'iniciou'"; i0=$i
geo 15; echo APP_ABERTO; js "N.estado()"; js "document.querySelector('.din [data-m=\"1.2\"]').click();N.estado()"; adb exec-out screencap -p > $S/2-corrida.png
adb shell monkey -p com.google.android.apps.maps -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; geo 15; adb exec-out screencap -p > $S/3-janelinha.png
adb shell dumpsys window windows | grep -E "Window #.*toptransportes" | head
adb shell input swipe 150 610 600 1300 500; geo 2; adb exec-out screencap -p > $S/3b-arrastada.png
adb shell input tap 600 1300; geo 2; echo TOQUE_ABRE; adb shell dumpsys activity activities | grep -m1 topResumedActivity
adb shell input keyevent 3; geo 2; adb exec-out screencap -p > $S/3c-inicio.png
adb shell input keyevent 223; geo 30; adb shell dumpsys power | grep -m1 mWakefulness=; adb shell input keyevent 224; adb shell wm dismiss-keyguard; geo 2
adb shell am start -W -n $P/.Tela; sleep 2; echo DEPOIS_TELA_APAGADA; js "N.estado()"; echo "esperado_m ~ $(( (i-i0)*20 ))"
adb exec-out screencap -p > $S/4-volta.png
adb shell am force-stop $P; sleep 2; adb shell am start -W -n $P/.Tela; sleep 6; fwd; geo 3; echo DEPOIS_DE_FECHAR_A_FORCA; js "N.estado()"
js "window.confirm=()=>true;\$('end').click();\$('drows').innerText"; sleep 3; js "H[0].km+' km, por posicao '+H[0].kmp"; adb exec-out screencap -p > $S/5-fim.png
js "\$('rec').click();'recibo'"; sleep 4; adb exec-out screencap -p > $S/6-recibo.png; js "N.estado()"
adb logcat -d | grep -E "AndroidRuntime|FATAL|TopMotorista|chromium.*rror" | head -30; true
