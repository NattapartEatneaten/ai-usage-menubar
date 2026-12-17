#!/usr/bin/env bash
set -euo pipefail

REPO="NattapartEatneaten/ai-usage-menubar"
APP_NAME="AI Usage.app"
DEST_APP="/Applications/$APP_NAME"
FALLBACK_ZIP="https://github.com/$REPO/releases/download/v2.5.0/AI-Usage-v2.5.0-macOS.zip"

echo ""
echo "=========================================="
echo "  AI Usage for macOS — Quick Installer"
echo "=========================================="
echo ""

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: AI Usage is a macOS-only application."
  exit 1
fi

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "1/4  Fetching latest release info from GitHub..."
ZIP_URL="$(
  curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" 2>/dev/null \
    | /usr/bin/python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
    for asset in data.get("assets", []):
        if asset.get("name", "").endswith("-macOS.zip"):
            print(asset["browser_download_url"])
            break
except Exception:
    pass
' || true
)"

if [[ -z "$ZIP_URL" ]]; then
  ZIP_URL="$FALLBACK_ZIP"
fi

echo "2/4  Downloading: $ZIP_URL"
ZIP_FILE="$TMP_DIR/AI-Usage-macOS.zip"
curl -fL --progress-bar "$ZIP_URL" -o "$ZIP_FILE"

echo "3/4  Extracting and installing to /Applications..."
ditto -x -k "$ZIP_FILE" "$TMP_DIR/extracted"

if [[ ! -d "$TMP_DIR/extracted/$APP_NAME" ]]; then
  echo "Error: Could not find '$APP_NAME' inside downloaded archive."
  exit 1
fi

# Gracefully stop any running instance before replacing
pkill -x "ClaudeUsage" >/dev/null 2>&1 || true
sleep 0.5

if [[ -d "$DEST_APP" ]]; then
  if rm -rf "$DEST_APP" 2>/dev/null; then
    :
  else
    echo "Administrator permission required to replace existing $DEST_APP..."
    sudo rm -rf "$DEST_APP"
  fi
fi

if cp -R "$TMP_DIR/extracted/$APP_NAME" "$DEST_APP" 2>/dev/null; then
  :
else
  echo "Administrator permission required to copy into /Applications..."
  sudo cp -R "$TMP_DIR/extracted/$APP_NAME" "$DEST_APP"
fi

echo "4/4  Clearing macOS Gatekeeper quarantine & launching AI Usage..."
xattr -cr "$DEST_APP" 2>/dev/null || sudo xattr -cr "$DEST_APP"
open "$DEST_APP"

echo ""
echo "Done! 'AI Usage' is now installed in /Applications and running in your Menu Bar."
echo ""
