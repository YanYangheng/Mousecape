#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
git submodule update --init --recursive
sparkle=Mousecape/Mousecape/external/Sparkle
if git -C "$sparkle" apply --check "$PWD/patches/Sparkle-macos12.patch" 2>/dev/null; then
    git -C "$sparkle" apply "$PWD/patches/Sparkle-macos12.patch"
elif ! git -C "$sparkle" apply --reverse --check "$PWD/patches/Sparkle-macos12.patch" 2>/dev/null; then
    echo 'Sparkle patch does not match the dependency; inspect local changes.' >&2
    exit 1
fi
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodebuild -project Mousecape/Mousecape.xcodeproj -scheme Mousecape -configuration Debug -derivedDataPath build/DerivedData build
