#!/bin/zsh
# Makes app/Reincarnated.app and app/Reincarnated.dmg, next to the project folder.
# The engine program itself is used to run the game, so nothing extra needs downloading.
set -e
here=${0:A:h:h}; engine="$here/../godot-engine/Godot.app"; out="$here/../app"; tmp=$(mktemp -d); app=$tmp/disk/Reincarnated.app
mkdir -p $app/Contents/{MacOS,Resources} "$out"
"$engine/Contents/MacOS/Godot" --headless --path "$here" --export-pack Game $tmp/Reincarnated.pck 2>&1 | grep -E "^(ERROR|SCRIPT ERROR)|does not exist" || true
mv $tmp/Reincarnated.pck $app/Contents/Resources/Game.pck
cp "$engine/Contents/MacOS/Godot" $app/Contents/MacOS/Game
swiftc -O -target arm64-apple-macos13 "$here/tools/launch.swift" -o $app/Contents/MacOS/Reincarnated
cp "$here/../mac-app/.made/icon.icns" $app/Contents/Resources/
[[ -d "$engine/Contents/Frameworks" ]] && ditto "$engine/Contents/Frameworks" $app/Contents/Frameworks
cat > $app/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Reincarnated</string>
<key>CFBundleDisplayName</key><string>Reincarnated</string>
<key>CFBundleIdentifier</key><string>game.reincarnated.godot</string>
<key>CFBundleExecutable</key><string>Reincarnated</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2</string>
<key>CFBundleVersion</key><string>$(date +%Y%m%d.%H%M)</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.adventure-games</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --deep --sign - $app
ln -s /Applications $tmp/disk/Applications
hdiutil create -quiet -ov -volname Reincarnated -srcfolder $tmp/disk -format UDZO "$out/Reincarnated.dmg"
echo "$out/Reincarnated.dmg"
