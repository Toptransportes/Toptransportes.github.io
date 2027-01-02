#!/bin/bash
# Gera o projeto iOS e compila no simulador (sem assinatura) só para validar.
# Para a loja, é preciso conta Apple (assinatura + TestFlight/App Store).
set -euo pipefail
cd "$(dirname "$0")"

# copia a MESMA tela do site para dentro do app (igual o build.sh do Android)
rm -rf web && mkdir -p web/teste-motorista
cp ../teste-motorista/index.html ../teste-motorista/leaflet.js ../teste-motorista/leaflet.css \
   ../teste-motorista/leaflet-LICENSE.txt ../teste-motorista/manifest.webmanifest \
   ../teste-motorista/icone-192.png ../teste-motorista/icone-512.png web/teste-motorista/
cp ../logo.jpg web/logo.jpg

xcodegen generate

xcodebuild \
  -project TopMotorista.xcodeproj \
  -scheme TopMotorista \
  -sdk iphonesimulator \
  -configuration Release \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  build
