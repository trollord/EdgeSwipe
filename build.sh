#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
IDENTITY="${SIGN_IDENTITY:-EdgeSwipe Signing}"
if ! security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
  echo "Signing identity \"$IDENTITY\" not found, using ad-hoc signing (run scripts/make-signing-cert.sh to keep Accessibility across rebuilds)"
  IDENTITY="-"
fi
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
APP="$STAGE/EdgeSwipe.app"

for arch in arm64 x86_64; do
  swift build -c release --triple "$arch-apple-macosx14.0"
done

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create \
  .build/arm64-apple-macosx/release/EdgeSwipe \
  .build/x86_64-apple-macosx/release/EdgeSwipe \
  -output "$APP/Contents/MacOS/EdgeSwipe"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
xattr -cr "$APP"
codesign --force --sign "$IDENTITY" --identifier com.bytelights.edgeswipe "$APP"
codesign --verify --deep --strict "$APP"
echo "Built EdgeSwipe $VERSION ($(lipo -archs "$APP/Contents/MacOS/EdgeSwipe"))"

mkdir -p build
case "${1:-}" in
  install)
    pkill -x EdgeSwipe && sleep 1 || true
    rm -rf /Applications/EdgeSwipe.app
    ditto "$APP" /Applications/EdgeSwipe.app
    open /Applications/EdgeSwipe.app
    echo "Installed to /Applications/EdgeSwipe.app"
    ;;
  dmg)
    DMG="build/EdgeSwipe-$VERSION.dmg"
    ln -s /Applications "$STAGE/Applications"
    rm -f "$DMG"
    hdiutil create -volname "EdgeSwipe" -srcfolder "$STAGE" -ov -format UDZO -fs HFS+ "$DMG" >/dev/null
    echo "Created $DMG"
    ;;
  *)
    rm -rf build/EdgeSwipe.app
    ditto "$APP" build/EdgeSwipe.app
    echo "Copied to build/EdgeSwipe.app"
    ;;
esac
