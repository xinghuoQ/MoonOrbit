# Build in place. No Wasm files are copied into the web shell.
$ErrorActionPreference = "Stop"
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    moon build --target wasm-gc --release --deny-warn
    if ($LASTEXITCODE -ne 0) { throw "MoonBit Wasm-GC build failed." }

    $root = "_build/wasm-gc/release"
    $bridge = Get-Item -LiteralPath "$root/build/src/bridge/bridge.wasm"
    if ($bridge.Length -eq 0) { throw "Empty Wasm-GC bridge." }
    Get-ChildItem -LiteralPath $root -Recurse -File -Filter "*.wasm" |
        Sort-Object FullName |
        ForEach-Object {
            "{0}  {1:F2} KB" -f (Resolve-Path -Relative $_.FullName), ($_.Length / 1KB)
        }
} finally {
    Pop-Location
}
