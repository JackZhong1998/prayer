#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
xcrun coremlcompiler compile Tide/SkySegSmall.mlpackage "$work"
swiftc -module-cache-path "${TMPDIR:-/tmp}/tideSwiftCache" Tide/Skyline.swift Tests/Sky/main.swift -o "$work/sky"
"$work/sky" "$work/SkySegSmall.mlmodelc"
