# Read-only capture of the Strata engine environment (setup 1 evidence).
# Collects doctor, topology, model inspection and CLI help so we can see
# exactly which tuning levers the engine exposes on this machine.

param(
    [Parameter(Mandatory)][string]$OutDir
)

. (Join-Path $PSScriptRoot 'bench-common.ps1')

$strata = Resolve-Strata
$res = Join-Path $OutDir 'strata-engine-info'
New-Item -ItemType Directory -Force -Path $res | Out-Null

$captures = [ordered]@{
    'doctor'            = @('doctor')
    'topo'              = @('topo')
    'models-list'       = @('models')
    'engine-help'       = @('engine', '--help')
    'tune-help'         = @('tune', '--help')
    'bench-help'        = @('bench', 'run', '--help')
    'serve-help'        = @('serve', '--help')
}

foreach ($name in $captures.Keys) {
    Write-Host "Capturing: strata $($captures[$name] -join ' ')"
    $out = Join-Path $res "$name.txt"
    try {
        $file = Join-Path $env:TEMP ("strata-" + $name)
        & $strata @($captures[$name]) *> $file
        Copy-Item $file $out -Force
    } catch {
        "CAPTURE FAILED: $_" | Set-Content $out
    }
}

Write-Host "Engine info captured to $res"