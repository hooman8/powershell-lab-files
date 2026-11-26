param(
    [Parameter(Mandatory)]
    [ValidateSet('import', 'report')]
    [string]$Task,
    [switch]$SimulateFailure
)

$ErrorActionPreference = 'Stop'
if ($SimulateFailure) {
    [Console]::Error.WriteLine('Sample input is unavailable.')
    exit 23
}
$items = if ($Task -eq 'import') { 3 } else { 1 }

[pscustomobject]@{
    task   = $Task
    status = 'ok'
    items  = $items
    sample = $true
} | ConvertTo-Json -Compress
