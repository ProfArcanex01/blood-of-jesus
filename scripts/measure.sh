#!/bin/bash
# Usage: ./scripts/measure.sh visible|hidden [output.csv]
# The observer reads only the PID of this checkout's packaged executable.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
    visible) visible=1 ;;
    hidden) visible=0 ;;
    *) echo "Choose visible or hidden." >&2; exit 1 ;;
esac
file="${2:-build/$1.csv}"
mkdir -p build
pid=$(ps -axo pid=,comm= | awk -v exe="$PWD/dist/Blood of Jesus.app/Contents/MacOS/Vigil" 'index($0,exe)>0 && substr($0,length($0)-length(exe)+1)==exe {print $1}')
if [[ ! "$pid" =~ ^[0-9]+$ ]]; then
    echo "Launch exactly one copy of this checkout’s app." >&2
    exit 1
fi
xcrun clang -Wall -Werror -O2 -fobjc-arc -framework Foundation -framework CoreGraphics scripts/measure.m -o build/observer
set -o noclobber
build/observer "$pid" "$visible" > "$file"
awk -f scripts/report.awk "$file"
