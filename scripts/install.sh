#!/bin/bash
# Build Pet Walker as an app and start it at login. It shows Kurogane and opens Codex when he is clicked.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LABEL="com.petwalker.agent"
SUPPORT="$HOME/Library/Application Support/PetWalker"
AGENTS="$HOME/Library/LaunchAgents"
PLIST="$AGENTS/$LABEL.plist"
DOMAIN="gui/$(id -u)"

APP="$SUPPORT/PetWalker.app"
BINARY="$APP/Contents/MacOS/PetWalker"

cd "$ROOT"
swift build -c release
mkdir -p "$APP/Contents/MacOS" "$AGENTS"
cp "$ROOT/.build/release/PetWalker" "$BINARY"
cp "$ROOT/packaging/Info.plist" "$APP/Contents/Info.plist"
ditto "$ROOT/Sources/PetWalker/Animations" "$APP/Contents/Resources/Animations"
chmod 755 "$BINARY"
codesign --force --sign - "$APP"
rm -f "$SUPPORT/PetWalker"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${BINARY}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>LimitLoadToSessionType</key>
  <string>Aqua</string>
  <key>ProcessType</key>
  <string>Interactive</string>
  <key>ThrottleInterval</key>
  <integer>2</integer>
</dict>
</plist>
EOF

launchctl bootout "$DOMAIN/$LABEL" >/dev/null 2>&1 || true
sleep 0.5
if ! launchctl bootstrap "$DOMAIN" "$PLIST"; then
  sleep 1
  launchctl bootstrap "$DOMAIN" "$PLIST"
fi
launchctl enable "$DOMAIN/$LABEL"
echo "Pet Walker is installed. Kurogane stays where you leave him, walks closer when you are idle, and opens Codex when clicked."
echo "Quit it from the shield icon in the menu bar, or run scripts/uninstall.sh."
