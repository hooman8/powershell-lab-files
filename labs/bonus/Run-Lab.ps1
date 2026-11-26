$folderName = 'inventory-batch-' + [guid]::NewGuid().ToString('N')
$lab = Join-Path $PWD.Path $folderName
$inbox = Join-Path $lab 'inbox'
$archive = Join-Path $lab 'archive'
$null = New-Item -ItemType Directory -Path $inbox, $archive
$incoming = Join-Path $inbox 'delivery.csv'
Copy-Item -LiteralPath './quality-sample.csv' -Destination $incoming
$database = Join-Path $lab 'inventory.sqlite'

$job = @{
    SourcePath       = $incoming
    Database         = $database
    ArchiveDirectory = $archive
}
try {
    ./Import-Inventory.ps1 @job -SimulateStop BeforeCommit
} catch {
    $_.Exception.Message
}

sqlite3 $database 'SELECT COUNT(*) FROM imports;'
sqlite3 $database 'SELECT COUNT(*) FROM inventory;'
sqlite3 $database 'SELECT COUNT(*) FROM import_findings;'

try {
    ./Import-Inventory.ps1 @job -SimulateStop AfterCommit
} catch {
    $_.Exception.Message
}

sqlite3 $database 'SELECT COUNT(*) FROM imports;'
sqlite3 $database 'SELECT COUNT(*) FROM inventory;'
sqlite3 $database 'SELECT COUNT(*) FROM import_findings;'
@(Get-ChildItem -LiteralPath $archive -Filter '*.csv' -File).Count

$inspect = @'
SELECT data_row, asset_id, status
FROM inventory ORDER BY data_row;
SELECT data_row, COUNT(*) AS findings
FROM import_findings GROUP BY data_row ORDER BY data_row;
'@
sqlite3 -header -column $database $inspect

$result = ./Import-Inventory.ps1 @job
$result | Format-List

sqlite3 $database 'SELECT COUNT(*) FROM inventory;'
$sourceHash = (Get-FileHash -LiteralPath $incoming -Algorithm SHA256).Hash
$archiveHash = (Get-FileHash -LiteralPath $result.ArchivedTo -Algorithm SHA256).Hash
$sourceHash -eq $archiveHash
