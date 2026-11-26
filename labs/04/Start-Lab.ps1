$folderName = 'powershell-md5-' + [guid]::NewGuid().ToString('N')
$folderPath = Join-Path ([IO.Path]::GetTempPath()) $folderName
$sampleFolder = New-Item -ItemType Directory -Path $folderPath

$original = Join-Path $sampleFolder.FullName '01-original.svg'
$copy = Join-Path $sampleFolder.FullName '02-copy.svg'
$different = Join-Path $sampleFolder.FullName '03-blue.svg'

$redImage = @'
<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">
  <rect width="24" height="24" fill="red"/>
</svg>
'@

Set-Content -LiteralPath $original -Value $redImage -Encoding utf8NoBOM
Copy-Item -LiteralPath $original -Destination $copy
$blueImage = $redImage.Replace('fill="red"', 'fill="blue"')
Set-Content -LiteralPath $different -Value $blueImage -Encoding utf8NoBOM
