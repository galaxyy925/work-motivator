#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP="Work Motivator.app"
BINARY="$APP/Contents/MacOS/WorkMotivator"
if [ ! -x "$BINARY" ]; then
    ./build.sh
fi
open "$APP"
