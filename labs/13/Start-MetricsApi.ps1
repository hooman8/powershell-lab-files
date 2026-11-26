function Send-Json {
    param([Net.HttpListenerResponse]$Response, [int]$Code, [object]$Data)

    $json = ConvertTo-Json -InputObject $Data -Depth 4 -Compress
    $bytes = [Text.Encoding]::UTF8.GetBytes($json)
    $Response.StatusCode = $Code
    $Response.ContentType = 'application/json; charset=utf-8'
    $Response.ContentLength64 = $bytes.Length
    $Response.OutputStream.Write($bytes, 0, $bytes.Length)
}

function Read-Metric {
    param([Net.HttpListenerRequest]$Request)

    if ($Request.ContentLength64 -lt 1 -or $Request.ContentLength64 -gt 4096) {
        throw 'Send a JSON body of 1 to 4096 bytes.'
    }

    $reader = [IO.StreamReader]::new($Request.InputStream, [Text.Encoding]::UTF8)
    try {
        $metric = ConvertFrom-Json -InputObject $reader.ReadToEnd() `
            -AsHashtable -ErrorAction Stop
    } finally {
        $reader.Dispose()
    }

    if ($metric -isnot [System.Collections.IDictionary] -or
        $metric.computer -isnot [string] -or
        $metric.computer -notmatch '^[a-z0-9][a-z0-9-]{0,39}$' -or
        $metric.cpuPercent -isnot [long] -or
        $metric.cpuPercent -lt 0 -or $metric.cpuPercent -gt 100) {
        throw 'Supply a computer name and an integer cpuPercent from 0 to 100.'
    }
    return $metric
}

$listener = [Net.HttpListener]::new()
$listener.Prefixes.Add('http://127.0.0.1:8765/')
$records = @{}
$nextId = 1

try {
    $listener.Start()
    Write-Host 'Listening at http://127.0.0.1:8765/'

    while ($listener.IsListening) {
        $pending = $listener.GetContextAsync()
        while (-not $pending.IsCompleted) {
            Start-Sleep -Milliseconds 100
        }
        $context = $pending.GetAwaiter().GetResult()
        $request = $context.Request
        $response = $context.Response
        $path = $request.Url.AbsolutePath

        try {
            if ($request.HttpMethod -eq 'GET' -and $path -eq '/metrics') {
                $items = @($records.Values | Sort-Object id)
                Send-Json -Response $response -Code 200 -Data $items
            } elseif ($request.HttpMethod -eq 'POST' -and $path -eq '/metrics') {
                try {
                    $metric = Read-Metric -Request $request
                } catch {
                    Send-Json -Response $response -Code 400 -Data @{
                        error = 'Supply a valid computer name and CPU percentage.'
                    }
                    continue
                }

                $entry = @{
                    id = $nextId
                    computer = $metric.computer
                    cpuPercent = $metric.cpuPercent
                }
                $records[$nextId] = $entry
                $nextId++
                Send-Json -Response $response -Code 201 -Data $entry
            } elseif ($request.HttpMethod -eq 'DELETE' -and
                $path -match '^/metrics/([0-9]{1,9})$') {
                $id = [int]$Matches[1]
                if ($records.ContainsKey($id)) {
                    $records.Remove($id)
                    Send-Json -Response $response -Code 200 -Data @{ deleted = $id }
                } else {
                    Send-Json -Response $response -Code 404 -Data @{
                        error = 'Unknown ID'
                    }
                }
            } else {
                Send-Json -Response $response -Code 404 -Data @{
                    error = 'Unknown route'
                }
            }
        } finally {
            $response.Close()
        }
    }
} finally {
    $listener.Close()
}
