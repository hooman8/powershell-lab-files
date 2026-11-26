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

$channel = 'Application'
$xpath = '*[System[(Level=1 or Level=2 or Level=3)]]'
$pathType = [System.Diagnostics.Eventing.Reader.PathType]::LogName
$query = [System.Diagnostics.Eventing.Reader.EventLogQuery]::new(
    $channel, $pathType, $xpath
)
$watcher = [System.Diagnostics.Eventing.Reader.EventLogWatcher]::new($query)
$sourceId = 'ApplicationLog-' + [guid]::NewGuid().ToString('N')

try {
    $null = Register-ObjectEvent -InputObject $watcher `
        -EventName EventRecordWritten -SourceIdentifier $sourceId -ErrorAction Stop
    $watcher.Enabled = $true
    $notice = Wait-Event -SourceIdentifier $sourceId -Timeout 30

    if ($null -eq $notice) {
        Write-Host 'No matching event arrived in 30 seconds.'
    } else {
        $eventArgs = $notice.SourceEventArgs
        if ($eventArgs.EventException) { throw $eventArgs.EventException }
        ConvertTo-EventSummary -Record $eventArgs.EventRecord
    }
} finally {
    $watcher.Dispose()
    Unregister-Event -SourceIdentifier $sourceId -ErrorAction SilentlyContinue
    $queuedEvents = Get-Event -SourceIdentifier $sourceId -ErrorAction Ignore
    foreach ($queued in $queuedEvents) {
        if ($queued.SourceEventArgs.EventRecord) {
            $queued.SourceEventArgs.EventRecord.Dispose()
        }
        Remove-Event -EventIdentifier $queued.EventIdentifier
    }
}
