$inputPath = Join-Path $PWD.Path 'quality-sample.csv'

@'
AssetId,Status,RetiredOn
EQ-101,Active,
EQ-102,Retired,2025-02-15
EQ-103,Active,
EQ-103,Active,
EQ-104,Retired,2025-02-30
,Skipped,
'@ | Set-Content -LiteralPath $inputPath -Encoding utf8NoBOM

. ./Get-InventoryFindings.ps1

$rows = @(Import-Csv -LiteralPath $inputPath -ErrorAction Stop)
$findings = @(Get-InventoryFindings -Rows $rows)
$rejectedRows = @($findings.DataRow | Sort-Object -Unique)

$findings | Format-Table DataRow, AssetId, Code, Detail
$findings | Group-Object Code | Format-Table Name, Count
[pscustomobject]@{
    Rows     = $rows.Count
    Accepted = $rows.Count - $rejectedRows.Count
    Rejected = $rejectedRows.Count
    Findings = $findings.Count
} | Format-List Rows, Accepted, Rejected, Findings

$reportPath = Join-Path $PWD.Path 'quality-report.csv'
if ($findings.Count) {
    $findings | Export-Csv -LiteralPath $reportPath -NoTypeInformation
} else {
    'DataRow,AssetId,Code,Detail' | Set-Content -LiteralPath $reportPath
}

$correctedPath = Join-Path $PWD.Path 'quality-corrected.csv'
$corrected = @(Import-Csv -LiteralPath $inputPath)
$corrected[3].AssetId = 'EQ-105'
$corrected[4].RetiredOn = '2025-02-28'
$corrected[5].AssetId = 'EQ-106'
$corrected[5].Status = 'Active'
$corrected | Export-Csv -LiteralPath $correctedPath -NoTypeInformation

$reloaded = @(Import-Csv -LiteralPath $correctedPath)
$after = @(Get-InventoryFindings -Rows $reloaded)
[pscustomobject]@{
    Rows = $reloaded.Count
    Findings = $after.Count
} | Format-List Rows, Findings

$reloaded[0].RetiredOn = '2025-02-28'
Get-InventoryFindings -Rows $reloaded |
    Format-Table DataRow, AssetId, Code
