#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
swiftc -module-cache-path "${TMPDIR:-/tmp}/tideSwiftCache" -parse Tide/*.swift
plutil -lint Tide.xcodeproj/project.pbxproj
swiftc -module-cache-path "${TMPDIR:-/tmp}/tideSwiftCache" -typecheck Tide/{Swim,Atlas,Route,Whale}.swift Preview/main.swift
swiftc -module-cache-path "${TMPDIR:-/tmp}/tideSwiftCache" -typecheck Tide/{Swim,Atlas,Route,Whale}.swift Preview/Room/main.swift
swiftc -module-cache-path "${TMPDIR:-/tmp}/tideSwiftCache" -typecheck Tide/{Swim,Atlas,Route,Whale}.swift Preview/Visit/main.swift
swiftc -module-cache-path "${TMPDIR:-/tmp}/tideSwiftCache" -O Tide/{Swim,Atlas,Route}.swift Tests/main.swift -o "$work/test"
"$work/test"
