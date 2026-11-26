#Requires -Version 7.4

[CmdletBinding()]
param([switch]$Once)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'FileApi.ps1')

$token = Get-FileApiToken
$inbox = Join-Path $PSScriptRoot '.lab/inbox'
$archive = Join-Path $PSScriptRoot '.lab/archive'
$null = New-Item -ItemType Directory -Path $inbox, $archive -Force

function Send-InboxFiles {
    $hadError = $false
    foreach ($file in Get-ChildItem -LiteralPath $inbox -Filter '*.csv' -File) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        try {
            $path = $file.FullName
            $digest = (Get-FileHash -LiteralPath $path).Hash.ToLowerInvariant()
            $name = [uri]::EscapeDataString($file.Name)
            $route = "/api/inbox/$($digest)?name=$name"
            $request = @{
                Token = $token; Method = 'PUT'; Path = $route; InFile = $path
            }
            $saved = Invoke-FileApi @request
            if ($saved.id -cne $digest -or $saved.sha256 -cne $digest) {
                throw 'The API did not acknowledge the expected file digest.'
            }
            $currentDigest = (Get-FileHash -LiteralPath $path).Hash.ToLowerInvariant()
            if ($currentDigest -cne $digest) {
                throw 'The file changed during the upload.'
            }

            $destination = Join-Path $archive $file.Name
            if (Test-Path -LiteralPath $destination) {
                $uniqueName = [guid]::NewGuid().ToString('N') + '.csv'
                $destination = Join-Path $archive $uniqueName
            }
            [IO.File]::Move($path, $destination)
            $archivedName = [IO.Path]::GetFileName($destination)
            Write-Host "Archived $($file.Name) as $archivedName [$digest]"
        } catch {
            $hadError = $true
            Write-Warning "$($file.Name) remains in the inbox. $($_.Exception.Message)"
        }
    }
    if ($Once -and $hadError) { throw 'At least one inbox upload failed.' }
}

if ($Once) {
    Send-InboxFiles
    return
}

$watcher = [IO.FileSystemWatcher]::new($inbox, '*.csv')
try {
    Write-Host "Watching $inbox. Press Ctrl+C to stop."
    while ($true) {
        Send-InboxFiles
        # A full scan on timeout also covers notifications missed during a request.
        $null = $watcher.WaitForChanged([IO.WatcherChangeTypes]::All, 2000)
    }
} finally {
    $watcher.Dispose()
}
