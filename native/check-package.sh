#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/dist/ProtonVault.app"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ditto "$app" "$work/ProtonVault.app"
copy="$work/ProtonVault.app"
codesign --verify --deep --strict "$copy"
accessor=$(find .build -path '*/Release/*/DerivedSources/resource_bundle_accessor.swift' -print -quit)
test -n "$accessor"
cat > "$work/main.swift" <<'SWIFT'
import AppKit
for name in ["crossover", "parallels"] {
    guard let url = Bundle.module.url(forResource: name, withExtension: "png"),
          let image = NSImage(contentsOf: url), image.isValid else { fatalError(name) }
    print(url.path)
}
SWIFT
swiftc "$accessor" "$work/main.swift" -o "$copy/Contents/MacOS/ResourceCheck"
(cd "$work" && "$copy/Contents/MacOS/ResourceCheck")
test "$(plutil -extract CFBundleShortVersionString raw "$copy/Contents/Info.plist")" = 2.1.0
test "$(plutil -extract CFBundleVersion raw "$copy/Contents/Info.plist")" = 8
