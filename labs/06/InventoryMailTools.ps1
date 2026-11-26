function Select-InventoryAttachment {
    param($From, $Subject, $ExpectedFrom, $ExpectedSubject, $Attachments)

    if ($From -ine $ExpectedFrom -or $Subject -cne $ExpectedSubject) {
        return
    }

    $candidates = @($Attachments | Where-Object {
        $_.Type -eq 1 -and $_.Name -ieq 'inventory.csv'
    })
    if ($candidates.Count -eq 1) { $candidates[0] }
}

function Complete-InventoryDrop {
    param($StagedPath, $DropDirectory)

    $hash = (Get-FileHash -LiteralPath $StagedPath -Algorithm SHA256 `
        -ErrorAction Stop).Hash
    $destination = Join-Path $DropDirectory "$hash.csv"
    [IO.File]::Move($StagedPath, $destination, $true)
    $destination
}
