param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('Python', 'Java', 'PostgreSQL')][string]$Suite,
    [Parameter(Mandatory=$true)][string]$Python
)
$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot
Set-Location -LiteralPath $root
$Host.UI.RawUI.WindowTitle = "$Suite - practice tests"
try {
    $screen = $Host.UI.RawUI
    $width = [Math]::Min(140, $screen.MaxPhysicalWindowSize.Width)
    $height = [Math]::Min(44, $screen.MaxPhysicalWindowSize.Height)
    $screen.BufferSize = New-Object System.Management.Automation.Host.Size ($width, 3000)
    $screen.WindowSize = New-Object System.Management.Automation.Host.Size ($width, $height)
} catch {
    # Some terminal hosts manage their own window dimensions.
}
Clear-Host
Write-Host "$Suite - automated checks" -ForegroundColor Cyan
Write-Host ''

if ($Suite -eq 'Python') {
    & $Python -m unittest discover -s tests -p test_algorithms.py -v
    if ($LASTEXITCODE -ne 0) { throw 'Python tests failed' }
} elseif ($Suite -eq 'Java') {
    $java = Join-Path $root '.tools/jdk-17/bin/java.exe'
    & $java -cp tests/build GameDevAlgorithmsTest
    if ($LASTEXITCODE -ne 0) { throw 'Java tests failed' }
    Write-Host ''
    Write-Host 'Python / Java comparison' -ForegroundColor Cyan
    & $Python tests/compare_implementations.py
    if ($LASTEXITCODE -ne 0) { throw 'Comparison failed' }
} else {
    & (Join-Path $PSScriptRoot 'run_database_tests.ps1')
    if (-not $?) { throw 'PostgreSQL tests failed' }
}
Write-Host ''
Write-Host 'All checks passed. Ready for screenshot.' -ForegroundColor Green
[System.IO.File]::WriteAllText((Join-Path $PSScriptRoot "build/screen_$Suite.ready"), 'PASS')
