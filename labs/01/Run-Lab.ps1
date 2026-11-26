$lab = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $lab
$sourcePath = Join-Path $lab 'source.csv'
$destinationPath = Join-Path $lab 'destination.csv'

@'
Sku,Name,Location
R100,Docking station,Storage
R200,Monitor,Storage
R300,Keyboard,Service desk
'@ | Set-Content -LiteralPath $sourcePath -Encoding utf8NoBOM

@'
Sku,Name,Location
R100,Docking station,Storage
R200,Monitor,Lab
R400,Headset,Service desk
'@ | Set-Content -LiteralPath $destinationPath -Encoding utf8NoBOM

function Get-InventoryIndex {
    param([string]$Path)

    $records = @(Import-Csv -LiteralPath $Path -ErrorAction Stop)
    if ($records.Count -eq 0) {
        throw "No inventory records in $Path"
    }
    $headers = $records[0].PSObject.Properties.Name
    foreach ($required in 'Sku', 'Name', 'Location') {
        if ($required -cnotin $headers) {
            throw "Missing CSV column '$required' in $Path"
        }
    }

    $index = @{}
    foreach ($record in $records) {
        $sku = ([string]$record.Sku).Trim()
        if ([string]::IsNullOrWhiteSpace($sku)) {
            throw "Missing SKU in $Path"
        }
        if ($index.ContainsKey($sku)) {
            throw "Duplicate SKU '$sku' in $Path"
        }
        $index[$sku] = $record
    }
    return $index
}

$source = Get-InventoryIndex -Path $sourcePath
$destination = Get-InventoryIndex -Path $destinationPath

$fields = 'Name', 'Location'
$allSkus = (@($source.Keys) + @($destination.Keys)) | Sort-Object -Unique

$report = foreach ($sku in $allSkus) {
    $before = $source[$sku]
    $after = $destination[$sku]
    $changedFields = @()

    if ($null -eq $before) {
        $status = 'Destination only'
    } elseif ($null -eq $after) {
        $status = 'Missing from destination'
    } else {
        $changedFields = @($fields | Where-Object { $before.$_ -cne $after.$_ })
        $status = if ($changedFields.Count) { 'Changed' } else { 'Match' }
    }

    [pscustomobject]@{
        Sku                 = $sku
        Status              = $status
        ChangedFields       = $changedFields -join ', '
        SourceName          = $before.Name
        DestinationName     = $after.Name
        SourceLocation      = $before.Location
        DestinationLocation = $after.Location
    }
}

$report | Format-Table Sku, Status, ChangedFields

$report | Where-Object Sku -eq 'R200' | Format-List

$reportPath = Join-Path $lab 'reconciliation.csv'
$report | Export-Csv -LiteralPath $reportPath -NoTypeInformation -Encoding utf8
Import-Csv -LiteralPath $reportPath | Group-Object Status | Select-Object Name, Count

$renamed = Join-Path $lab 'renamed-column.csv'
Import-Csv -LiteralPath $sourcePath |
    Select-Object Sku, @{Name='Label'; Expression={$_.Name}}, Location |
    Export-Csv -LiteralPath $renamed -NoTypeInformation
try {
    $null = Get-InventoryIndex -Path $renamed
} catch {
    $_.Exception.Message
}
