function New-LabWriter {
    param([string]$Path, [string]$Label)

    $state = @{ Count = 0 }
    $writer = {
        param([string]$Message)

        $state.Count++
        $entry = '{0} {1} {2}' -f $state.Count, $Label, $Message
        Add-Content -LiteralPath $Path -Value $entry -Encoding utf8
        $entry
    }
    $writer.GetNewClosure()
}

$folder = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $folder
$importPath = Join-Path $folder 'import.log'
$reportPath = Join-Path $folder 'report.log'

$writeImport = New-LabWriter -Path $importPath -Label 'import'
$writeReport = New-LabWriter -Path $reportPath -Label 'report'

& $writeImport 'started'
& $writeReport 'created'
& $writeImport 'finished'

$sameWriter = $writeImport
& $sameWriter 'checked'
Get-Content -LiteralPath $importPath -Tail 1

$resumed = New-LabWriter -Path $importPath -Label 'import'
& $resumed 'resumed'
Get-Content -LiteralPath $importPath -Tail 2
