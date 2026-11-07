param([switch]$SkipDemo)

$ErrorActionPreference = "Stop"
$BundleRoot = Split-Path -Parent $MyInvocation.MyCommand.Path

function Resolve-BundlePath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name
    )

    return (Resolve-Path (Join-Path $BundleRoot $Name)).Path
}

function Invoke-AcceptanceStep {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,
        [Parameter(Mandatory = $true)]
        [string]$Executable,
        [string[]]$Arguments = @()
    )

    Write-Host ""
    Write-Host "=== $Name ==="
    & $Executable @Arguments

    $code = $LASTEXITCODE
    if ($code -ne 0) {
        Write-Host "FAIL: $Name exited with code $code"
        exit $code
    }
}

Write-Host ""
Write-Host "=== Build provenance ==="
Get-Content (Resolve-BundlePath "GUIYOM_BUILD_PROVENANCE")

# The demo intentionally loads its sample assets by relative path. Run every
# acceptance process from the producer-owned bundle root so the same directory
# is self-contained regardless of the transport checkout's location.
Push-Location $BundleRoot

# File-writing unit fixtures use the project-owned scratch path in this bundle.
New-Item -ItemType Directory -Force -Path (Join-Path $BundleRoot "build/tmp") | Out-Null

Invoke-AcceptanceStep "native Windows unit suite" (Resolve-BundlePath "guiyom-unit-tests.exe")
Invoke-AcceptanceStep "Skia bridge smoke" (Resolve-BundlePath "test-skia.exe")

if (-not $SkipDemo) {
    Write-Host ""
    Write-Host "=== Interactive Guiyom demo ==="
    Write-Host "Check window creation, render/present, repaint, keyboard/mouse input, focus, and orderly shutdown."
    Write-Host "Check List View scrollbar thumb drag and mouse-wheel scrolling."
    Write-Host "Check resize cursor returns to the normal arrow after entering the client area."
    Invoke-AcceptanceStep "interactive Guiyom demo" (Resolve-BundlePath "guiyom-demo.exe")
}
else {
    Write-Host ""
    Write-Host "PARTIAL: interactive demo skipped; full Windows native acceptance is not complete."
}

Pop-Location

Write-Host ""
Write-Host "PASS: requested Windows native acceptance steps passed"
exit 0
