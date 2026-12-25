# DESCRIPTION: Change directory to the configured work directory, or pick one from a list if several are configured (~\cmds\.dotfiles\.cdwork)

. (Join-Path $PSScriptRoot '_common.ps1')

$dotfile = Join-Path $HOME 'cmds\.dotfiles\.cdwork'

if (-not (Test-Path $dotfile)) {
    Write-Host "Work directory not configured. Set a path in: $dotfile" -ForegroundColor Red
    exit 1
}

$workDirs = @(Get-Content $dotfile |
    Where-Object { $_ -notmatch '^\s*#' -and $_.Trim() -ne '' } |
    ForEach-Object { $_.Trim() })

if ($workDirs.Count -eq 0) {
    Write-Host "No path found in $dotfile" -ForegroundColor Red
    exit 1
}

if ($workDirs.Count -eq 1) {
    $workDir = $workDirs[0]
} else {
    Write-Host 'Work directories' -ForegroundColor Cyan
    for ($i = 0; $i -lt $workDirs.Count; $i++) {
        Write-Host ('{0,2}. {1}' -f ($i + 1), (Format-HomePath $workDirs[$i])) -NoNewline
        if (Test-Path $workDirs[$i]) { Write-Host '' } else { Write-Host ' (not found)' -ForegroundColor DarkGray }
    }

    $workDir = $null
    while (-not $workDir) {
        # Quoted because Read-Host returns $null at end of input, which counts as cancelling.
        $answer = "$(Read-Host 'Number to go to (Enter to cancel)')".Trim()
        if (-not $answer) {
            # The PowerShell wrapper runs Set-Location on whatever this prints, and printing
            # nothing would send it to the home directory, so print the current directory to
            # stay put. cdwork.bat only moves when the temp file exists, so don't write it.
            Write-Output (Get-Location).ProviderPath
            exit
        }

        $n = 0
        if (-not [int]::TryParse($answer, [ref]$n) -or $n -lt 1 -or $n -gt $workDirs.Count) {
            Write-Host "Enter a number from 1 to $($workDirs.Count)." -ForegroundColor Red
        } elseif (-not (Test-Path $workDirs[$n - 1])) {
            Write-Host "Directory does not exist: $($workDirs[$n - 1])" -ForegroundColor Red
        } else {
            $workDir = $workDirs[$n - 1]
        }
    }
}

if (-not (Test-Path $workDir)) {
    Write-Host "Configured work directory does not exist: $workDir" -ForegroundColor Red
    exit 1
}

# Resolve to a fully-expanded absolute path before handing it to cdwork.bat: PowerShell's
# Test-Path understands shorthand like "~", but the "cd /d" that cdwork.bat runs in cmd.exe
# does not, so a literal "~/..." string fails there with a syntax error.
$workDir = (Resolve-Path $workDir).ProviderPath

# Write path to temp file so cdwork.bat can cd to it (child process can't change parent's directory)
$workDir | Set-Content "$env:TEMP\_cdwork_result.txt"

# Also print the path to stdout, since the PowerShell wrapper documented in the README
# (`function cdwork { Set-Location (& "$HOME\cmds\scripts\cdwork.ps1") }`) needs this
# script's output, not the temp file, to do the actual Set-Location.
Write-Output $workDir
