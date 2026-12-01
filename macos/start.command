#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP="牛马打气站.app"
BINARY="$APP/Contents/MacOS/SalaryWidget"
if [ ! -x "$BINARY" ]; then
    ./build.sh
fi
open "$APP"
