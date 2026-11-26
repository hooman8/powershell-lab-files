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

$criteria = @{
    LogName   = 'Application'
    StartTime = (Get-Date).AddHours(-2)
    Level     = 1, 2, 3
}

Get-WinEvent -FilterHashtable $criteria -MaxEvents 10 |
    ForEach-Object { ConvertTo-EventSummary -Record $_ } |
    Format-Table
