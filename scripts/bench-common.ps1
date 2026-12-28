# Shared helpers for the benchmark scripts. Dot-source from sibling scripts.
# Requires PowerShell 7.

function Resolve-Strata {
    $cmd = Join-Path $env:LOCALAPPDATA 'Strata\terminal\current\bin\strata.cmd'
    if (Test-Path $cmd) { return $cmd }
    $found = Get-Command strata -ErrorAction SilentlyContinue
    if ($found) { return $found.Source }
    throw "Strata CLI not found (looked at $cmd and PATH)"
}

function Write-BenchLog {
    param([string]$Message, [string]$LogFile)
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    Write-Host $line
    if ($LogFile) { Add-Content -Path $LogFile -Value $line -Encoding utf8 }
}

function Get-SystemInfoText {
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $os   = Get-CimInstance Win32_OperatingSystem
    $gpu  = Get-CimInstance Win32_VideoController | Select-Object -First 1
    $ramGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $freeGB = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    @"
Date:        $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
CPU:         $($cpu.Name) ($($cpu.NumberOfCores)C/$($cpu.NumberOfLogicalProcessors)T @ $($cpu.MaxClockSpeed) MHz)
RAM:         $ramGB GB total, $freeGB GB free before run
GPU:         $($gpu.Name)  driver $($gpu.DriverVersion)
OS:          $($os.Caption) build $($os.BuildNumber)
Strata:      $(& (Resolve-Strata) --version 2>$null | Select-Object -First 1)
Ollama:      $(try { (Invoke-RestMethod http://localhost:11434/api/version -TimeoutSec 5).version } catch { 'not running' })
"@
}

function Ensure-Ollama {
    try {
        Invoke-RestMethod http://localhost:11434/api/version -TimeoutSec 5 | Out-Null
        return $true
    } catch {
        Write-Host 'Ollama not running - starting "ollama serve"...'
        Start-Process -FilePath 'ollama' -ArgumentList 'serve' -WindowStyle Hidden
        for ($i = 0; $i -lt 30; $i++) {
            Start-Sleep -Seconds 1
            try { Invoke-RestMethod http://localhost:11434/api/version -TimeoutSec 3 | Out-Null; return $true } catch {}
        }
        return $false
    }
}