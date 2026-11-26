function ConvertTo-EventSummary {
    param([object]$Record)

    [pscustomobject]@{
        TimeCreated  = $Record.TimeCreated
        ProviderName = $Record.ProviderName
        Id           = $Record.Id
        Level        = $Record.Level
        RecordId     = $Record.RecordId
    }
}

$sample = [pscustomobject]@{
    TimeCreated  = [datetime]'2025-01-15T10:21:00'
    ProviderName = 'InventoryLab'
    Id           = 1001
    Level        = 2
    RecordId     = 42
}
ConvertTo-EventSummary -Record $sample | Format-List

$eventRows = @'
TimeCreated,ProviderName,Id,Level,RecordId
2025-01-15T10:21:12,InventoryLab,1001,2,43
2025-01-15T10:21:00,InventoryLab,1001,2,42
2025-01-15T10:20:30,InventoryLab,1000,3,41
'@ | ConvertFrom-Csv

$timeline = foreach ($entry in $eventRows) {
    $record = [pscustomobject]@{
        TimeCreated = [datetime]$entry.TimeCreated
        ProviderName = $entry.ProviderName
        Id = [int]$entry.Id
        Level = [int]$entry.Level
        RecordId = [long]$entry.RecordId
    }
    ConvertTo-EventSummary -Record $record
}
$timeline | Sort-Object TimeCreated |
    Format-Table RecordId, TimeCreated, ProviderName, Id, Level
