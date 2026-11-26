$uri = 'http://127.0.0.1:8765/metrics'
$body = @{ computer = 'lab-01'; cpuPercent = 42 } | ConvertTo-Json
$created = Invoke-RestMethod -Uri $uri -Method Post `
    -ContentType 'application/json' -Body $body -StatusCodeVariable createCode
$createCode
$created | Format-List id, computer, cpuPercent

$current = Invoke-RestMethod -Uri $uri -Method Get
$current | Format-Table id, computer, cpuPercent
$removed = Invoke-RestMethod -Uri "$uri/$($created.id)" -Method Delete
$removed.deleted
(Invoke-WebRequest -Uri $uri -Method Get).Content

$badBody = @{ computer = 'lab-01'; cpuPercent = 150 } | ConvertTo-Json
$reply = Invoke-WebRequest -Uri $uri -Method Post -Body $badBody `
    -ContentType 'application/json' -SkipHttpErrorCheck
$reply.StatusCode
($reply.Content | ConvertFrom-Json).error
(Invoke-WebRequest -Uri $uri).Content
