$inputPath = Join-Path $PWD.Path 'quality-sample.csv'

@'
AssetId,Status,RetiredOn
EQ-101,Active,
EQ-102,Retired,2025-02-15
EQ-103,Active,
EQ-103,Active,
EQ-104,Retired,2025-02-30
,Skipped,
'@ | Set-Content -LiteralPath $inputPath -Encoding utf8NoBOM
