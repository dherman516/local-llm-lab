# 30-install-mcp.ps1
# Installs Node.js (if missing) and the comfyui-mcp MCP server so an MCP client
# can drive ComfyUI/SDXL-Turbo by prompt. Issue #14.
#
# NOTE: Strata 0.2.47 has no MCP registration command (verified: no `strata mcp`
# subcommand), so this registers with any MCP client - example config below for
# Claude Desktop (stdio mode) and the streamable-HTTP endpoint for others.
#
# Usage:
#   pwsh -File scripts\imggen\30-install-mcp.ps1
#   pwsh -File scripts\imggen\30-install-mcp.ps1 -ComfyUrl http://127.0.0.1:8188

[CmdletBinding()]
param(
    [string]$ComfyUrl = "http://127.0.0.1:8188",
    [string]$DefaultCheckpoint = "sd_xl_turbo_1.0_fp16.safetensors"
)

$ErrorActionPreference = "Stop"

# --- Node.js ---
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) {
    Write-Host "[imggen] Node.js not found - installing LTS via winget..."
    winget install -e --id OpenJS.NodeJS.LTS --accept-source-agreements --accept-package-agreements
    # Refresh PATH from registry (machine + user)
    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $env:Path = "$machinePath;$userPath"
    $node = Get-Command node -ErrorAction SilentlyContinue
    if (-not $node) { throw "Node.js installed but not on PATH in this session - open a new shell and re-run." }
}
Write-Host "[imggen] Node: $(node --version)  npm: $(npm --version)"

# --- comfyui-mcp server ---
Write-Host "[imggen] Installing @miller-joe/comfyui-mcp globally..."
npm install -g "@miller-joe/comfyui-mcp"
if ($LASTEXITCODE -ne 0) { throw "npm install failed" }
Write-Host "[imggen] Installed. Binary: $(Get-Command comfyui-mcp -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)"

# --- client config ---
$stdioConfig = @"
{
  "mcpServers": {
    "comfyui": {
      "command": "comfyui-mcp",
      "args": ["--stdio", "--comfyui-url", "$ComfyUrl"],
      "env": { "COMFYUI_DEFAULT_CKPT": "$DefaultCheckpoint" }
    }
  }
}
"@
$cfgPath = Join-Path $PSScriptRoot "mcp-client-config.example.json"
Set-Content -Path $cfgPath -Value $stdioConfig -Encoding UTF8

Write-Host ""
Write-Host "DONE. Register with your MCP client:"
Write-Host "  - Claude Desktop: merge $cfgPath into %APPDATA%\Claude\claude_desktop_config.json"
Write-Host "  - Streamable HTTP mode (no client config needed):"
Write-Host "      comfyui-mcp --comfyui-url $ComfyUrl   ->  http://localhost:9100/mcp"
Write-Host "  - Tools exposed: generate_image, generate_variations, refine_image (img2img),"
Write-Host "    upscale_image, list_models, generate_with_workflow, controlnet/ip-adapter (need extra models)."