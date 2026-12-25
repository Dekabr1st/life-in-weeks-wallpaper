#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
mkdir -p build
xcrun swiftc -swift-version 5 -module-cache-path "$PWD/build/cache" macOS/{Artwork,Editing,Model,Photo}.swift Tests/main.swift -o build/Tests
cd build
./Tests
