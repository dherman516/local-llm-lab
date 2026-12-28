# MASTER script: runs the whole benchmark set in sequence.
# Usage (Strata app can be closed; Strata CLI starts its own engine for bench):
#   pwsh -File scripts\run-all.ps1
# Results land in bench\results\<timestamp>\ with a top-level SUMMARY.md.

param(
    [switch]$SkipStrata,     # skip sections 10 + 20
    [switch]$SkipOllama,     # skip section 30
    [switch]$SkipSmoke       # skip the strata serving-smoke suite
)

$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot -Parent
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$out = Join-Path $root "bench\results\$stamp"
New-Item -ItemType Directory -Force -Path $out | Out-Null

function Section {
    param([string]$Name, [scriptblock]$Block)
    Write-Host "`n=== $Name ===" -ForegroundColor Cyan
    $t0 = Get-Date
    try { & $Block } catch { Write-Warning "$Name failed: $_" }
    $mins = [math]::Round(((Get-Date) - $t0).TotalMinutes, 1)
    Write-Host "--- $Name done in $mins min" -ForegroundColor Cyan
    "- $Name : $mins min" | Add-Content (Join-Path $out 'timings.txt')
}

# System snapshot before anything runs
(Get-Content (Join-Path $PSScriptRoot 'bench-common.ps1') -Raw) | Out-Null
. (Join-Path $PSScriptRoot 'bench-common.ps1')
Get-SystemInfoText | Set-Content (Join-Path $out 'system-info.txt') -Encoding utf8
"Timestamp: $stamp" | Add-Content (Join-Path $out 'timings.txt')

if (-not $SkipStrata) {
    Section "10 - Strata standard-v1 bench (both Qwen configs)" {
        & (Join-Path $PSScriptRoot '10-strata-bench.ps1') -OutDir $out -SkipSmoke:$SkipSmoke
    }
    Section "20 - Strata engine info capture" {
        & (Join-Path $PSScriptRoot '20-strata-engine-info.ps1') -OutDir $out
    }
}

if (-not $SkipOllama) {
    Section "30 - Ollama bench + thread sweep" {
        & (Join-Path $PSScriptRoot '30-ollama-bench.ps1') -OutDir $out
    }
}

# Assemble SUMMARY.md
$summaryPath = Join-Path $out 'SUMMARY.md'
@"
# Benchmark run $stamp

## System
$(Get-Content (Join-Path $out 'system-info.txt') -Raw -ErrorAction SilentlyContinue)

## Timings
$(Get-Content (Join-Path $out 'timings.txt') -Raw -ErrorAction SilentlyContinue)

## Ollama results (setup 2)
$(if (Test-Path (Join-Path $out 'ollama\ollama-summary.csv')) { 'See ollama\ollama-summary.csv and ollama\ollama-results.csv' } else { 'not run' })

## Strata (setup 1)
$(if (Test-Path (Join-Path $out 'strata')) { 'See strata\bench-*.txt (JSON evidence) and strata\bench.log' } else { 'not run' })

## Engine tuning levers observed
$(if (Test-Path (Join-Path $out 'strata-engine-info')) { 'See strata-engine-info\*.txt (doctor, topo, engine/tune help)' } else { 'not captured' })
"@ | Set-Content $summaryPath -Encoding utf8

Write-Host "`nALL DONE. Results in: $out" -ForegroundColor Green
Write-Host "Read SUMMARY.md first, then the CSV/txt files." -ForegroundColor Green