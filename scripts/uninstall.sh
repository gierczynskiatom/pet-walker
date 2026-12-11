#!/bin/bash
set -euo pipefail

LABEL="com.petwalker.agent"
DOMAIN="gui/$(id -u)"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

launchctl bootout "$DOMAIN/$LABEL" >/dev/null 2>&1 || true
rm -f "$PLIST"
rm -rf "$HOME/Library/Application Support/PetWalker/PetWalker.app"
rm -f "$HOME/Library/Application Support/PetWalker/PetWalker"
echo "Pet Walker will no longer start at login."
