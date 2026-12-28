#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
app=.build/GlassGardens.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
for name in CastleEdgeRoad CastleWallRoad CastleTube CastleSides CastleWallJunction MonasteryRoad; do
    cp "src/main/resources/tiles/${name}0.png" "$app/Resources/"
done
cat > "$app/Info.plist" <<'PLIST'
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.carc.GlassGardens</string><key>CFBundleExecutable</key><string>GlassStudy</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST
swiftc -parse-as-library -target "$(uname -m)-apple-macosx26.0" Design/GlassStudy.swift Design/Details.swift Design/IconDetails.swift Design/WallRoad.swift Design/Architecture.swift -o "$app/MacOS/GlassStudy"
