#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

build="$PWD/.build/package"
mkdir -p "$build" .build/dist
xcodebuild -project Hearly.xcodeproj -scheme Hearly -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$build" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGN_IDENTITY=- build -quiet

app="$build/Build/Products/Release/Hearly.app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
if [[ -n "${RELEASE_TAG:-}" && "${RELEASE_TAG%%+*}" != "v$version" ]]; then
  echo "A tag $RELEASE_TAG diverge da versão v$version do app." >&2
  exit 1
fi
codesign --verify --strict --verbose "$app"
lipo "$app/Contents/MacOS/Hearly" -verify_arch arm64

work=$(mktemp -d "$build/stage.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/volume"
ditto "$app" "$work/volume/Hearly.app"
ln -s /Applications "$work/volume/Applications"
name="Hearly-$version-arm64.dmg"
hdiutil create -volname Hearly -srcfolder "$work/volume" -format UDZO -fs HFS+ "$work/$name"
hdiutil verify "$work/$name"
mv -f "$work/$name" .build/dist/
cd .build/dist
shasum -a 256 "$name" > "$name.sha256"
echo "Gerado em .build/dist/$name"
