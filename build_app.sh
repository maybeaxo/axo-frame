#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release --product AXOFrame
bin_dir="$(swift build -c release --show-bin-path)"
app="dist/AXO Frame.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Sample Frames"
install -m 755 "$bin_dir/AXOFrame" "$app/Contents/MacOS/AXOFrame"
install -m 644 Assets/Info.plist "$app/Contents/Info.plist"
install -m 644 Assets/Frame.icns "$app/Contents/Resources/Frame.icns"
cp -p "Assets/Sample Frames/"*.png "$app/Contents/Resources/Sample Frames/"
codesign --force --sign - --entitlements Assets/Frame.entitlements "$app"
codesign --verify --strict "$app"
echo "Built $app"
