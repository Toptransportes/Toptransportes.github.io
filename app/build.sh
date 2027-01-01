#!/bin/bash
# Gera saida/solto.apk (sem assinatura) e saida/teste.apk (só para o emulador)
set -euo pipefail
cd "$(dirname "$0")"; V=${VERSAO:-1}
BT=$(ls -d $ANDROID_HOME/build-tools/3[456].* | sort -V | tail -1); PL=$(ls -d $ANDROID_HOME/platforms/android-3[456] | sort -V | tail -1)/android.jar
echo "$BT $PL"; rm -rf obj saida; mkdir -p obj/a obj/c obj/d saida
cp ../teste-motorista/{index.html,leaflet.js,leaflet.css,leaflet-LICENSE.txt,manifest.webmanifest,icone-192.png} ../logo.jpg obj/a/
$BT/aapt2 compile --dir res -o obj/res.zip
javac -Xlint:-options -source 11 -target 11 -encoding UTF-8 -cp $PL -d obj/c $(find src -name '*.java')
find obj/c -name '*.class' -print0 | xargs -0 $BT/d8 --release --min-api 26 --lib $PL --output obj/d
for k in solto teste; do D=; [ $k = teste ] && D=--debug-mode
 $BT/aapt2 link $D -I $PL --manifest AndroidManifest.xml -A obj/a --min-sdk-version 26 --target-sdk-version 34 --version-code $V --version-name 1.$V -o obj/$k.apk obj/res.zip
 (cd obj/d && zip -q ../$k.apk classes.dex); $BT/zipalign -p -f 4 obj/$k.apk saida/$k.apk; done
keytool -genkeypair -keystore obj/t.jks -storepass teste123 -alias t -keyalg RSA -validity 9 -dname CN=teste 2>/dev/null
$BT/apksigner sign --ks obj/t.jks --ks-pass pass:teste123 saida/teste.apk; cp $BT/lib/apksigner.jar saida/
