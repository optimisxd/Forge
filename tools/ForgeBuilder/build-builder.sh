#!/bin/bash
# Compile Forge Builder en app universelle (arm64 + x86_64) et l'installe dans /Applications.
# Usage : ./build-builder.sh            → compile + installe dans /Applications
#         ./build-builder.sh --no-install → compile seulement (dans build/)
set -euo pipefail
cd "$(dirname "$0")"

# Si xcode-select pointe sur les Command Line Tools, on prend Xcode.app
case "$(xcode-select -p 2>/dev/null || true)" in
  ""|*CommandLineTools*)
    XCODE_APP=$(ls -d /Applications/Xcode*.app 2>/dev/null | head -1 || true)
    if [ -n "$XCODE_APP" ]; then export DEVELOPER_DIR="$XCODE_APP/Contents/Developer"; fi
    ;;
esac

APP="build/Forge Builder.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

SDK=$(xcrun --sdk macosx --show-sdk-path)
echo "▸ SDK : $SDK"

for ARCH in arm64 x86_64; do
  echo "▸ Compilation ${ARCH}…"
  xcrun --sdk macosx swiftc \
    -O -parse-as-library \
    -sdk "$SDK" \
    -target "$ARCH-apple-macos13.0" \
    Sources/*.swift \
    -o "build/ForgeBuilder-$ARCH"
done

echo "▸ Fusion en binaire universel (lipo)…"
lipo -create build/ForgeBuilder-arm64 build/ForgeBuilder-x86_64 -output "$APP/Contents/MacOS/ForgeBuilder"
lipo -info "$APP/Contents/MacOS/ForgeBuilder"

cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/ios-build.sh "$APP/Contents/Resources/ios-build.sh"
chmod +x "$APP/Contents/Resources/ios-build.sh"

echo "▸ Icône…"
ICONSET="build/AppIcon.iconset"
mkdir -p "$ICONSET"
for S in 16 32 128 256 512; do
  sips -z $S $S Resources/AppIcon.png --out "$ICONSET/icon_${S}x${S}.png" >/dev/null
  D=$((S * 2))
  sips -z $D $D Resources/AppIcon.png --out "$ICONSET/icon_${S}x${S}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

echo "▸ Signature ad hoc…"
codesign --force --deep --sign - "$APP"

if [ "${1:-}" != "--no-install" ]; then
  rm -rf "/Applications/Forge Builder.app"
  cp -R "$APP" /Applications/
  echo "✓ Installé : /Applications/Forge Builder.app"
  open "/Applications/Forge Builder.app"
else
  echo "✓ App prête : $(pwd)/$APP"
fi
