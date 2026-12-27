#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=${OUT:-build}/Solis.app/Contents
shasum -a 256 -c Upstream/SHA256
mkdir -p "$app/MacOS" "$app/Resources" build/cache
clang -fobjc-arc -c Sources/Sensor.m -o build/Sensor.o
swiftc -O -swift-version 5 -module-cache-path build/cache -import-objc-header Sources/Sensor.h Sources/*.swift Upstream/Curve.swift Upstream/EDRView.swift Upstream/Trigger.swift build/Sensor.o -o "$app/MacOS/Solis"
cp Assets/Solis.icns "$app/Resources/"
cp Upstream/ORIGIN Upstream/NOTICE.md "$app/Resources/"
cp Upstream/{Curve,Booster,EDRView}.swift "$app/Resources/"
cp Info.plist "$app/"
codesign -fs - "${app%/Contents}"
