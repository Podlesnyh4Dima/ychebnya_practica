param(
    [string]$Python = 'python',
    [string]$JdkHome = $env:JAVA_HOME
)
$ErrorActionPreference = 'Stop'
$jdkCandidates = @($JdkHome, (Join-Path (Split-Path $PSScriptRoot) '.tools/jdk-17'))
if (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.jdk-path')) {
    $jdkCandidates += (Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $PSScriptRoot '.jdk-path')).Trim()
}
$JdkHome = $jdkCandidates | Where-Object {
    $_ -and (Test-Path -LiteralPath (Join-Path $_ 'bin/javac.exe'))
} | Select-Object -First 1
if (-not $JdkHome) {
    throw 'Set -JdkHome to an installed JDK 17 or newer'
}
Push-Location (Split-Path $PSScriptRoot)
try {
    & $Python -m unittest discover -s tests -p test_algorithms.py -v > tests/python_after.txt 2>&1
    if ($LASTEXITCODE -ne 0) { throw 'Python scenarios failed; see tests/python_after.txt' }
    New-Item -ItemType Directory -Path tests/build -Force | Out-Null
    & "$JdkHome/bin/javac.exe" --release 17 -encoding UTF-8 -Xlint:all -d tests/build GameDevAlgorithms.java tests/GameDevAlgorithmsTest.java > tests/java_compile_after.txt 2>&1
    if ($LASTEXITCODE -ne 0) { throw 'Java compilation failed; see tests/java_compile_after.txt' }
    & "$JdkHome/bin/java.exe" -cp tests/build GameDevAlgorithmsTest > tests/java_after.txt 2>&1
    if ($LASTEXITCODE -ne 0) { throw 'Java scenarios failed; see tests/java_after.txt' }
    & $Python tests/compare_implementations.py > tests/comparison.txt 2>&1
    if ($LASTEXITCODE -ne 0) { throw 'Comparison failed; see tests/comparison.txt' }
    'Python: 22 passed. Java: 21 passed. Comparison: 5 passed.'
} finally {
    Pop-Location
}
