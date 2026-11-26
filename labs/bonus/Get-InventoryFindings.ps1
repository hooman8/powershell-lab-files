function Get-InventoryFindings {
    param([object[]]$Rows)

    if ($Rows.Count -eq 0) { throw 'The inventory contains no rows.' }

    $required = 'AssetId', 'Status', 'RetiredOn'
    $headers = $Rows[0].PSObject.Properties.Name
    foreach ($header in $required) {
        if ($header -cnotin $headers) { throw "Missing CSV column: $header" }
    }

    $idCounts = @{}
    foreach ($row in $Rows) {
        $id = ([string]$row.AssetId).Trim()
        if ($id -cmatch '^EQ-[0-9]{3}$') {
            $idCounts[$id] = 1 + [int]$idCounts[$id]
        }
    }

    for ($i = 0; $i -lt $Rows.Count; $i++) {
        $row = $Rows[$i]
        $id = ([string]$row.AssetId).Trim()
        $status = ([string]$row.Status).Trim()
        $dateText = ([string]$row.RetiredOn).Trim()
        $problems = [ordered]@{}

        if ($id -cnotmatch '^EQ-[0-9]{3}$') {
            $problems.InvalidAssetId = 'Expected an ID like EQ-101.'
        } elseif ($idCounts[$id] -gt 1) {
            $problems.DuplicateAssetId = 'This ID appears on more than one row.'
        }

        if ($status -cnotin @('Active', 'Retired')) {
            $problems.InvalidStatus = 'Use Active or Retired.'
        } elseif ($status -ceq 'Retired') {
            $date = [datetime]::MinValue
            $validDate = [datetime]::TryParseExact(
                $dateText, 'yyyy-MM-dd',
                [Globalization.CultureInfo]::InvariantCulture,
                [Globalization.DateTimeStyles]::None, [ref]$date
            )
            if (-not $validDate) {
                $problems.InvalidRetiredOn = 'Use a real date in yyyy-MM-dd form.'
            }
        } elseif ($dateText) {
            $problems.UnexpectedRetiredOn = 'An active asset has no retirement date.'
        }

        foreach ($code in $problems.Keys) {
            [pscustomobject]@{
                DataRow = $i + 1
                AssetId = $id
                Code    = $code
                Detail  = $problems[$code]
            }
        }
    }
}
