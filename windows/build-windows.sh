#!/bin/zsh
set -e
cd "$(dirname "$0")"
DOTNET="${DOTNET:-dotnet}"
if [ -x "../.dotnet/dotnet" ]; then
    DOTNET="../.dotnet/dotnet"
fi

"$DOTNET" restore WorkMotivator.csproj
"$DOTNET" run --project Tests/WorkMotivator.LogicTests.csproj -c Release
rm -rf publish/win-x64
"$DOTNET" publish WorkMotivator.csproj -c Release -r win-x64 --self-contained true \
    -p:PublishSingleFile=true \
    -p:IncludeNativeLibrariesForSelfExtract=true \
    -p:DebugType=None \
    -o publish/win-x64