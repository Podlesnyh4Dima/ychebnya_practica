param(
    [string]$PostgresBin = 'C:/Program Files/PostgreSQL/18/bin',
    [ValidateSet('before', 'after')][string]$Phase = 'after'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot
$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ('codex-studio-tests-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $scratch | Out-Null
$dataDir = Join-Path $scratch 'data'
$secretFile = Join-Path $scratch 'password.txt'
$savedPassword = $env:PGPASSWORD
$savedEncoding = $env:PGCLIENTENCODING
$env:PGPASSWORD = [guid]::NewGuid().ToString('N')
$env:PGCLIENTENCODING = 'UTF8'
[System.IO.File]::WriteAllText($secretFile, $env:PGPASSWORD, [System.Text.UTF8Encoding]::new($false))
$started = $false
try {
    & "$PostgresBin/initdb.exe" -D $dataDir -U studio_owner --auth=scram-sha-256 --encoding=UTF8 --locale=C --pwfile=$secretFile *> (Join-Path $scratch 'initdb.log')
    if ($LASTEXITCODE -ne 0) { throw "initdb failed; see $scratch/initdb.log" }
    $ctlArgs = 'start -D "' + $dataDir + '" -l "' + (Join-Path $scratch 'server.log') + '" -o "-h 127.0.0.1 -p 55439" -w -t 25'
    $controller = Start-Process -FilePath "$PostgresBin/pg_ctl.exe" -ArgumentList $ctlArgs -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $scratch 'start.out') -RedirectStandardError (Join-Path $scratch 'start.err')
    if (-not $controller.WaitForExit(30000)) { throw "pg_ctl timed out; see $scratch/server.log" }
    if ($controller.ExitCode -ne 0) { throw "pg_ctl failed; see $scratch/server.log" }
    $started = $true
    $connection = @('-X', '-w', '-h', '127.0.0.1', '-p', '55439', '-U', 'studio_owner', '-v', 'ON_ERROR_STOP=1')
    & "$PostgresBin/psql.exe" @connection -d postgres -c 'CREATE DATABASE studio_practice;' *> (Join-Path $scratch 'create.log')
    if ($LASTEXITCODE -ne 0) { throw 'Database creation failed' }
    & "$PostgresBin/psql.exe" @connection -d studio_practice -f (Join-Path $projectRoot 'database/schema.sql') -f (Join-Path $projectRoot 'database/demo_data.sql') *> (Join-Path $scratch 'deploy.log')
    if ($LASTEXITCODE -ne 0) { throw "Deployment failed; see $scratch/deploy.log" }
    $log = Join-Path $PSScriptRoot "database_$Phase.txt"
    & "$PostgresBin/psql.exe" @connection -d studio_practice -f (Join-Path $PSScriptRoot 'database_constraints.sql') *> $log
    $testExitCode = $LASTEXITCODE
    Get-Content -LiteralPath $log | Select-Object -Last 25
    if ($testExitCode -ne 0) { throw "Database scenarios failed; see $log" }
} finally {
    if ($started) {
        & "$PostgresBin/pg_ctl.exe" stop -D $dataDir -m fast -w -t 25 *> (Join-Path $scratch 'stop.log')
    }
    $env:PGPASSWORD = $savedPassword
    $env:PGCLIENTENCODING = $savedEncoding
    if (Test-Path -LiteralPath $secretFile) { Remove-Item -LiteralPath $secretFile }
}
