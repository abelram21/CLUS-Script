# Windows Runbook

This workspace replaces the original interactive batch flow with a scenario-driven PowerShell runner and a local browser dashboard.

## Prerequisites

- Windows lab machine with PowerShell 5.1 or newer.
- Cisco Secure Client installed at the path in `scenarios/clus-ilt-default.json`.
- `SessionDetails.csv` in the workspace root.
- Optional files in the workspace root:
  - `LTRENT-2016-Topology.jpg`
  - `putty-sessions.reg`
  - `putty.exe` on `PATH`

## Start the dashboard

From PowerShell:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\server\Start-LabAutomation.ps1
```

Open:

```text
http://localhost:5088
```

## Run without the dashboard

```powershell
Import-Module .\automation\LabAutomation.psm1 -Force
Invoke-LabScenario -ScenarioPath .\scenarios\clus-ilt-default.json -PodId 101 -ConnectVpn
```

For a dry run that only generates files and pings devices:

```powershell
Invoke-LabScenario -ScenarioPath .\scenarios\clus-ilt-default.json -PodId 101
```

## Updating lab scenarios

Edit `scenarios/clus-ilt-default.json` to add, remove, or update devices. Set `"test": false` for devices that should appear in `PODdetails.txt` but should not be pinged.

Create a second scenario by copying the JSON file, changing the device list, then starting the dashboard with:

```powershell
.\server\Start-LabAutomation.ps1 -ScenarioPath .\scenarios\my-new-scenario.json
```
