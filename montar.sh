#!/bin/zsh
# Compila, roda os testes e monta "Janela do Céu.app" nesta pasta.
set -e
cd "$(dirname "$0")"
ALVO=$(uname -m)-apple-macos26.0
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

swiftc -swift-version 5 -target $ALVO Fontes/Geometria.swift Fontes/Voos.swift Fontes/Vigia.swift Fontes/Rotas.swift Testes/main.swift -o "$TMP/testes"
"$TMP/testes" | tail -1

APP="$TMP/Janela do Céu.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$TMP/icone.iconset"
swiftc -swift-version 5 -O -parse-as-library -target $ALVO Fontes/*.swift -o "$APP/Contents/MacOS/JanelaDoCeu"
swiftc Ferramentas/icone.swift -o "$TMP/icone" && "$TMP/icone" "$TMP/icone.iconset"
cp Dados/rotas.bin "$APP/Contents/Resources/"
iconutil -c icns "$TMP/icone.iconset" -o "$APP/Contents/Resources/icone.icns"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.janeladoceu</string>
<key>CFBundleName</key><string>Janela do Céu</string>
<key>CFBundleExecutable</key><string>JanelaDoCeu</string>
<key>CFBundleIconFile</key><string>icone</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleDevelopmentRegion</key><string>pt-BR</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
</dict></plist>
P
codesign --force --sign - "$APP"
rm -rf "Janela do Céu.app"
mv "$APP" .
echo "Pronto: $PWD/Janela do Céu.app"
