# Local Web export helper for Survivor Arena (Godot 4.7)
# Requires: Godot on PATH + matching export templates installed.

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

python -X utf8 (Join-Path $Root "tools/build_web.py")
if ($LASTEXITCODE -ne 0) {
    throw "Web build failed (exit $LASTEXITCODE)."
}
Write-Host "Example: npx --yes serve build/web"
