param(
    [Parameter(Mandatory)] [string]$ExpectedFrom,
    [Parameter(Mandatory)] [string]$ExpectedSubject,
    [Parameter(Mandatory)] [string]$DropDirectory,
    [ValidateRange(1, 3600)] [int]$TimeoutSeconds = 120
)

$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Use classic Outlook on Windows for this lab.' }
. (Join-Path $PSScriptRoot 'InventoryMailTools.ps1')

function Get-InventoryMailSender($Message) {
    if ($Message.SenderEmailType -ne 'EX') {
        return [string]$Message.SenderEmailAddress
    }

    $sender = $Message.Sender
    if ($null -ne $sender) {
        $person = $sender.GetExchangeUser()
        if ($null -ne $person) { [string]$person.PrimarySmtpAddress }
    }
}

function Save-InventoryMailAttachment($Attachment, $Directory) {
    $name = [guid]::NewGuid().ToString('N') + '.tmp'
    $staged = Join-Path $Directory $name
    try {
        [void]$Attachment.SaveAsFile($staged)
        Complete-InventoryDrop -StagedPath $staged -DropDirectory $Directory
    } finally {
        [IO.File]::Delete($staged)
    }
}

if (-not (Test-Path -LiteralPath $DropDirectory -PathType Container)) {
    throw "Create the drop directory first: $DropDirectory"
}
$drop = (Resolve-Path -LiteralPath $DropDirectory).ProviderPath
$outlook = New-Object -ComObject Outlook.Application
$session = $outlook.GetNamespace('MAPI')
$inbox = $session.GetDefaultFolder(6)
$started = Get-Date -Millisecond 0
$timer = [Diagnostics.Stopwatch]::StartNew()
Write-Host 'Watching the default Inbox. Send your test email now.'

while ($timer.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
    $items = $inbox.Items
    $items.Sort('[ReceivedTime]', $true)
    for ($item = $items.GetFirst(); $null -ne $item; $item = $items.GetNext()) {
        if ($item.Class -ne 43) { continue }
        if ([datetime]$item.ReceivedTime -lt $started) { break }
        if ($item.Subject -cne $ExpectedSubject) { continue }

        $attachments = $item.Attachments
        $metadata = for ($i = 1; $i -le $attachments.Count; $i++) {
            $file = $attachments.Item($i)
            [pscustomobject]@{ Index = $i; Name = $file.FileName; Type = $file.Type }
        }
        $message = @{
            From = Get-InventoryMailSender $item
            Subject = $item.Subject
            ExpectedFrom = $ExpectedFrom
            ExpectedSubject = $ExpectedSubject
            Attachments = $metadata
        }
        $match = Select-InventoryAttachment @message
        if ($null -eq $match) { continue }

        $file = $attachments.Item($match.Index)
        $path = Save-InventoryMailAttachment $file $drop
        return [pscustomobject]@{ Path = $path; Attachment = $match.Name }
    }
    Start-Sleep -Seconds 3
}

throw "No matching inventory attachment arrived within $TimeoutSeconds seconds."
