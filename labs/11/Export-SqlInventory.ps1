$workName = 'psmp-export-' + [guid]::NewGuid().ToString('N')
$workPath = Join-Path ([IO.Path]::GetTempPath()) $workName
$null = New-Item -ItemType Directory -Path $workPath
$exportPath = Join-Path $workPath 'inventory.psv'

$sampleRows = @'
[
  {"AssetId":"0007","DisplayName":"Dock | USB-C","Office":"Montréal"},
  {"AssetId":"0012","DisplayName":"Spare monitor","Office":"North Lab"}
]
'@ | ConvertFrom-Json

function Export-InventoryRows {
    param([object[]]$Rows, [string]$Path)

    if ($Rows.Count -eq 0) {
        throw 'The query returned zero rows. Check whether an empty export is expected.'
    }
    $Rows | Select-Object AssetId, DisplayName, Office |
        Export-Csv -LiteralPath $Path -Delimiter '|' -UseQuotes AsNeeded `
            -NoTypeInformation -Encoding utf8NoBOM -ErrorAction Stop
}

Export-InventoryRows -Rows $sampleRows -Path $exportPath
Get-Content -LiteralPath $exportPath

$query = @'
SELECT AssetId, DisplayName, Office
FROM dbo.SupportInventory
ORDER BY AssetId;
'@

$connection = @{
    ServerInstance = 'sql-lab.example.test'
    Database       = 'SupportLab'
    Encrypt        = 'Mandatory'
    ErrorAction    = 'Stop'
}
$rows = @(Invoke-Sqlcmd @connection -Query $query)
Export-InventoryRows -Rows $rows -Path $exportPath
