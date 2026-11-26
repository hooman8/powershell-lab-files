Get-ScheduledTaskInfo -TaskName $taskName -TaskPath '\' |
    Select-Object LastRunTime, LastTaskResult, NextRunTime

& $sqlitePath -header -column $database 'SELECT * FROM samples ORDER BY id;'

$since = @"
SELECT id, sampled_at, cpu_percent, source
FROM samples WHERE id > $baselineId ORDER BY id;
"@
& $sqlitePath -header -column $knownDb $since

$registered = Get-ScheduledTask -TaskName $taskName -TaskPath '\'
$registered.Actions | Format-List Execute, Arguments, WorkingDirectory
