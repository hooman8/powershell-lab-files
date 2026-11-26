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

$reloaded = @(Import-Csv -LiteralPath $exportPath -Delimiter '|')
$reloaded.Count
$reloaded[0].AssetId
$reloaded[0].DisplayName
$reloaded[0].Office

$line = (Get-Content -LiteralPath $exportPath)[1]
($line.Split('|')).Count
$reloaded[0].PSObject.Properties.Name -join ', '

$previous = (Get-FileHash -LiteralPath $exportPath).Hash
try {
    Export-InventoryRows -Rows @() -Path $exportPath
} catch {
    $_.Exception.Message
}
(Get-FileHash -LiteralPath $exportPath).Hash -eq $previous
