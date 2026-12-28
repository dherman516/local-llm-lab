# Strata native engine benchmark (setup 1).
# Runs strata's standard-v1 protocol against each installed run config.
# The bench command starts its own engine instance and stops it afterwards,
# so Strata (the app/agent) does NOT need to be running.

param(
    [Parameter(Mandatory)][string]$OutDir,
    [string[]]$Profiles = @('qwen4-35b-a3b-gsq-rco-iq3_xxs', 'qwen4-35b-a3b-balanced'),
    [switch]$SkipSmoke
)

. (Join-Path $PSScriptRoot 'bench-common.ps1')

$strata = Resolve-Strata
$res = Join-Path $OutDir 'strata'
New-Item -ItemType Directory -Force -Path $res | Out-Null
$log = Join-Path $res 'bench.log'

Write-BenchLog "Capturing installed run configs" $log
& $strata models list *> (Join-Path $res 'models-list.txt')

foreach ($profile in $Profiles) {
    Write-BenchLog "standard-v1 bench: $profile (this can take a while)" $log
    $t0 = Get-Date
    & $strata bench run --profile $profile --output json --quiet *> (Join-Path $res "bench-$profile.txt")
    $code = $LASTEXITCODE
    Write-BenchLog "bench $profile finished in $([int]((Get-Date)-$t0).TotalMinutes) min (exit $code)" $log
    if ($code -ne 0) { Write-BenchLog "WARNING: non-zero exit for $profile - see bench-$profile.txt" $log }
}

if (-not $SkipSmoke) {
    $smokeOut = Join-Path $res 'serving-smoke'
    Write-BenchLog "serving-smoke suite on compact config" $log
    & $strata bench run --profile 'qwen4-35b-a3b-gsq-rco-iq3_xxs' `
        --suite serving-smoke --out $smokeOut --output json *> (Join-Path $res 'serving-smoke.txt')
    Write-BenchLog "serving-smoke finished (exit $LASTEXITCODE)" $log
}

Write-BenchLog "Strata bench section complete" $log