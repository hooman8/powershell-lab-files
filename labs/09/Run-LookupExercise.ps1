$ErrorActionPreference = 'Stop'
$workName = 'psmp-litedb-' + [guid]::NewGuid().ToString('N')
$workPath = Join-Path ([IO.Path]::GetTempPath()) $workName
$null = New-Item -ItemType Directory -Path $workPath
$archive = Join-Path $workPath 'LiteDB.5.0.21.zip'
$packagePath = Join-Path $workPath 'package'
$feed = 'https://api.nuget.org/v3-flatcontainer/litedb/5.0.21'
$packageUrl = "$feed/litedb.5.0.21.nupkg"

Invoke-WebRequest -Uri $packageUrl -OutFile $archive -ErrorAction Stop
Expand-Archive -LiteralPath $archive -DestinationPath $packagePath
$assembly = Join-Path $packagePath 'lib/netstandard2.0/LiteDB.dll'
Add-Type -Path $assembly -ErrorAction Stop

function New-DeviceDocument {
    param([string]$Environment, [string]$Computer, [string]$Component)

    $document = [LiteDB.BsonDocument]::new()
    $document['Environment'] = [LiteDB.BsonValue]::new($Environment)
    $document['Computer'] = [LiteDB.BsonValue]::new($Computer)
    $document['Component'] = [LiteDB.BsonValue]::new($Component)
    return ,$document
}

$db = [LiteDB.LiteDatabase]::new(':memory:')
try {
    $devices = $db.GetCollection('devices')
    $labDevice = New-DeviceDocument -Environment 'lab' `
        -Computer 'support-01' -Component 'inventory-import'
    $prodDevice = New-DeviceDocument -Environment 'production' `
        -Computer 'support-01' -Component 'reporting'
    $id = $devices.Insert($labDevice)
    $null = $devices.Insert($prodDevice)

    foreach ($environment in 'production', 'training') {
        $value = [LiteDB.BsonValue]::new($environment)
        $envQuery = [LiteDB.Query]::EQ('Environment', $value)
        $hostValue = [LiteDB.BsonValue]::new('support-01')
        $hostQuery = [LiteDB.Query]::EQ('Computer', $hostValue)
        $both = [LiteDB.Query]::And($envQuery, $hostQuery)
        $found = $devices.FindOne($both)
        if ($null -eq $found) {
            "$environment has no match"
        } else {
            "$environment runs $($found['Component'].AsString)"
        }
    }

    $isLab = [LiteDB.Query]::EQ('Environment', [LiteDB.BsonValue]::new('lab'))
    $hostName = [LiteDB.BsonValue]::new('support-01')
    $isSameHost = [LiteDB.Query]::EQ('Computer', $hostName)
    $criteria = [LiteDB.Query]::And($isLab, $isSameHost)
    $match = $devices.FindOne($criteria)
    if ($null -eq $match) { throw 'No lab device matched the lookup.' }
    if (-not $match['_id'].Equals($id)) {
        throw 'The lookup selected a different device.'
    }
    $match['Component'].AsString

    $match['Component'] = [LiteDB.BsonValue]::new('inventory-export')
    if (-not $devices.Update($match)) { throw 'Update failed' }
    $devices.FindById($id)['Component'].AsString

    if (-not $devices.Delete($id)) { throw 'Delete failed' }
    $devices.Count()
} finally {
    $db.Dispose()
}
