# 20-run-comfyui.ps1
# Starts the installed ComfyUI (AMD portable) detached and verifies it responds.
# Issue #14. SDXL on an 8 GB card: --lowvram keeps peak VRAM under the limit.
#
# Usage:
#   pwsh -File scripts\imggen\20-run-comfyui.ps1
#   pwsh -File scripts\imggen\20-run-comfyui.ps1 -Port 8189 -Backend directml

[CmdletBinding()]
param(
    [string]$InstallDir = "C:\Users\dherm\Documents\Strata\Workspace\imggen",
    [int]$Port = 8188,
    [ValidateSet("auto", "directml", "cpu")]
    [string]$Backend = "auto",
    [string]$ExtraArgs = ""
)

$ErrorActionPreference = "Stop"
$target = Join-Path $InstallDir "ComfyUI"
$py = Join-Path $target "python_embeded\python.exe"
$main = Join-Path $target "ComfyUI\main.py"
if (-not (Test-Path $main)) { throw "ComfyUI not found at $target - run 10-install-comfyui-amd.ps1 first." }

# Pick backend
if ($Backend -eq "auto") {
    $probe = & $py -c "import torch_directml; print('yes')" 2>$null
    if ("$probe".Trim() -eq "yes") { $Backend = "directml" } else { $Backend = "cpu" }
}
Write-Host "[imggen] Backend: $Backend"

$argList = @($main, "--listen", "127.0.0.1", "--port", "$Port")
if ($Backend -eq "directml") { $argList += @("--directml", "--lowvram") }
if ($Backend -eq "cpu")       { $argList += @("--cpu", "--lowvram") }
if ($ExtraArgs)               { $argList += ($ExtraArgs -split "\s+") }

$log = Join-Path $InstallDir "comfyui.log"
Write-Host "[imggen] Starting ComfyUI detached (log: $log)"
Start-Process -FilePath $py -ArgumentList $argList -WorkingDirectory $target -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err"

# Wait for the server
$url = "http://127.0.0.1:$Port/system_stats"
$ok = $false
for ($i = 0; $i -lt 60; $i++) {
    Start-Sleep -Seconds 2
    try {
        $r = Invoke-RestMethod -Uri $url -TimeoutSec 3
        $ok = $true
        break
    } catch { }
}
if (-not $ok) {
    Write-Warning "ComfyUI did not respond on port $Port within 120s. Check $log and $log.err"
    exit 1
}
Write-Host "[imggen] ComfyUI is up: $url"
Write-Host "[imggen] UI: http://127.0.0.1:$Port"
Write-Host "[imggen] Note: stop it by killing the python.exe started above (Get-Process python | Where-Object Path like '*python_embeded*')."