# CLUS ILT Lab Automation

This repository contains a Windows-ready workspace for automating the original `prep-pod.txt` lab preparation script.

## What is included

- `scenarios/clus-ilt-default.json` stores VPN, artifact, and device definitions.
- `automation/LabAutomation.psm1` generates VPN input, writes `PODdetails.txt`, copies the topology image, optionally runs AnyConnect, and tests lab reachability.
- `server/Start-LabAutomation.ps1` hosts a local web dashboard on the Windows lab machine.
- `web/` contains the dashboard used to launch scenarios quickly.
- `docs/windows-runbook.md` explains how to run and update the workspace.

## Quick start on Windows

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\server\Start-LabAutomation.ps1
```

Then open `http://localhost:5088`.

## Required lab files

Place these files in the repository root when running the automation:

- `SessionDetails.csv`
- `LTRENT-2016-Topology.jpg` if you want the topology copied beside `PODdetails.txt`
- `putty-sessions.reg` if you want PuTTY sessions imported

Use `SessionDetails.example.csv` as the column-order reference for `SessionDetails.csv`.

## Cloud PC install

After this repository is published to GitHub or another Git server, a cloud PC can install or update itself without manually transferring files:

```powershell
$repo = "https://github.com/YOUR-ORG/YOUR-REPO"
iwr "$repo/raw/main/deployment/Install-LabWorkspace.ps1" -OutFile "$env:TEMP\Install-LabWorkspace.ps1"
powershell -ExecutionPolicy Bypass -File "$env:TEMP\Install-LabWorkspace.ps1" -RepositoryUrl $repo -Branch main -StartDashboard
```

For GitHub, this also works if Git is not installed on the cloud PC because the installer can download a repository zip.

## Fleet install for 30 machines

Create a CSV like `deployment/machines.example.csv`, then run from an admin workstation with PowerShell Remoting access:

```powershell
.\deployment\Invoke-FleetCommand.ps1 -MachinesCsv .\deployment\machines.csv -RepositoryUrl "https://github.com/YOUR-ORG/YOUR-REPO" -Branch main -InstallOnly
```

To install and run each assigned pod:

```powershell
.\deployment\Invoke-FleetCommand.ps1 -MachinesCsv .\deployment\machines.csv -RepositoryUrl "https://github.com/YOUR-ORG/YOUR-REPO" -Branch main -ConnectVpn
```

## Repository updates

Use scenario JSON files for lab changes instead of editing automation code. For example, duplicate `scenarios/clus-ilt-default.json`, change the devices, then launch the server with `-ScenarioPath`.

Installed cloud PCs can update from the dashboard with **Update Workspace** or from PowerShell:

```powershell
.\deployment\Update-LabWorkspace.ps1
```
# CLUS-ILT-Script
