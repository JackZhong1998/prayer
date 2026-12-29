#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
"${SWIFTC:-swiftc}" -module-cache-path "$work/modules" Tide/Devotion.swift Tests/Prayer/main.swift -o "$work/test"
"$work/test"
