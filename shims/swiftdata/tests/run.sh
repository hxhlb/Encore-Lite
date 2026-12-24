#!/bin/bash
# run.sh [test ...]: tests the SwiftData backport on this Mac, as macOS code under another module name (macOS has its own SwiftData)
HERE=$(cd "$(dirname "$0")" && pwd); W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; cd "$W" || exit 1
F="-target arm64-apple-macosx14.0 -suppress-warnings -swift-version 5"
mkdir src
for f in "$HERE"/../*.swift; do sed 's/SwiftData\./OurData./g' "$f" > "src/$(basename "$f")"; done
swiftc $F -g -enable-testing -parse-as-library -module-name OurData -emit-module -emit-library -static src/*.swift -o libOurData.a || exit 1
for t in ${@:-store migrate}; do
    python3 "$HERE/expand.py" "$HERE/$t.swift" | sed 's/import SwiftData/import OurData/; s/SwiftData\./OurData./g' > $t.x.swift
    swiftc $F -D OURS -g -parse-as-library -I . $t.x.swift libOurData.a -o $t || exit 1
    ./$t || { r=$?; echo "$t ended with $r"; exit 1; }
done
