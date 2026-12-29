#!/bin/bash
# Offline only. Trial.swift exercises the live display and is deliberately excluded.
set -euo pipefail
cd "$(dirname "$0")/.."
shasum -a 256 -c Upstream/SHA256
tmp=$(mktemp -d "${TMPDIR:-/tmp}/solis-check.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
compiler=(swiftc -swift-version 5 -module-cache-path "$tmp/cache")
"${compiler[@]}" -typecheck -module-name Solis -import-objc-header Sources/Sensor.h Sources/*.swift Upstream/{Curve,EDRView,Trigger}.swift
common=(Upstream/Curve.swift Sources/CoreScope.swift Sources/Adaptive.swift)
check() {
    "${compiler[@]}" "$@" -o "$tmp/check"
    "$tmp/check"
}
check "${common[@]}" Tests/CoreScopeCheck.swift
check "${common[@]}" Tests/AdaptiveCheck.swift
check "${common[@]}" Sources/HDR.swift Tests/HDR/main.swift
cat > "$tmp/main.swift" <<'SWIFT'
func reading(_ key: String) -> Double { fatalError("Unexpected sensor read: \(key)") }
testPolicy()
testWake()
SWIFT
check Sources/Wake.swift Sources/Policy.swift Tests/Check.swift "$tmp/main.swift"
