# DESCRIPTION: Show which program is listening on a TCP port and offer to stop it

param([string]$Port)

$portNumber = 0
if (-not [int]::TryParse($Port, [ref]$portNumber) -or $portNumber -lt 1 -or $portNumber -gt 65535) {
    Write-Host 'Usage: port <1-65535>' -ForegroundColor Red
    exit 1
}

# IDs of the processes listening on the port. One process often listens on both IPv4 and
# IPv6, hence -Unique.
function Get-ListenerId([int]$PortNumber) {
    Get-NetTCPConnection -LocalPort $PortNumber -State Listen -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty OwningProcess -Unique
}

$listenerIds = @(Get-ListenerId $portNumber)
if ($listenerIds.Count -eq 0) {
    Write-Host "Nothing is listening on TCP port $portNumber." -ForegroundColor Green
    exit
}

# These hold the port on behalf of a container or a program inside WSL. Stopping them would
# take down Docker or WSL networking as a whole, not just the one thing using the port.
$forwarders = 'com.docker.backend', 'wslrelay', 'wslhost'

$stopped = $false
foreach ($id in $listenerIds) {
    $process = Get-Process -Id $id -ErrorAction SilentlyContinue
    if (-not $process) { continue }

    Write-Host "$($process.ProcessName) (PID $id) is listening on port $portNumber" -ForegroundColor Cyan
    # The command line tells apart programs that share a name, such as several node servers.
    # It's empty for processes that belong to another user or the system.
    $commandLine = (Get-CimInstance Win32_Process -Filter "ProcessId=$id" -ErrorAction SilentlyContinue).CommandLine
    if ($commandLine) { Write-Host "  $commandLine" -ForegroundColor DarkGray }

    if ($id -eq 4) {
        Write-Host '  This is Windows itself, so it can''t be stopped here.' -ForegroundColor Yellow
        continue
    }
    if ($process.ProcessName -in $forwarders) {
        Write-Host '  This forwards the port for Docker or WSL. Stop the container or the program inside WSL instead.' -ForegroundColor Yellow
        continue
    }

    $answer = "$(Read-Host 'Stop it? (y/N)')".Trim()
    if ($answer -notin 'y', 'yes') { continue }
    try {
        Stop-Process -InputObject $process -Force -ErrorAction Stop
        $stopped = $true
    } catch {
        Write-Host "Couldn't stop it: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host 'It may need a terminal running as administrator.' -ForegroundColor Yellow
    }
}

# Check rather than assume: tools such as nodemon restart the program they manage.
if ($stopped) {
    Start-Sleep -Milliseconds 500
    if (@(Get-ListenerId $portNumber).Count -eq 0) {
        Write-Host "Port $portNumber is free." -ForegroundColor Green
    } else {
        Write-Host "Port $portNumber is still in use. Run 'port $portNumber' again to see what has it." -ForegroundColor Yellow
    }
}
