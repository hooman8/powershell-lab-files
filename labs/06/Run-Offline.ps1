. ./InventoryMailTools.ps1
$test = @{
    From = 'reports@example.test'
    Subject = 'PSMP inventory lab 01'
    ExpectedFrom = 'reports@example.test'
    ExpectedSubject = 'PSMP inventory lab 01'
    Attachments = @(
        [pscustomobject]@{ Index = 1; Name = 'readme.txt'; Type = 1 }
        [pscustomobject]@{ Index = 2; Name = 'inventory.csv'; Type = 1 }
    )
}
$match = Select-InventoryAttachment @test
if ($null -eq $match) { throw 'The test message did not match.' }

$drop = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $drop -ErrorAction Stop
$staged = Join-Path $drop 'delivery.tmp'
$sample = 'AssetId,Status,RetiredOn', 'EQ-101,Active,',
    'EQ-102,Retired,2025-02-15'

try {
    $sample | Set-Content -LiteralPath $staged -Encoding utf8NoBOM `
        -ErrorAction Stop
    Complete-InventoryDrop -StagedPath $staged -DropDirectory $drop
} finally {
    [IO.File]::Delete($staged)
}

$reply = $test.Clone()
$reply.Subject = 'Re: ' + $test.Subject
$twoFiles = $test.Clone()
$twoFiles.Attachments = @($test.Attachments[1], $test.Attachments[1])

[pscustomobject]@{
    OriginalIndex = (Select-InventoryAttachment @test).Index
    ReplyMatches = @(Select-InventoryAttachment @reply).Count
    TwoFileMatches = @(Select-InventoryAttachment @twoFiles).Count
} | Format-List
