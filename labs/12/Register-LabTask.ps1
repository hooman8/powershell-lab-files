$collector = (Resolve-Path -LiteralPath './Collect-Metrics.ps1').ProviderPath
$workDir = Split-Path -Parent $collector
$database = Join-Path $workDir 'scheduled-metrics.sqlite'
$pwshPath = Join-Path $PSHOME 'pwsh.exe'
$sqlitePath = (Get-Command sqlite3 -CommandType Application `
    -ErrorAction Stop | Select-Object -First 1).Source

& $pwshPath -NoProfile -NonInteractive -File $collector `
    -Database $database -SqlitePath $sqlitePath -Demo
if ($LASTEXITCODE -ne 0) { throw 'The manual run failed.' }

$knownDb = (Resolve-Path -LiteralPath $database).ProviderPath
$latest = 'SELECT MAX(id) FROM samples;'
$baselineId = [long](& $sqlitePath $knownDb $latest)
if ($LASTEXITCODE -ne 0) { throw 'Could not read the sample ID.' }
[pscustomobject]@{
    Database = $knownDb
    LatestId = $baselineId
}

$taskName = 'PSMP-Metrics-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
$quotedInputs = '"{0}" -Database "{1}" -SqlitePath "{2}" -Demo' -f `
    $collector, $database, $sqlitePath
$arguments = '-NoProfile -NonInteractive -File ' + $quotedInputs
$action = New-ScheduledTaskAction -Execute $pwshPath `
    -Argument $arguments -WorkingDirectory $workDir

$weekdays = 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'
$sixAM = (Get-Date).Date.AddHours(6)
$schedule = @{
    Weekly     = $true
    DaysOfWeek = $weekdays
    At         = $sixAM
}
$trigger = New-ScheduledTaskTrigger @schedule

$account = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$principal = New-ScheduledTaskPrincipal -UserId $account `
    -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName $taskName -TaskPath '\' -Action $action `
    -Trigger $trigger -Principal $principal -Settings $settings -ErrorAction Stop
