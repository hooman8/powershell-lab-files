param(
    [Parameter(Mandatory)] [string]$Database,
    [string]$SqlitePath = 'sqlite3',
    [switch]$Demo
)

$ErrorActionPreference = 'Stop'
$sqlite = Get-Command $SqlitePath -CommandType Application |
    Select-Object -First 1

if ($Demo) {
    $cpu = 25
    $memory = 60
    $source = 'demo'
} else {
    if (-not $IsWindows) { throw 'Use -Demo on systems other than Windows.' }

    $cpuReading = (Get-CimInstance Win32_Processor |
        Measure-Object -Property LoadPercentage -Average).Average
    $os = Get-CimInstance Win32_OperatingSystem
    if ($null -eq $cpuReading -or $os.TotalVisibleMemorySize -le 0) {
        throw 'CPU or memory data was unavailable.'
    }

    $cpu = [int][Math]::Round($cpuReading)
    $memoryRatio = 1 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize)
    $memory = [int][Math]::Round(100 * $memoryRatio)
    $source = 'windows'
}

$sql = @"
CREATE TABLE IF NOT EXISTS samples (
    id INTEGER PRIMARY KEY,
    sampled_at TEXT NOT NULL,
    cpu_percent INTEGER NOT NULL CHECK (cpu_percent BETWEEN 0 AND 100),
    memory_percent INTEGER NOT NULL CHECK (memory_percent BETWEEN 0 AND 100),
    source TEXT NOT NULL CHECK (source IN ('demo', 'windows'))
);
INSERT INTO samples (sampled_at, cpu_percent, memory_percent, source)
VALUES (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'), $cpu, $memory, '$source');
"@

& $sqlite.Source -batch -bail $Database $sql
if ($LASTEXITCODE -ne 0) { throw "SQLite exited with code $LASTEXITCODE" }
