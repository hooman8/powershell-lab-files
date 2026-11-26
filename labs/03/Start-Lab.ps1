$rootName = 'psmp-tree-' + [guid]::NewGuid().ToString('N')
$rootPath = Join-Path ([IO.Path]::GetTempPath()) $rootName
$tree = New-Item -ItemType Directory -Path $rootPath
$reports = New-Item -ItemType Directory -Path (Join-Path $rootPath 'reports')
$archive = New-Item -ItemType Directory -Path (Join-Path $rootPath 'archive')
$null = New-Item -ItemType Directory -Path (Join-Path $reports.FullName 'daily')
$null = New-Item -ItemType Directory -Path (Join-Path $archive.FullName '2025')
