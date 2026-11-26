$rootName = 'psmp-tree-' + [guid]::NewGuid().ToString('N')
$rootPath = Join-Path ([IO.Path]::GetTempPath()) $rootName
$tree = New-Item -ItemType Directory -Path $rootPath
$reports = New-Item -ItemType Directory -Path (Join-Path $rootPath 'reports')
$archive = New-Item -ItemType Directory -Path (Join-Path $rootPath 'archive')
$null = New-Item -ItemType Directory -Path (Join-Path $reports.FullName 'daily')
$null = New-Item -ItemType Directory -Path (Join-Path $archive.FullName '2025')

function Get-TreeChildren {
    param([string]$Path)

    Get-ChildItem -LiteralPath $Path -Directory -ErrorAction Stop |
        Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
        Sort-Object Name
}

function Get-FoldersRecursively {
    param([string]$Path, [string]$Root)

    foreach ($child in Get-TreeChildren -Path $Path) {
        [IO.Path]::GetRelativePath($Root, $child.FullName)
        Get-FoldersRecursively -Path $child.FullName -Root $Root
    }
}

$recursive = @(Get-FoldersRecursively -Path $rootPath -Root $rootPath)
$recursive

function Get-FoldersWithStack {
    param([string]$Root)

    $pending = [System.Collections.Generic.Stack[string]]::new()
    $pending.Push($Root)

    while ($pending.Count -gt 0) {
        $path = $pending.Pop()
        if ($path -ne $Root) {
            [IO.Path]::GetRelativePath($Root, $path)
        }

        $children = @(Get-TreeChildren -Path $path)
        for ($i = $children.Count - 1; $i -ge 0; $i--) {
            $pending.Push($children[$i].FullName)
        }
    }
}

$iterative = @(Get-FoldersWithStack -Root $rootPath)
($recursive -join "`n") -ceq ($iterative -join "`n")
$iterative

$expected = 'archive', 'archive/2025', 'reports', 'reports/daily'
$actual = @($iterative | ForEach-Object { $_.Replace('\', '/') })
($actual -join '|') -ceq ($expected -join '|')
