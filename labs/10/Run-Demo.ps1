$database = Join-Path $PWD.Path 'metrics.sqlite'
./Collect-Metrics.ps1 -Database $database -Demo
./Collect-Metrics.ps1 -Database $database -Demo

$read = 'SELECT * FROM samples ORDER BY id;'
sqlite3 -header -column $database $read

$summary = @'
SELECT source, COUNT(*) AS samples,
       ROUND(AVG(cpu_percent), 1) AS average_cpu,
       MAX(memory_percent) AS peak_memory
FROM samples
GROUP BY source;
'@

sqlite3 -header -column $database $summary

$spike = @'
WITH readings(sample_utc, cpu) AS (
    VALUES ('06:00', 20), ('06:05', 95), ('06:15', 35)
)
SELECT COUNT(*) AS readings,
       ROUND(AVG(cpu), 1) AS mean_cpu,
       MAX(cpu) AS peak_cpu,
       (SELECT sample_utc FROM readings
        ORDER BY cpu DESC, sample_utc LIMIT 1) AS peak_at
FROM readings;
'@
sqlite3 -header -column ':memory:' $spike

$practiceName = 'practice-' + [guid]::NewGuid().ToString('N') + '.sqlite'
$practiceDb = Join-Path $PWD.Path $practiceName
Copy-Item -LiteralPath $database -Destination $practiceDb

$edit = @'
UPDATE samples SET cpu_percent = 30 WHERE id = 2 AND source = 'demo';
SELECT id, cpu_percent FROM samples WHERE id = 2;
DELETE FROM samples WHERE id = 2 AND source = 'demo';
SELECT COUNT(*) AS remaining FROM samples;
'@

sqlite3 -batch -bail -header -column $practiceDb $edit
