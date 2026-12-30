# 10-install-comfyui-amd.ps1
# Installs ComfyUI (official AMD Windows portable build) + SDXL-Turbo checkpoint.
# Issue #14 — local image generation on RX 6650 XT (gfx1032, 8 GB).
#
# Usage:
#   pwsh -File scripts\imggen\10-install-comfyui-amd.ps1
#   pwsh -File scripts\imggen\10-install-comfyui-amd.ps1 -InstallDir D:\imggen -SkipCheckpoint
#
# Needs: 7-Zip (C:\Program Files\7-Zip\7z.exe), ~12 GB free disk.

[CmdletBinding()]
param(
    [string]$InstallDir = "C:\Users\dherm\Documents\Strata\Workspace\imggen",
    [string]$Checkpoint = "sd_xl_turbo_1.0_fp16.safetensors",
    [string]$CheckpointUrl = "https://huggingface.co/stabilityai/sdxl-turbo/resolve/main/sd_xl_turbo_1.0_fp16.safetensors",
    [switch]$SkipCheckpoint
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

function Write-Step($msg) { Write-Host "[imggen] $msg" }

# --- prerequisites ---
$sevenZip = "C:\Program Files\7-Zip\7z.exe"
if (-not (Test-Path $sevenZip)) { throw "7-Zip not found at $sevenZip - install it first (winget install 7zip.7zip)" }

$drive = (Resolve-Path $InstallDir -ErrorAction SilentlyContinue)
if (-not $drive) {
    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    $drive = Resolve-Path $InstallDir
}
$freeGB = [math]::Round((Get-PSDrive -Name $drive.Path.Substring(0,1)).Free / 1GB, 1)
if ($freeGB -lt 12) { Write-Warning "Only $freeGB GB free on the target drive; ComfyUI portable (~1.6 GB) + SDXL-Turbo fp16 (~6 GB) needs ~12 GB." }

# --- resolve latest ComfyUI release, pick the AMD portable asset ---
Write-Step "Querying latest ComfyUI release from GitHub..."
$rel = Invoke-RestMethod -Uri "https://api.github.com/repos/Comfy-Org/ComfyUI/releases/latest" -Headers @{ "User-Agent" = "local-llm-lab" }
$asset = $rel.assets | Where-Object { $_.name -match "portable_amd.*\.7z$" } | Select-Object -First 1
if (-not $asset) {
    Write-Step "No AMD portable asset in latest release; falling back to any *amd* 7z..."
    $asset = $rel.assets | Where-Object { $_.name -match "amd" -and $_.name -match "\.7z$" } | Select-Object -First 1
}
if (-not $asset) { throw "No AMD portable 7z asset found in release $($rel.tag_name). Assets: $($rel.assets.name -join ', ')" }
Write-Step "Release $($rel.tag_name): $($asset.name) ($([math]::Round($asset.size/1GB,2)) GB)"

# --- download + extract ---
$dlDir = Join-Path $InstallDir "_downloads"
New-Item -ItemType Directory -Force -Path $dlDir | Out-Null
$archive = Join-Path $dlDir $asset.name
if (-not (Test-Path $archive) -or (Get-Item $archive).Length -ne $asset.size) {
    Write-Step "Downloading $($asset.name) ... (this is the long part)"
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $archive
} else {
    Write-Step "Archive already downloaded, skipping."
}

$extractDir = Join-Path $dlDir "extract"
if (Test-Path $extractDir) { Remove-Item $extractDir -Recurse -Force }
New-Item -ItemType Directory -Force -Path $extractDir | Out-Null
Write-Step "Extracting (7-Zip)..."
& $sevenZip x $archive ("-o$extractDir") -y | Out-Null

# The portable archive extracts to a root folder containing python_embeded\
$root = Get-ChildItem $extractDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName "python_embeded\python.exe") } | Select-Object -First 1
if (-not $root) { throw "Could not find python_embeded\python.exe inside the extracted archive." }

$target = Join-Path $InstallDir "ComfyUI"
if (Test-Path $target) { Remove-Item $target -Recurse -Force }
Move-Item $root.FullName $target
Remove-Item $extractDir -Recurse -Force
Write-Step "ComfyUI installed at: $target"

# --- checkpoint ---
if (-not $SkipCheckpoint) {
    $ckptDir = Join-Path $target "models\checkpoints"
    New-Item -ItemType Directory -Force -Path $ckptDir | Out-Null
    $ckptPath = Join-Path $ckptDir $Checkpoint
    if ((Test-Path $ckptPath) -and (Get-Item $ckptPath).Length -gt 1GB) {
        Write-Step "Checkpoint $Checkpoint already present, skipping."
    } else {
        Write-Step "Downloading $Checkpoint (~6 GB) ..."
        Invoke-WebRequest -Uri $CheckpointUrl -OutFile $ckptPath
    }
}

# --- verify ---
$py = Join-Path $target "python_embeded\python.exe"
Write-Step "Python: $(& $py --version 2>&1)"
$dml = & $py -c "import torch_directml; print('torch_directml OK')" 2>&1
Write-Step "DirectML backend: $dml"

Write-Host ""
Write-Host "DONE. Next steps:"
Write-Host "  1. Start ComfyUI:  pwsh -File scripts\imggen\20-run-comfyui.ps1"
Write-Host "  2. Install the MCP control server:  pwsh -File scripts\imggen\30-install-mcp.ps1"
Write-Host "  3. UI at http://127.0.0.1:8188 once running."