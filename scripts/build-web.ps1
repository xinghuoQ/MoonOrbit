# Build the MoonBit bridge as a JavaScript ES module and copy it into web/.
# Usage: .\scripts\build-web.ps1

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $repoRoot

try {
    $source = Join-Path $repoRoot "_build/js/release/build/src/bridge/bridge.js"
    $dest = Join-Path $repoRoot "web/bridge.js"

    Write-Host "Building MoonBit JS target (release)..."
    moon build --target js --release
    if ($LASTEXITCODE -ne 0) {
        Write-Error "moon build failed with exit code $LASTEXITCODE."
        exit $LASTEXITCODE
    }

    if (-not (Test-Path $source)) {
        Write-Error "Build artifact not found: $source"
        exit 1
    }

    Copy-Item -Path $source -Destination $dest -Force
    Write-Host "Copied $source -> $dest"
    Write-Host ""
    Write-Host "Start a local static server with:"
    Write-Host "  python -m http.server 8080 --directory web"
    Write-Host "Then open http://localhost:8080/"
}
finally {
    Pop-Location
}
