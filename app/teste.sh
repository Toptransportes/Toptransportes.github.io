#!/bin/bash
# Corrida no emulador quase toda em segundo plano, com paradas; passo de 20 m por leitura
cd "$(dirname "$0")"; S=saida; P=br.com.toptransportes.motorista
cat > /tmp/geo.py <<'X'
# manda posição a cada segundo pelo relógio: v m/s por n s, continuando de onde parou
import subprocess,sys,time,os
v,n=float(sys.argv[1]),int(sys.argv[2]);f='/tmp/pos';x=float(open(f).read()) if os.path.exists(f) else 0
t=time.time()
for i in range(n):
    x+=v;subprocess.run(['adb','emu','geo','fix','-51.5165',f'{-29.1667+x/111195:.7f}','600','10',f'{v*1.94384:.2f}'],stdout=subprocess.DEVNULL);t+=1;time.sleep(max(0,t-time.time()))
open(f,'w').write(str(x))
X
geo(){ python3 /tmp/geo.py $1 $2; }
js(){ node cdp.js "$1"; }
fwd(){ adb forward tcp:9333 localabstract:webview_devtools_remote_$(adb shell pidof $P | tr -d '\r') >/dev/null; }
med(){ echo "$1 real_m=$(python3 -c "print(round(float(open('/tmp/pos').read())-$X0))") $(js "N.estado()")"; }
adb shell settings put secure anr_show_background 0; adb shell settings put global hide_error_dialogs 1
adb install -r $S/teste.apk; for x in ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION POST_NOTIFICATIONS; do adb shell pm grant $P android.permission.$x; done
adb shell appops set $P SYSTEM_ALERT_WINDOW allow; geo 0 2; adb logcat -c; adb shell am start -W -n $P/.Tela; sleep 10; fwd
js "window.confirm=()=>true;\$('c-nome').value='Teste';\$('save').click();N.versao()"; geo 0 10; js "\$('gps').textContent"
js "\$('go').click();'iniciou'"; X0=$(cat /tmp/pos); geo 0 4; geo 12 20; med ABERTO
adb shell input keyevent 3; geo 12 30; adb exec-out screencap -p > $S/3-janelinha.png; geo 0 25; geo 9 30; geo 0 20
med OUTRO_APP
adb shell input keyevent 223; geo 15 60; geo 0 30; geo 10 30; adb shell dumpsys power | grep -m1 mWakefulness=; med TELA_APAGADA
adb shell input keyevent 224; adb shell wm dismiss-keyguard; geo 0 4; med PARADO
adb shell input swipe 150 610 600 1300 500; sleep 1; adb exec-out screencap -p > $S/3b-arrastada.png; adb shell input tap 600 1300; geo 0 3; adb shell dumpsys activity activities | grep -m1 topResumedActivity
adb shell am start -W -n $P/.Tela >/dev/null; sleep 2; js "window.confirm=()=>true;\$('end').click();\$('dconf').textContent"; sleep 2; adb exec-out screencap -p > $S/5-fim.png
# ---- envio para a planilha (servidor de teste em 10.0.2.2:8799) ----
cat > /tmp/srv.py <<'X'
import http.server
class H(http.server.BaseHTTPRequestHandler):
  def do_POST(self):
    n=int(self.headers.get('Content-Length',0)); b=self.rfile.read(n)
    open('/tmp/posts.txt','ab').write(b+b'\n')
    self.send_response(200); self.end_headers(); self.wfile.write(b'ok')
  def log_message(self,*a): pass
http.server.HTTPServer(('0.0.0.0',8799),H).serve_forever()
X
: > /tmp/posts.txt; python3 /tmp/srv.py & SRV=$!; sleep 1
adb shell am start -W -n $P/.Tela >/dev/null; sleep 3; fwd
js "N.setEnvio('http://10.0.2.2:8799/'); N.envio()"
js "window.confirm=()=>true; show('run'); setmode('fixo'); \$('fxval').value='30'; \$('fxreg').click(); 'corrida fixa'"
sleep 4
js "\$('dmail').value='cliente@teste.com'; \$('rec').click(); 'recibo'"
sleep 5
echo '--- PENDENTES ---'; js "N.statusFila()"
echo '--- POSTS (campos) ---'; python3 -c "import json;[print(json.loads(l).get('tipo'),json.loads(l).get('motorista'),json.loads(l).get('valor'),('token_ok' if json.loads(l).get('token') else 'sem_token'),('png:'+str(len(json.loads(l).get('png','')))) if json.loads(l).get('tipo')=='recibo' else '') for l in open('/tmp/posts.txt') if l.strip()]" 2>&1 | head
cp /tmp/posts.txt $S/posts.txt 2>/dev/null; kill $SRV 2>/dev/null
adb logcat -d | grep -E "FATAL|TopMotorista|E AndroidRuntime" | head; true
