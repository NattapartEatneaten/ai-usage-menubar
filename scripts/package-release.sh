#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-2.12.0}"
BUILD_NUM="${2:-19}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_NAME="AI Usage.app"
APP_BUNDLE="$DIST_DIR/$APP_NAME"
STAGE_DIR="$DIST_DIR/dmg-stage"

cd "$ROOT_DIR"
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR" "$STAGE_DIR"

echo "==> Building Release binary (attempting Universal arm64 + x86_64)..."
ARCH_LABEL="universal"
if swift build -c release --arch arm64 --arch x86_64; then
    BIN_PATH="$(find "$ROOT_DIR/.build" -path "*apple-macosx/release/ClaudeUsage" -type f | head -n 1 || true)"
    if [[ -z "$BIN_PATH" ]]; then
        BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/ClaudeUsage"
    fi
else
    echo "Universal build failed on this toolchain; falling back to native architecture..."
    swift build -c release
    BIN_PATH="$(swift build -c release --show-bin-path)/ClaudeUsage"
    ARCH_LABEL="$(uname -m)"
fi

echo "==> Binary path: $BIN_PATH ($ARCH_LABEL)"
lipo -info "$BIN_PATH" || true

echo "==> Assembling $APP_BUNDLE..."
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/ClaudeUsage"
chmod +x "$APP_BUNDLE/Contents/MacOS/ClaudeUsage"
cp "$ROOT_DIR/Resources/"* "$APP_BUNDLE/Contents/Resources/"

cat > "$APP_BUNDLE/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleDisplayName</key>
	<string>AI Usage</string>
	<key>CFBundleExecutable</key>
	<string>ClaudeUsage</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>CFBundleIdentifier</key>
	<string>com.earthondev.ClaudeUsage</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>AI Usage</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>${VERSION}</string>
	<key>CFBundleVersion</key>
	<string>${BUILD_NUM}</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>LSUIElement</key>
	<true/>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSHumanReadableCopyright</key>
	<string>Copyright © 2026 Earth. All rights reserved.</string>
</dict>
</plist>
EOF

echo "==> Signing and verifying app bundle..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Staging DMG..."
cp -R "$APP_BUNDLE" "$STAGE_DIR/$APP_NAME"
ln -s /Applications "$STAGE_DIR/Applications"
cat > "$STAGE_DIR/Install Guide.txt" << 'EOF'
AI Usage for macOS — Installation Guide
=======================================

1. Drag "AI Usage.app" into the "Applications" folder.
2. Since this community build is ad-hoc signed (not notarized with a paid Apple Developer ID),
   if macOS shows "cannot be opened" or "damaged", open Terminal and run:

   xattr -cr "/Applications/AI Usage.app"

3. Open "AI Usage" from Applications — it will appear on your top Menu Bar.
EOF

cat > "$STAGE_DIR/Install AI Usage.command" << 'EOF'
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC_APP="$SCRIPT_DIR/AI Usage.app"
DEST_APP="/Applications/AI Usage.app"

echo ""
echo "=========================================="
echo "  Installing AI Usage to /Applications"
echo "=========================================="
echo ""

if [[ ! -d "$SRC_APP" ]]; then
  echo "Error: Cannot find AI Usage.app next to this installer."
  read -r -p "Press Enter to close..."
  exit 1
fi

pkill -x "ClaudeUsage" >/dev/null 2>&1 || true
sleep 0.5

rm -rf "$DEST_APP" 2>/dev/null || sudo rm -rf "$DEST_APP"
cp -R "$SRC_APP" "$DEST_APP" 2>/dev/null || sudo cp -R "$SRC_APP" "$DEST_APP"
xattr -cr "$DEST_APP" 2>/dev/null || sudo xattr -cr "$DEST_APP"
open "$DEST_APP"

echo "Done! AI Usage is now installed and running in your top Menu Bar."
echo ""
sleep 1.5
EOF
chmod +x "$STAGE_DIR/Install AI Usage.command"

DMG_PATH="$DIST_DIR/AI-Usage-v${VERSION}-macOS.dmg"
ZIP_PATH="$DIST_DIR/AI-Usage-v${VERSION}-macOS.zip"

hdiutil create -volname "AI Usage" -srcfolder "$STAGE_DIR" -ov -format UDZO "$DMG_PATH"
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "==> Generating SHA256SUMS.txt..."
(cd "$DIST_DIR" && shasum -a 256 "AI-Usage-v${VERSION}-macOS.dmg" "AI-Usage-v${VERSION}-macOS.zip" > SHA256SUMS.txt)

echo "==> Release artifacts created:"
ls -lh "$DMG_PATH" "$ZIP_PATH" "$DIST_DIR/SHA256SUMS.txt"
cat "$DIST_DIR/SHA256SUMS.txt"
