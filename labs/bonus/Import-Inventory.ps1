param(
    [Parameter(Mandatory)] [string]$SourcePath,
    [Parameter(Mandatory)] [string]$Database,
    [Parameter(Mandatory)] [string]$ArchiveDirectory,
    [ValidateSet('None', 'BeforeCommit', 'AfterCommit')]
    [string]$SimulateStop = 'None'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Get-InventoryFindings.ps1')

$source = (Resolve-Path -LiteralPath $SourcePath).ProviderPath
$bytes = [IO.File]::ReadAllBytes($source)
$digest = [Security.Cryptography.SHA256]::HashData($bytes)
$hash = [Convert]::ToHexString($digest)
$utf8 = [Text.UTF8Encoding]::new($false, $true)
$csv = $utf8.GetString($bytes).TrimStart([char]0xFEFF)
$rows = @(ConvertFrom-Csv -InputObject $csv)
$findings = @(Get-InventoryFindings -Rows $rows)

$rejected = [System.Collections.Generic.HashSet[int]]::new()
foreach ($finding in $findings) {
    $null = $rejected.Add($finding.DataRow)
}

$accepted = @(for ($i = 0; $i -lt $rows.Count; $i++) {
    if ($rejected.Contains($i + 1)) { continue }
    $row = $rows[$i]
    [pscustomobject]@{
        DataRow   = $i + 1
        AssetId   = $row.AssetId.Trim()
        Status    = $row.Status.Trim()
        RetiredOn = ([string]$row.RetiredOn).Trim()
    }
})

$payload = @{
    InputRows    = $rows.Count
    RejectedRows = $rejected.Count
    Accepted     = $accepted
    Findings     = $findings
} | ConvertTo-Json -Depth 5 -Compress
$payloadHex = [Convert]::ToHexString([Text.Encoding]::UTF8.GetBytes($payload))

$stopSql = if ($SimulateStop -eq 'BeforeCommit') { '.exit 42' }
$sql = @"
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS imports (
    file_hash TEXT NOT NULL PRIMARY KEY,
    input_rows INTEGER NOT NULL,
    rejected_rows INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS inventory (
    file_hash TEXT NOT NULL REFERENCES imports(file_hash),
    data_row INTEGER NOT NULL,
    asset_id TEXT NOT NULL,
    status TEXT NOT NULL,
    retired_on TEXT,
    PRIMARY KEY (file_hash, data_row)
);
CREATE TABLE IF NOT EXISTS import_findings (
    file_hash TEXT NOT NULL REFERENCES imports(file_hash),
    data_row INTEGER NOT NULL,
    code TEXT NOT NULL,
    PRIMARY KEY (file_hash, data_row, code)
);

BEGIN IMMEDIATE;
CREATE TEMP TABLE pending AS
SELECT CAST(X'$payloadHex' AS TEXT) AS body
WHERE NOT EXISTS (SELECT 1 FROM imports WHERE file_hash = '$hash');

INSERT INTO imports
SELECT '$hash', json_extract(body, '$.InputRows'),
       json_extract(body, '$.RejectedRows')
FROM pending;

INSERT INTO inventory
SELECT '$hash', json_extract(a.value, '$.DataRow'),
       json_extract(a.value, '$.AssetId'),
       json_extract(a.value, '$.Status'),
       NULLIF(json_extract(a.value, '$.RetiredOn'), '')
FROM pending AS p, json_each(p.body, '$.Accepted') AS a;

INSERT INTO import_findings
SELECT '$hash', json_extract(f.value, '$.DataRow'),
       json_extract(f.value, '$.Code')
FROM pending AS p, json_each(p.body, '$.Findings') AS f;

$stopSql
COMMIT;

SELECT CASE WHEN EXISTS (SELECT 1 FROM pending) THEN 'Imported'
            ELSE 'AlreadyImported' END AS Result,
       input_rows AS InputRows, input_rows - rejected_rows AS AcceptedRows,
       rejected_rows AS RejectedRows
FROM imports WHERE file_hash = '$hash';
"@

$sqlite = Get-Command sqlite3 -CommandType Application | Select-Object -First 1
$reply = $sql | & $sqlite.Source -batch -bail -json -cmd '.timeout 5000' $Database
if ($LASTEXITCODE -eq 42 -and $SimulateStop -eq 'BeforeCommit') {
    throw 'Simulated stop before commit.'
}
if ($LASTEXITCODE -ne 0) { throw "SQLite exited with code $LASTEXITCODE." }
$summary = ($reply -join "`n") | ConvertFrom-Json

if ($SimulateStop -eq 'AfterCommit') {
    throw 'Simulated stop after commit and before archiving.'
}

$archiveRoot = (Resolve-Path -LiteralPath $ArchiveDirectory).ProviderPath
$archivePath = Join-Path $archiveRoot "$hash.csv"
$tempName = "$hash-$([guid]::NewGuid().ToString('N')).tmp"
$tempPath = Join-Path $archiveRoot $tempName

try {
    [IO.File]::WriteAllBytes($tempPath, $bytes)
    [IO.File]::Move($tempPath, $archivePath, $true)
} finally {
    [IO.File]::Delete($tempPath)
}

[pscustomobject]@{
    Result       = $summary.Result
    InputRows    = $summary.InputRows
    AcceptedRows = $summary.AcceptedRows
    RejectedRows = $summary.RejectedRows
    ArchivedTo   = $archivePath
}
