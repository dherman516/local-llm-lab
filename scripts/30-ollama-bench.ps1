# Ollama inference benchmark (setup 2) + CPU thread sweep (issue #3).
# Talks to the Ollama HTTP API directly - Strata is not involved.
#
# v2 changes (after the 2026-12-30 run):
#  - Preflight each model with a tiny generation; a model that cannot load
#    (e.g. llama3.2-vision -> "unknown model architecture: mllama") is
#    skipped instead of burning every sweep slot on the same error.
#  - Warmup run excluded from stats, keep_alive raised so reloads don't
#    dominate wall time.
#  - Longer generation (num_predict) for a stable rate.
#  - Cross-check: API tok/s vs wall-clock tok/s. If they disagree badly the
#    row is flagged, because the first run reported ~51 tok/s from
#    eval_duration while a direct 512-token run measured ~6 tok/s. One of
#    those numbers is wrong and we need evidence to say which.
#  - `ollama ps` captured after each run to record GPU/CPU placement.

param(
    [Parameter(Mandatory)][string]$OutDir,
    [int]$NumPredict = 512,
    [int]$Repeats = 3,
    [int[]]$ThreadSweep = @(0, 4, 8, 12, 16),   # 0 = Ollama default
    [string[]]$Models = @('qwen2.5vl:7b', 'llama3.2-vision'),
    [string]$Prompt = 'Describe in detail what you see in this scenario and why it happens: a busy city intersection at night with heavy rain, reflections on wet asphalt, headlights, and pedestrians with umbrellas.'
)

. (Join-Path $PSScriptRoot 'bench-common.ps1')

if (-not (Ensure-Ollama)) { throw "Ollama did not start - aborting" }

$res = Join-Path $OutDir 'ollama'
New-Item -ItemType Directory -Force -Path $res | Out-Null
$log = Join-Path $res 'bench.log'
$rows = [System.Collections.Generic.List[object]]::new()
$psLog = Join-Path $res 'ollama-ps.txt'
"ollama ps snapshots captured after each run`n" | Set-Content $psLog -Encoding utf8

function Invoke-Generate {
    param([string]$Model, [string]$PromptText, [hashtable]$Options)
    $body = @{ model = $Model; prompt = $PromptText; stream = $false; keep_alive = '20m' }
    if ($Options) { $body.options = $Options }
    $t0 = Get-Date
    $r = Invoke-RestMethod -Uri http://localhost:11434/api/generate -Method Post `
        -ContentType 'application/json' -Body ($body | ConvertTo-Json -Depth 5) -TimeoutSec 1800
    [pscustomobject]@{
        Response   = $r
        WallSec    = ((Get-Date) - $t0).TotalSeconds
        OptionsSet = $Options
    }
}

# ---- Preflight: can each model actually load? ----
$working = @()
foreach ($model in $Models) {
    Write-BenchLog "preflight: $model" $log
    try {
        $g = Invoke-Generate -Model $model -PromptText 'Reply with the single word: OK' `
                             -Options @{ num_predict = 16 }
        Write-BenchLog "  preflight OK ($($g.Response.eval_count) tokens)" $log
        $working += $model
    } catch {
        $msg = "$_"
        Write-BenchLog "  preflight FAILED - model skipped for this run" $log
        Write-BenchLog "  reason: $($msg -replace '\s+', ' ')" $log
        $rows.Add([pscustomobject]@{
            model = $model; threads = 'preflight'; run = 0
            eval_tokens = $null; eval_seconds = $null; tok_per_sec = $null
            wall_tok_per_sec = $null; load_seconds = $null; wall_seconds = $null
            processor = $null; anomaly = 'load-failed'
            error = ($msg -replace '\s+', ' ')
        })
    }
}

if (-not $working.Count) { throw "No models could load - nothing to benchmark" }

# ---- Measured runs ----
foreach ($model in $working) {
    foreach ($threads in $ThreadSweep) {
        $tag = if ($threads -eq 0) { 'default' } else { "t$threads" }
        Write-BenchLog "$model [$tag]" $log

        # Warmup (excluded from stats) so model load time doesn't skew run 1.
        try { Invoke-Generate -Model $model -PromptText $Prompt -Options @{ num_predict = 64 } | Out-Null } catch {}

        for ($i = 1; $i -le $Repeats; $i++) {
            $opts = @{ num_predict = $NumPredict }
            if ($threads -ne 0) { $opts.num_thread = $threads }
            try {
                $g = Invoke-Generate -Model $model -PromptText $Prompt -Options $opts
                $r = $g.Response
                $evalSec = [double]$r.eval_duration / 1e9
                $toks = [int]$r.eval_count
                $apiTok = if ($evalSec -gt 0) { $toks / $evalSec } else { $null }
                # Wall-clock rate: tokens over the time actually spent generating.
                $genWall = $g.WallSec - ([double]$r.load_duration / 1e9)
                $wallTok = if ($genWall -gt 0) { $toks / $genWall } else { $null }
                $anomaly = ''
                if ($apiTok -and $wallTok) {
                    $ratio = $apiTok / $wallTok
                    if ($ratio -gt 1.5 -or $ratio -lt 0.67) { $anomaly = "api-vs-wall ratio $([math]::Round($ratio,2))" }
                }
                $ps = (ollama ps 2>&1 | Out-String).Trim()
                $processor = if ($ps) { ($ps -split "`n") | Select-Object -Skip 1 } else { '(empty - model not listed)' }
                Add-Content $psLog "`n[$model $tag run $i]`n$ps" -Encoding utf8

                $rows.Add([pscustomobject]@{
                    model = $model; threads = $tag; run = $i
                    eval_tokens = $toks
                    eval_seconds = [math]::Round($evalSec, 2)
                    tok_per_sec = if ($apiTok) { [math]::Round($apiTok, 2) } else { $null }
                    wall_tok_per_sec = if ($wallTok) { [math]::Round($wallTok, 2) } else { $null }
                    load_seconds = [math]::Round([double]$r.load_duration / 1e9, 2)
                    wall_seconds = [math]::Round($g.WallSec, 1)
                    processor = ($processor -join ' | ')
                    anomaly = $anomaly
                })
                Write-BenchLog ("  run {0}: api {1} tok/s | wall {2} tok/s {3}" -f `
                    $i, $rows[-1].tok_per_sec, $rows[-1].wall_tok_per_sec, $anomaly) $log
            } catch {
                $msg = "$_" -replace '\s+', ' '
                Write-BenchLog "  run $i FAILED: $msg" $log
                $rows.Add([pscustomobject]@{
                    model=$model; threads=$tag; run=$i; eval_tokens=$null; eval_seconds=$null
                    tok_per_sec=$null; wall_tok_per_sec=$null; load_seconds=$null
                    wall_seconds=$null; processor=$null; anomaly='run-failed'; error=$msg
                })
            }
        }
    }
}

$csv = Join-Path $res 'ollama-results.csv'
$rows | Export-Csv -Path $csv -Encoding utf8
Write-BenchLog "CSV written: $csv" $log

# Per-(model,threads) summary with the issue #1 variance metric (<5% spread).
$summary = $rows | Where-Object { $_.tok_per_sec } | Group-Object model, threads | ForEach-Object {
    $v = $_.Group.tok_per_sec
    $mean = ($v | Measure-Object -Average).Average
    $minV = ($v | Measure-Object -Minimum).Minimum
    $maxV = ($v | Measure-Object -Maximum).Maximum
    [pscustomobject]@{
        model = $_.Group[0].model; threads = $_.Group[0].threads; runs = $v.Count
        mean_tok_s = [math]::Round($mean, 2)
        mean_wall_tok_s = [math]::Round((($_.Group.wall_tok_per_sec | Where-Object { $_ }) |
            Measure-Object -Average).Average, 2)
        min = $minV; max = $maxV
        spread_pct = if ($maxV -gt 0) { [math]::Round(($maxV - $minV) / $mean * 100, 1) } else { $null }
        anomalies = ($_.Group | Where-Object { $_.anomaly }).Count
        processor = ($_.Group[0].processor)
    }
}
$summaryPath = Join-Path $res 'ollama-summary.csv'
$summary | Sort-Object mean_tok_s -Descending | Export-Csv -Path $summaryPath -Encoding utf8
$summary | Sort-Object mean_tok_s -Descending | Format-Table -AutoSize | Out-String | Write-Host
Write-BenchLog "Summary written: $summaryPath" $log