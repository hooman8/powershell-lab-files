$lab = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $lab
$sourcePath = Join-Path $lab 'source.csv'
$destinationPath = Join-Path $lab 'destination.csv'

@'
Sku,Name,Location
R100,Docking station,Storage
R200,Monitor,Storage
R300,Keyboard,Service desk
'@ | Set-Content -LiteralPath $sourcePath -Encoding utf8NoBOM

@'
Sku,Name,Location
R100,Docking station,Storage
R200,Monitor,Lab
R400,Headset,Service desk
'@ | Set-Content -LiteralPath $destinationPath -Encoding utf8NoBOM
