# Ollama inference benchmark (setup 2) + CPU thread sweep (issue #3).
# Talks to the Ollama HTTP API directly - Strata is not involved and does
# not need to be running. Produces a CSV of tok/s per (model, threads, run).

param(
    [Parameter(Mandatory)][string]$OutDir,
    [int]$NumPredict = 256,          # generated tokens per run
    [int]$Repeats = 2,               # runs per (model, threads)
    [int[]]$ThreadSweep = @(0, 4, 8, 12, 16),  # 0 = Ollama default
    [string[]]$Models = @('qwen2.5vl:7b', 'llama3.2-vision')
)

. (Join-Path $PSScriptRoot 'bench-common.ps1')

if (-not (Ensure-Ollama)) { throw "Ollama did not start - aborting" }

$res = Join-Path $OutDir 'ollama'
New-Item -ItemType Directory -Force -Path $res | Out-Null
$log = Join-Path $res 'bench.log'
$rows = [System.Collections.Generic.List[object]]::new()

$prompt = 'Describe in detail what you see in this scenario and why it happens: a busy city intersection at night with heavy rain, reflections on wet asphalt, headlights, and pedestrians with umbrellas.'

foreach ($model in $Models) {
    foreach ($threads in $ThreadSweep) {
        $tag = if ($threads -eq 0) { 'default' } else { "t$threads" }
        Write-BenchLog "$model [$tag]" $log
        for ($i = 1; $i -le $Repeats; $i++) {
            $body = @{ model = $model; prompt = $prompt; stream = $false }
            if ($threads -ne 0) { $body.options = @{ num_thread = $threads; num_predict = $NumPredict } }
            else { $body.options = @{ num_predict = $NumPredict } }
            try {
                $t0 = Get-Date
                $r = Invoke-RestMethod -Uri http://localhost:11434/api/generate `
                    -Method Post -ContentType 'application/json' `
                    -Body ($body | ConvertTo-Json -Depth 5) -TimeoutSec 900
                $evalSec = $r.eval_duration / 1e9
                $toks = $r.eval_count
                $rows.Add([pscustomobject]@{
                    model = $model; threads = $tag; run = $i
                    eval_tokens = $toks
                    eval_seconds = [math]::Round($evalSec, 2)
                    tok_per_sec = if ($evalSec -gt 0) { [math]::Round($toks / $evalSec, 2) } else { $null }
                    load_seconds = [math]::Round(([double]$r.load_duration) / 1e9, 2)
                    wall_seconds = [math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
                })
                Write-BenchLog ("  run {0}: {1} tok/s" -f $i, $rows[-1].tok_per_sec) $log
            } catch {
                Write-BenchLog "  run $i FAILED: $_" $log
                $rows.Add([pscustomobject]@{ model=$model; threads=$tag; run=$i; eval_tokens=$null; eval_seconds=$null; tok_per_sec=$null; load_seconds=$null; wall_seconds=$null; error="$_" })
            }
        }
    }
}

$csv = Join-Path $res 'ollama-results.csv'
$rows | Export-Csv -Path $csv -NoTypeInformation -Encoding utf8
Write-BenchLog "CSV written: $csv" $log

# Average per (model, threads) with variance check (issue #1 metric: <5% spread)
$summary = $rows | Where-Object { $_.tok_per_sec } | Group-Object model, threads | ForEach-Object {
    $v = $_.Group.tok_per_sec
    [pscustomobject]@{
        model = $_.Group[0].model; threads = $_.Group[0].threads
        runs = $v.Count
        mean_tok_s = [math]::Round(($v | Measure-Object -Average).Average, 2)
        min = ($v | Measure-Object -Minimum).Minimum
        max = ($v | Measure-Object -Maximum).Maximum
        spread_pct = if (($v | Measure-Object -Maximum).Maximum -gt 0) {
            [math]::Round((($v | Measure-Object -Maximum).Maximum - ($v | Measure-Object -Minimum).Minimum) / ($v | Measure-Object -Average).Average * 100, 1)
        } else { $null }
    }
}
$summary | Sort-Object mean_tok_s -Descending |
    Export-Csv (Join-Path $res 'ollama-summary.csv') -NoTypeInformation -Encoding utf8
$summary | Sort-Object mean_tok_s -Descending | Format-Table -AutoSize | Out-String | Write-Host