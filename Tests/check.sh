#!/bin/bash
# Offline only. Trial.swift exercises the live display and is deliberately excluded.
set -euo pipefail
cd "$(dirname "$0")/.."
shasum -a 256 -c Upstream/SHA256
tmp=$(mktemp -d "${TMPDIR:-/tmp}/solis-check.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
compiler=(swiftc -swift-version 5 -module-cache-path "$tmp/cache")
"${compiler[@]}" -typecheck -module-name Solis -import-objc-header Sources/Sensor.h Sources/*.swift Upstream/{EDRView,Trigger}.swift
check() {
    "${compiler[@]}" Sources/PanelSpec.swift "$@" -o "$tmp/check"
    "$tmp/check"
}
check Sources/Adaptive.swift Tests/AdaptiveCheck.swift
check Sources/Adaptive.swift Sources/HDR.swift Tests/HDR/main.swift
cat > "$tmp/main.swift" <<'SWIFT'
func reading(_ key: String) -> Double { fatalError("Unexpected sensor read: \(key)") }
testPolicy()
testWake()
SWIFT
check Sources/Wake.swift Sources/Policy.swift Tests/Check.swift "$tmp/main.swift"
check Sources/{LUT,HDR}.swift Helper/Session.swift Tests/Recovery/main.swift
printf '1.4 3\n' | "$tmp/check" --pipe >/dev/null
printf '1.4 3\nstop\n' | "$tmp/check" --pipe >/dev/null
printf '2 3.2\nstop\n' | "$tmp/check" --pipe --500 >/dev/null
printf '2 3.2\n' | "$tmp/check" --pipe --reject >/dev/null
printf '2 2\n' | "$tmp/check" --pipe --500 --reject >/dev/null
echo 'In-memory LUT pipe EOF and normal stop OK'
