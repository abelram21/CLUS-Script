param(
    [int]$Port = 5088,
    [string]$ScenarioPath = (Join-Path $PSScriptRoot "..\scenarios\clus-ilt-default.json")
)

Set-StrictMode -Version Latest

$ErrorActionPreference = "Stop"
$root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))
$webRoot = [System.IO.Path]::GetFullPath((Join-Path $root "web"))
$webRootPrefix = $webRoot.TrimEnd([System.IO.Path]::DirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
$modulePath = Join-Path $root "automation\LabAutomation.psm1"
Import-Module $modulePath -Force

$listener = [System.Net.HttpListener]::new()
$prefix = "http://localhost:$Port/"
$listener.Prefixes.Add($prefix)
$listener.Start()

Write-Host "Lab automation dashboard is running at $prefix"
Write-Host "Press Ctrl+C to stop."

function Send-Json {
    param($Response, $Body, [int]$StatusCode = 200)
    $json = $Body | ConvertTo-Json -Depth 10
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $Response.StatusCode = $StatusCode
    $Response.ContentType = "application/json; charset=utf-8"
    $Response.ContentLength64 = $bytes.Length
    $Response.OutputStream.Write($bytes, 0, $bytes.Length)
}

function Send-File {
    param($Response, [string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        Send-Json $Response @{ error = "Not found" } 404
        return
    }

    $extension = [System.IO.Path]::GetExtension($Path).ToLowerInvariant()
    $contentType = switch ($extension) {
        ".html" { "text/html; charset=utf-8" }
        ".css" { "text/css; charset=utf-8" }
        ".js" { "text/javascript; charset=utf-8" }
        ".json" { "application/json; charset=utf-8" }
        default { "application/octet-stream" }
    }

    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $Response.StatusCode = 200
    $Response.ContentType = $contentType
    $Response.ContentLength64 = $bytes.Length
    $Response.OutputStream.Write($bytes, 0, $bytes.Length)
}

function Get-BodySwitch {
    param($Body, [string]$Name)
    $property = $Body.PSObject.Properties[$Name]
    return ($property -and [bool]$property.Value)
}

function Get-BodyText {
    param($Body, [string]$Name)
    $property = $Body.PSObject.Properties[$Name]
    if (-not $property) {
        return $null
    }
    return [string]$property.Value
}

try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response

        try {
            if ($request.Url.AbsolutePath -eq "/api/scenario" -and $request.HttpMethod -eq "GET") {
                $scenario = Read-LabScenario -ScenarioPath $ScenarioPath
                Send-Json $response $scenario
                continue
            }

            if ($request.Url.AbsolutePath -eq "/api/run" -and $request.HttpMethod -eq "POST") {
                $reader = [System.IO.StreamReader]::new($request.InputStream, $request.ContentEncoding)
                $bodyText = $reader.ReadToEnd()
                $body = if ($bodyText) { $bodyText | ConvertFrom-Json } else { [pscustomobject]@{} }
                $podId = Get-BodyText $body "podId"

                if (-not $podId) {
                    Send-Json $response @{ error = "podId is required" } 400
                    continue
                }

                $result = Invoke-LabScenario `
                    -ScenarioPath $ScenarioPath `
                    -PodId $podId `
                    -ConnectVpn:(Get-BodySwitch $body "connectVpn") `
                    -SkipConnectivity:(Get-BodySwitch $body "skipConnectivity") `
                    -CleanPutty:(Get-BodySwitch $body "cleanPutty") `
                    -ImportPuttySessions:(Get-BodySwitch $body "importPuttySessions")

                Send-Json $response $result
                continue
            }

            $path = $request.Url.AbsolutePath.TrimStart("/")
            if ([string]::IsNullOrWhiteSpace($path)) {
                $path = "index.html"
            }
            $safePath = $path -replace '/', [System.IO.Path]::DirectorySeparatorChar
            $filePath = [System.IO.Path]::GetFullPath((Join-Path $webRoot $safePath))
            if (-not $filePath.StartsWith($webRootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                Send-Json $response @{ error = "Invalid path" } 400
                continue
            }
            Send-File $response $filePath
        }
        catch {
            Send-Json $response @{ error = $_.Exception.Message } 500
        }
        finally {
            $response.OutputStream.Close()
        }
    }
}
finally {
    $listener.Stop()
    $listener.Close()
}
