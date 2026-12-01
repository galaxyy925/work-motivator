$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
dotnet restore NiuMaWidget.csproj
dotnet run --project Tests/NiuMaWidget.LogicTests.csproj -c Release
if (Test-Path publish/win-x64) { Remove-Item publish/win-x64 -Recurse -Force }
dotnet publish NiuMaWidget.csproj -c Release -r win-x64 --self-contained true `
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true `
  -p:DebugType=None -o publish/win-x64