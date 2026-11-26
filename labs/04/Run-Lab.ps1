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

$originalHash = Get-FileHash -LiteralPath $original -Algorithm MD5
$originalHash | Format-List Algorithm, Hash, Path

$copyHash = Get-FileHash -LiteralPath $copy -Algorithm MD5
$differentHash = Get-FileHash -LiteralPath $different -Algorithm MD5

$originalHash.Hash -eq $copyHash.Hash
$originalHash.Hash -eq $differentHash.Hash

$bytesA = [IO.File]::ReadAllBytes($original)
$bytesB = [IO.File]::ReadAllBytes($copy)
$sameBytes = [Collections.StructuralComparisons]::StructuralEqualityComparer
[pscustomobject]@{
    OriginalBytes = $bytesA.Length
    CopyBytes = $bytesB.Length
    EqualBytes = $sameBytes.Equals($bytesA, $bytesB)
} | Format-List

$imageExtensions = '.jpg', '.jpeg', '.png', '.bmp', '.gif', '.svg'
$firstPathByHash = @{}

$imageFiles = Get-ChildItem -LiteralPath $sampleFolder.FullName -File -Recurse |
    Where-Object -Property Extension -In $imageExtensions |
    Sort-Object FullName

$duplicateCandidates = foreach ($file in $imageFiles) {
    $fileHash = Get-FileHash -LiteralPath $file.FullName -Algorithm MD5 -ErrorAction Stop
    $hash = $fileHash.Hash

    if ($firstPathByHash.ContainsKey($hash)) {
        [pscustomobject]@{
            FirstPath    = $firstPathByHash[$hash]
            MatchingPath = $file.FullName
            MD5          = $hash
        }
    } else {
        $firstPathByHash[$hash] = $file.FullName
    }
}

$duplicateCandidates | Format-List

Add-Content -LiteralPath $copy -Value '<!-- added after copying -->'

$imageExtensions = '.jpg', '.jpeg', '.png', '.bmp', '.gif', '.svg'
$firstPathByHash = @{}

$imageFiles = Get-ChildItem -LiteralPath $sampleFolder.FullName -File -Recurse |
    Where-Object -Property Extension -In $imageExtensions |
    Sort-Object FullName

$duplicateCandidates = foreach ($file in $imageFiles) {
    $fileHash = Get-FileHash -LiteralPath $file.FullName -Algorithm MD5 -ErrorAction Stop
    $hash = $fileHash.Hash

    if ($firstPathByHash.ContainsKey($hash)) {
        [pscustomobject]@{
            FirstPath    = $firstPathByHash[$hash]
            MatchingPath = $file.FullName
            MD5          = $hash
        }
    } else {
        $firstPathByHash[$hash] = $file.FullName
    }
}

$duplicateCandidates | Format-List

$paths = $original, $copy
foreach ($path in $paths) {
    $digest = Get-FileHash -LiteralPath $path -Algorithm SHA256
    [pscustomobject]@{
        File = [IO.Path]::GetFileName($path)
        Characters = $digest.Hash.Length
        Prefix = $digest.Hash.Substring(0, 12)
    }
}
