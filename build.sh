#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=${OUT:-build}/Solis.app/Contents
shasum -a 256 -c Upstream/SHA256
mkdir -p "$app/MacOS" "$app/Resources" build/cache
mkdir -p "$app/Helpers"
swiftc -target arm64-apple-macosx13.0 -O -swift-version 5 -module-cache-path build/cache Sources/{LUT,HDR,PanelSpec}.swift Helper/*.swift -o "$app/Helpers/SolisLUT"
codesign -fs - "$app/Helpers/SolisLUT"
clang -target arm64-apple-macosx13.0 -fobjc-arc -c Sources/Sensor.m -o build/Sensor.o
swiftc -target arm64-apple-macosx13.0 -O -swift-version 5 -module-cache-path build/cache -import-objc-header Sources/Sensor.h Sources/*.swift Upstream/EDRView.swift Upstream/Trigger.swift build/Sensor.o -o "$app/MacOS/Solis"
cp -R Assets/{en,zh-Hans}.lproj "$app/Resources/"
cp Assets/Solis.icns "$app/Resources/"
cp Upstream/ORIGIN Upstream/NOTICE.md "$app/Resources/"
cp Info.plist "$app/"
codesign -fs - "${app%/Contents}"
