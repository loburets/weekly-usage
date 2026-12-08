#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
app="build/Weekly Usage.app"
mkdir -p "$app/Contents/MacOS"
swiftc -target "$(uname -m)-apple-macosx14.0" -O -module-cache-path build/ModuleCache -module-name WeeklyUsage \
  Sources/*.swift -o "$app/Contents/MacOS/WeeklyUsage"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
printf 'Built %s/%s\n' "$PWD" "$app"
