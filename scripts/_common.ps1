# DESCRIPTION: Shared helpers (colors, OSC 8 hyperlinks, path display, git status, config files) dot-sourced by other scripts in this repo — not a standalone command, so it has no .bat entry point.

$e = [char]27
$bel = [char]7

function Format-ColorText([string]$Code, [string]$Text) { "$e[${Code}m$Text$e[0m" }

# OSC 8 hyperlink: wraps $Text so terminals like Windows Terminal make it Ctrl+clickable.
function Format-Hyperlink([string]$Uri, [string]$Text) { "$e]8;;$Uri$bel$Text$e]8;;$bel" }

# Percent-encode each '/'-separated segment of a URI path independently, so the slashes
# themselves stay literal instead of becoming %2F.
function ConvertTo-EncodedUriPath([string]$Path) {
    return ($Path -split '/' | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/'
}

# Convert a Windows filesystem path to a file:// URI, percent-encoding unsafe characters
# while preserving the drive-letter colon and path separators.
function ConvertTo-FileUri([string]$Path) {
    if (-not $Path) { return $null }
    $forward = ($Path -replace '\\', '/').TrimEnd('/')
    $encoded = ConvertTo-EncodedUriPath $forward
    # ':' is illegal in Windows filenames except after a drive letter, so restoring it
    # from EscapeDataString's %3A everywhere is safe and keeps "C:" readable in the URI.
    $encoded = $encoded -replace '%3A', ':'
    return "file:///$encoded"
}

# Convert a Windows folder path to a vscode://file/ URI that opens it in VS Code. The
# trailing slash marks the target as a folder rather than a file.
function ConvertTo-VSCodeUri([string]$Path) {
    $fileUri = ConvertTo-FileUri $Path
    if (-not $fileUri) { return $null }
    return ($fileUri -replace '^file:///', 'vscode://file/') + '/'
}

# Collapse the user's home directory prefix to "~", tolerating either slash style.
function Format-HomePath([string]$Path) {
    if (-not $Path) { return $Path }
    $homePath = $env:USERPROFILE
    if (-not $homePath) { return $Path }
    $normPath = $Path.TrimEnd('\', '/') -replace '/', '\'
    $normHome = $homePath.TrimEnd('\', '/') -replace '/', '\'
    if ($normPath -ieq $normHome) { return '~' }
    if ($normPath.StartsWith("$normHome\", [System.StringComparison]::OrdinalIgnoreCase)) {
        return '~' + $Path.Substring($normHome.Length)
    }
    return $Path
}

# Read a .dotfiles config file's values: every line that isn't blank or a # comment, trimmed.
function Get-ConfigValues([string]$Path) {
    if (-not (Test-Path $Path)) { return }
    Get-Content $Path |
        Where-Object { $_ -notmatch '^\s*#' -and $_.Trim() -ne '' } |
        ForEach-Object { $_.Trim() }
}

# Build a link to a repo's page on github.com from its origin remote. Returns $null when
# there's no origin or it isn't a github.com URL.
function ConvertTo-GitHubRepoUrl([string]$RepoDir) {
    $remote = git -C $RepoDir config --get remote.origin.url 2>$null
    if (-not $remote) { return $null }
    $httpsUrl = ($remote -replace '^git@github\.com:', 'https://github.com/') -replace '\.git$', ''
    if ($httpsUrl -notmatch '^https://github\.com/') { return $null }
    return $httpsUrl
}

# Build a link to a branch's page on github.com. Returns $null when there's no branch or the
# repo isn't on github.com — a link to a branch's page only makes sense there, not on other
# git hosts.
function ConvertTo-GitHubBranchUrl([string]$RepoDir, [string]$BranchName) {
    if (-not $BranchName) { return $null }
    $repoUrl = ConvertTo-GitHubRepoUrl $RepoDir
    if (-not $repoUrl) { return $null }
    return "$repoUrl/tree/$(ConvertTo-EncodedUriPath $BranchName)"
}

# Branch, changed-file count, and commits ahead/behind the upstream (as of the last fetch).
# Branch is $null when the folder can't be read as a repo. HasUpstream is false when the
# branch was never pushed or its upstream branch is gone. --no-optional-locks keeps this from
# taking index.lock and making a git command the user runs at the same moment fail.
function Get-GitStatus([string]$RepoDir) {
    $status = [PSCustomObject]@{ Branch = $null; HasUpstream = $false; Changed = 0; Ahead = 0; Behind = 0 }
    foreach ($line in git --no-optional-locks -C $RepoDir status --porcelain=v2 --branch 2>$null) {
        if ($line -match '^# branch\.head (.+)$') {
            $status.Branch = $Matches[1]
        } elseif ($line -match '^# branch\.ab \+(\d+) -(\d+)$') {
            $status.HasUpstream = $true
            $status.Ahead = [int]$Matches[1]
            $status.Behind = [int]$Matches[2]
        } elseif ($line -notlike '#*') {
            $status.Changed++
        }
    }
    return $status
}

# Format a Get-GitStatus result, e.g. "*3 ↑1 ↓2", with the parts that are zero left out.
# Empty when the repo is clean and in sync.
function Format-GitStatus($Status) {
    $parts = @()
    if ($Status.Changed) { $parts += Format-ColorText '93' "*$($Status.Changed)" }
    if ($Status.Ahead) { $parts += Format-ColorText '96' "↑$($Status.Ahead)" }
    if ($Status.Behind) { $parts += Format-ColorText '91' "↓$($Status.Behind)" }
    return $parts -join ' '
}
