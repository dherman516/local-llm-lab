# Strata native engine benchmark (setup 1).
#
# IMPORTANT: `strata bench run --profile` needs a SAVED profile, not the
# installed run-config name. Passing the run-config name exits 5 with
# "profile ... is not saved; use strata profile create". This version lists
# saved profiles first, benchmarks only those that exist, and fails loudly
# with the exact create command if none match.
#
# The bench command starts its own engine instance and stops it afterwards,
# so the Strata app does NOT need to be running.

param(
    [Parameter(Mandatory)][string]$OutDir,
    # Saved profiles to bench. Default: EVERY saved "launch-*" profile found
    # via `strata profile list` (so new models are covered automatically).
    [string[]]$Profiles = @(),
    # Profile for the serving-smoke suite. Default: first bench profile.
    [string]$SmokeProfile = '',
    # Wall-clock cap per profile. A slow model (inkling: ~0.33 tok/s decode)
    # can legitimately take hours; the cap kills the engine tree and moves on
    # instead of eating the night. 180 min covers the observed glimmer run
    # (128 min) with headroom.
    [int]$BenchTimeoutMin = 180,
    [switch]$SkipSmoke
)

. (Join-Path $PSScriptRoot 'bench-common.ps1')

$strata = Resolve-Strata
$res = Join-Path $OutDir 'strata'
New-Item -ItemType Directory -Force -Path $res | Out-Null
$log = Join-Path $res 'bench.log'

Write-BenchLog "Capturing installed run configs and saved profiles" $log
& $strata models list *> (Join-Path $res 'models-list.txt')
$profileList = & $strata profile list 2>&1 | Out-String
$profileList | Set-Content (Join-Path $res 'profiles-list.txt') -Encoding utf8
Write-BenchLog "Saved profiles found:" $log
foreach ($line in ($profileList -split "`n")) {
    if ($line.Trim()) { Write-BenchLog "  $($line.Trim())" $log }
}

# Auto-cover every saved launch-* profile unless explicitly overridden.
if ($Profiles.Count -eq 0) {
    $Profiles = @($profileList -split "`n" |
        ForEach-Object { ($_.Trim() -split '\s+')[0] } |
        Where-Object { $_ -like 'launch-*' })
    Write-BenchLog "Auto-selected profiles: $($Profiles -join ', ')" $log
}
if (-not $SmokeProfile -and $Profiles.Count -gt 0) { $SmokeProfile = $Profiles[0] }

# Record effective settings per profile - this is the tuning evidence.
foreach ($p in $Profiles) {
    if ($profileList -notmatch [regex]::Escape($p)) {
        Write-BenchLog "MISSING profile '$p'. Create it with:" $log
        Write-BenchLog "  strata profile create $p --from-config <run-config.json>" $log
        Write-BenchLog "  (run configs live under $env:USERPROFILE\.strata\models)" $log
        continue
    }
    & $strata profile show $p *> (Join-Path $res "profile-show-$p.txt")
    & $strata profile validate $p *> (Join-Path $res "profile-validate-$p.txt")
}

foreach ($profile in $Profiles) {
    if ($profileList -notmatch [regex]::Escape($profile)) { continue }
    $benchFile = Join-Path $res "bench-$profile.txt"
    Write-BenchLog "standard-v1 bench: $profile (capped at $BenchTimeoutMin min)" $log
    $t0 = Get-Date
    $proc = Start-Process -FilePath $strata `
        -ArgumentList @('bench', 'run', '--profile', $profile, '--output', 'json', '--quiet') `
        -RedirectStandardOutput $benchFile -RedirectStandardError "$benchFile.err" `
        -NoNewWindow -PassThru
    if (-not $proc.WaitForExit($BenchTimeoutMin * 60 * 1000)) {
        Write-BenchLog "TIMEOUT: $profile exceeded $BenchTimeoutMin min - killing engine tree (PID $($proc.Id))" $log
        & taskkill /PID $proc.Id /T /F *> $null
        Start-Sleep -Seconds 3
        Write-BenchLog "  partial results kept in $(Split-Path $benchFile -Leaf); moving to next profile" $log
        continue
    }
    $code = $proc.ExitCode
    $mins = [math]::Round(((Get-Date) - $t0).TotalMinutes, 1)
    Write-BenchLog "bench $profile finished in $mins min (exit $code)" $log
    if ($code -ne 0) {
        Write-BenchLog "WARNING: non-zero exit $code for $profile - see bench-$profile.txt" $log
    }
}

if (-not $SkipSmoke) {
    if ($profileList -match [regex]::Escape($SmokeProfile)) {
        $smokeOut = Join-Path $res 'serving-smoke'
        Write-BenchLog "serving-smoke suite on $SmokeProfile" $log
        & $strata bench run --profile $SmokeProfile `
            --suite serving-smoke --out $smokeOut --output json *> (Join-Path $res 'serving-smoke.txt')
        Write-BenchLog "serving-smoke finished (exit $LASTEXITCODE)" $log
    } else {
        Write-BenchLog "skipping serving-smoke: profile '$SmokeProfile' not saved" $log
    }
}

Write-BenchLog "Strata bench section complete" $log