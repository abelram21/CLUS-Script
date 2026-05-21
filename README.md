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

## Repository updates

Use scenario JSON files for lab changes instead of editing automation code. For example, duplicate `scenarios/clus-ilt-default.json`, change the devices, then launch the server with `-ScenarioPath`.
