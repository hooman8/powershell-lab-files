$folder = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $folder
$sourceId = 'IncomingFile-' + [guid]::NewGuid().ToString('N')
$watcher = [IO.FileSystemWatcher]::new($folder, '*.csv')
$watcher.NotifyFilter = [IO.NotifyFilters]::FileName

try {
    $null = Register-ObjectEvent -InputObject $watcher `
        -EventName Created -SourceIdentifier $sourceId -ErrorAction Stop
    $watcher.EnableRaisingEvents = $true

    $sampleFile = Join-Path $folder 'delivery.csv'
    'Sku,Status' | Set-Content -LiteralPath $sampleFile -Encoding utf8NoBOM

    $notice = Wait-Event -SourceIdentifier $sourceId -Timeout 10
    if ($null -eq $notice) {
        throw "No CSV creation event arrived for $folder"
    }

    [pscustomobject]@{
        Kind = $notice.SourceEventArgs.ChangeType
        Name = $notice.SourceEventArgs.Name
        Path = $notice.SourceEventArgs.FullPath
    }
} finally {
    $watcher.EnableRaisingEvents = $false
    Unregister-Event -SourceIdentifier $sourceId -ErrorAction SilentlyContinue
    Remove-Event -SourceIdentifier $sourceId -ErrorAction SilentlyContinue
    $watcher.Dispose()
}

$stem = 'batch-' + [guid]::NewGuid().ToString('N')
$staged = Join-Path $folder "$stem.tmp"
$finalName = "$stem.csv"
'Sku,Status', 'R200,Ready' | Set-Content -LiteralPath $staged

$renames = [IO.FileSystemWatcher]::new($folder, '*')
$renames.NotifyFilter = [IO.NotifyFilters]::FileName
$renameId = "Published-$stem"
try {
    $subscription = @{
        InputObject = $renames
        EventName = 'Renamed'
        SourceIdentifier = $renameId
        ErrorAction = 'Stop'
    }
    $null = Register-ObjectEvent @subscription
    $renames.EnableRaisingEvents = $true
    Rename-Item -LiteralPath $staged -NewName $finalName
    $seen = Wait-Event -SourceIdentifier $renameId -Timeout 10
    if ($null -eq $seen) {
        throw "No rename event. Check the files in $folder."
    }
    $change = $seen.SourceEventArgs
    $data = @(Import-Csv -LiteralPath $change.FullPath)
    [pscustomobject]@{
        OldName = $change.OldName
        NewName = $change.Name
        Records = $data.Count
        Sku = $data[0].Sku
    } | Format-List
} finally {
    $renames.EnableRaisingEvents = $false
    Unregister-Event -SourceIdentifier $renameId -ErrorAction Ignore
    Remove-Event -SourceIdentifier $renameId -ErrorAction Ignore
    $renames.Dispose()
}
