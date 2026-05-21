Set-StrictMode -Version Latest

function Resolve-LabPath {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Root
    )

    if ([System.IO.Path]::IsPathRooted($Path)) {
        return $Path
    }

    return [System.IO.Path]::GetFullPath((Join-Path $Root $Path))
}

function Read-LabScenario {
    param(
        [Parameter(Mandatory = $true)][string]$ScenarioPath
    )

    if (-not (Test-Path -LiteralPath $ScenarioPath)) {
        throw "Scenario file not found: $ScenarioPath"
    }

    $json = Get-Content -LiteralPath $ScenarioPath -Raw
    return $json | ConvertFrom-Json
}

function Get-PodSession {
    param(
        [Parameter(Mandatory = $true)][string]$PodId,
        [Parameter(Mandatory = $true)][string]$CsvPath
    )

    if (-not (Test-Path -LiteralPath $CsvPath)) {
        throw "Session details CSV not found: $CsvPath"
    }

    $line = Get-Content -LiteralPath $CsvPath | Where-Object { $_ -match "^$([regex]::Escape($PodId))," } | Select-Object -First 1
    if (-not $line) {
        throw "Pod '$PodId' was not found in $CsvPath"
    }

    $parts = $line -split ',', 10
    if ($parts.Count -lt 5) {
        throw "Session row for pod '$PodId' does not include the expected fields."
    }

    return [pscustomobject]@{
        PodId = $parts[0]
        Name = $parts[1]
        User = ($parts[3] -split ';')[0]
        Password = $parts[4]
        Raw = $line
    }
}

function New-PodDetailsFile {
    param(
        [Parameter(Mandatory = $true)]$Scenario,
        [Parameter(Mandatory = $true)]$Session,
        [Parameter(Mandatory = $true)][string]$OutputPath
    )

    $lines = @(
        "POD: $($Session.PodId)",
        "VPN URL: $($Scenario.vpn.url)",
        "Username: $($Session.User)",
        "Password: $($Session.Password)",
        "",
        "",
        "----------------------------------------------------------------------------------------",
        "",
        "Device Name`tIP Address / Hostname`tProtocol`tUser`t`tPassword"
    )

    foreach ($device in $Scenario.devices) {
        if ($device.protocol -eq 'ping') {
            continue
        }
        $lines += "$($device.name)`t$($device.host)`t$($device.protocol)`t$($device.user)`t$($device.password)"
    }

    $folder = Split-Path -Parent $OutputPath
    if ($folder -and -not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }

    Set-Content -LiteralPath $OutputPath -Value $lines -Encoding UTF8
    return $OutputPath
}

function New-VpnInputFile {
    param(
        [Parameter(Mandatory = $true)]$Scenario,
        [Parameter(Mandatory = $true)]$Session,
        [Parameter(Mandatory = $true)][string]$OutputPath
    )

    $folder = Split-Path -Parent $OutputPath
    if ($folder -and -not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }

    $lines = @(
        "connect $($Scenario.vpn.url)",
        $Session.User,
        $Session.Password,
        "y"
    )
    Set-Content -LiteralPath $OutputPath -Value $lines -Encoding ASCII
    return $OutputPath
}

function Test-LabConnectivity {
    param(
        [Parameter(Mandatory = $true)]$Scenario
    )

    $results = foreach ($device in $Scenario.devices | Where-Object { $_.test }) {
        $ok = Test-Connection -ComputerName $device.host -Count 1 -Quiet -ErrorAction SilentlyContinue
        [pscustomobject]@{
            name = $device.name
            host = $device.host
            protocol = $device.protocol
            reachable = [bool]$ok
            checkedAt = (Get-Date).ToString("o")
        }
    }

    return @($results)
}

function Invoke-LabVpn {
    param(
        [Parameter(Mandatory = $true)]$Scenario,
        [Parameter(Mandatory = $true)][string]$VpnInputPath,
        [switch]$SkipDisconnect
    )

    $vpnClient = $Scenario.vpn.clientPath
    if (-not (Test-Path -LiteralPath $vpnClient)) {
        throw "Cisco Secure Client vpncli.exe was not found at: $vpnClient"
    }

    if (-not $SkipDisconnect) {
        & $vpnClient disconnect | Out-Null
    }

    $inputText = Get-Content -LiteralPath $VpnInputPath -Raw
    $inputText | & $vpnClient -s
}

function Invoke-LabScenario {
    param(
        [Parameter(Mandatory = $true)][string]$ScenarioPath,
        [Parameter(Mandatory = $true)][string]$PodId,
        [switch]$ConnectVpn,
        [switch]$SkipConnectivity,
        [switch]$CleanPutty,
        [switch]$ImportPuttySessions
    )

    $scenarioFullPath = [System.IO.Path]::GetFullPath($ScenarioPath)
    $root = Split-Path -Parent (Split-Path -Parent $scenarioFullPath)
    $scenario = Read-LabScenario -ScenarioPath $scenarioFullPath
    $sessionCsv = Resolve-LabPath -Path $scenario.sessionDetailsCsv -Root $root
    $session = Get-PodSession -PodId $PodId -CsvPath $sessionCsv

    $vpnInputPath = Resolve-LabPath -Path $scenario.vpn.inputFile -Root $root
    $podDetailsPath = Resolve-LabPath -Path $scenario.podDetailsOutput -Root $root
    New-VpnInputFile -Scenario $scenario -Session $session -OutputPath $vpnInputPath | Out-Null
    New-PodDetailsFile -Scenario $scenario -Session $session -OutputPath $podDetailsPath | Out-Null

    $topologySource = Resolve-LabPath -Path $scenario.topologySource -Root $root
    $topologyDestination = Resolve-LabPath -Path $scenario.topologyDestination -Root $root
    if (Test-Path -LiteralPath $topologySource) {
        Copy-Item -LiteralPath $topologySource -Destination $topologyDestination -Force
    }

    if ($CleanPutty) {
        Start-Process -FilePath "putty.exe" -ArgumentList "-cleanup" -Wait
    }

    if ($ImportPuttySessions) {
        $puttyRegistry = Resolve-LabPath -Path $scenario.puttyRegistryFile -Root $root
        if (Test-Path -LiteralPath $puttyRegistry) {
            Start-Process -FilePath $puttyRegistry -Wait
        }
    }

    if ($ConnectVpn) {
        Invoke-LabVpn -Scenario $scenario -VpnInputPath $vpnInputPath
    }

    $connectivity = @()
    if (-not $SkipConnectivity) {
        $connectivity = Test-LabConnectivity -Scenario $scenario
    }

    return [pscustomobject]@{
        scenario = $scenario.name
        podId = $session.PodId
        podDetails = $podDetailsPath
        vpnInput = $vpnInputPath
        vpnConnected = [bool]$ConnectVpn
        connectivity = @($connectivity)
        completedAt = (Get-Date).ToString("o")
    }
}

Export-ModuleMember -Function Invoke-LabScenario, Read-LabScenario, Test-LabConnectivity
