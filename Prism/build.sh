set -eu
cd "$(dirname "$0")"
swiftc -module-cache-path "$TMPDIR/collab-swift-cache" main.swift Pulse.swift Menu.swift Idle.swift Picker.swift Models.swift -o "$TMPDIR/StudioBin"
for name in PrismAura; do
 app="Studio $name.app"
 b="$app/Contents"
 mkdir -p "$b/MacOS" "$b/Resources"
 cp "$TMPDIR/StudioBin" "$b/MacOS/Studio$name"
 cp watch.py labels.json SOURCES.md assets/*.svg "$b/Resources/"
 sed -e "s/CollabMonitor/Studio$name/g;s/协作状态/Studio $name/g" Info.plist > "$b/Info.plist"
 /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string Studio.icns" "$b/Info.plist"
 codesign -fs - "$app"
 "./$b/MacOS/Studio$name" --icons
 iconutil -c icns "$name.iconset" -o "$b/Resources/Studio.icns"
 codesign -fs - "$app"
done
