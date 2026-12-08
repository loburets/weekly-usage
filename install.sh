#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
source_app="build/Weekly Usage.app"
applications="/Applications"
if [[ ! -w "$applications" ]]; then
    applications="$HOME/Applications"
fi
mkdir -p "$applications"
target_app="$applications/Weekly Usage.app"

# Verify the build before replacing the installed copy.
codesign --verify --strict "$source_app"
ditto "$source_app" "$target_app"
codesign --verify --strict "$target_app"
# Close older copies so macOS launches the installed bundle.
pkill -TERM -x -u "$(id -u)" WeeklyUsage 2>/dev/null || true
open -n "$target_app"
printf 'Installed %s\n' "$target_app"
