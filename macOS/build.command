#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
out="$PWD/../build"
mkdir -p "$out"
tmp=$(mktemp -d "$out/temp.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
bundle="$tmp/Недели.app"
mkdir -p "$bundle/Contents/MacOS"
for arch in arm64 x86_64; do
  xcrun swiftc -swift-version 5 -target "$arch-apple-macosx14.0" -module-cache-path "$out/cache" -O *.swift -o "$tmp/$arch"
done
bin="$bundle/Contents/MacOS/Weeks"
xcrun lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$bin"
xcrun lipo "$bin" -verify_arch arm64
xcrun lipo "$bin" -verify_arch x86_64
cp Info.plist "$bundle/Contents/"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
ditto -c -k --norsrc --keepParent "$bundle" "$tmp/Weeks-macOS.zip"
python3 ../Tests/package.py "$tmp/Weeks-macOS.zip" "$out/Weeks-macOS.zip"
echo "Built $out/Weeks-macOS.zip"
