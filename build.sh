#!/bin/zsh
# Builds, runs the tests and assembles "Couch Traffic Control.app" in this folder.
set -e
cd "$(dirname "$0")"
NAME="Couch Traffic Control"
TARGET=$(uname -m)-apple-macos26.0
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

swiftc -swift-version 5 -target $TARGET Sources/{Geometry,Magnetism,Routes,Region,Flights,Airlines,Catalog,Phrases,Settings,Watcher,Daylight,FlightRoute}.swift Tests/main.swift -o "$TMP/tests"
"$TMP/tests" Regions > "$TMP/results" || { grep -v '^ok' "$TMP/results"; exit 1; }
tail -1 "$TMP/results"

APP="$TMP/$NAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$TMP/icon.iconset"
swiftc -swift-version 5 -O -parse-as-library -target $TARGET Sources/*.swift -o "$APP/Contents/MacOS/CouchTrafficControl"
swiftc Tools/icon.swift -o "$TMP/icon" && "$TMP/icon" "$TMP/icon.iconset"
iconutil -c icns "$TMP/icon.iconset" -o "$APP/Contents/Resources/icon.icns"
cp -R Regions "$APP/Contents/Resources/"
# The identifier dates from when the app was called Janela do Céu. Changing it would reset everyone's settings and permissions.
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.janeladoceu</string>
<key>CFBundleName</key><string>$NAME</string>
<key>CFBundleExecutable</key><string>CouchTrafficControl</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
</dict></plist>
P
codesign --force --sign - "$APP"
rm -rf "$NAME.app"
mv "$APP" .
echo "Done: $PWD/$NAME.app"
