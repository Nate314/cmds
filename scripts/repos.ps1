# DESCRIPTION: List the git repos under your cdwork directories with their branch, changed files, and commits ahead/behind

# Emit UTF-8 so the arrows survive when the output is piped or redirected.
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$commonScript = Join-Path $PSScriptRoot '_common.ps1'
. $commonScript

$dotfile = Join-Path $PSScriptRoot '..\.dotfiles\.cdwork'

# Find repos at or below $Dir, up to $Depth folders down. Doesn't look inside a repo it has
# found, so submodules aren't listed separately. .git is a file rather than a folder in
# worktrees, so only its existence matters.
function Find-GitRepo([string]$Dir, [int]$Depth) {
    if (Test-Path -LiteralPath (Join-Path $Dir '.git')) { return $Dir }
    if ($Depth -eq 0) { return }
    Get-ChildItem -LiteralPath $Dir -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne 'node_modules' -and $_.Name -notlike '.*' } |
        ForEach-Object { Find-GitRepo $_.FullName ($Depth - 1) }
}

$roots = @(Get-ConfigValues $dotfile)
if ($roots.Count -eq 0) {
    Write-Host "No work directories configured. Add one path per line in: $dotfile" -ForegroundColor Red
    exit 1
}

foreach ($root in $roots) {
    Write-Host (Format-HomePath $root) -ForegroundColor Cyan
    if (-not (Test-Path $root)) {
        Write-Host '  (not found)' -ForegroundColor DarkGray
        continue
    }

    $rootPath = (Resolve-Path $root).ProviderPath.TrimEnd('\')
    $repoPaths = @(Find-GitRepo $rootPath 3)
    if ($repoPaths.Count -eq 0) {
        Write-Host '  (no git repos)' -ForegroundColor DarkGray
        continue
    }

    # Each repo needs its own git process, so read several at a time.
    $repos = $repoPaths | ForEach-Object -ThrottleLimit 5 -Parallel {
        . $using:commonScript
        $name = [System.IO.Path]::GetRelativePath($using:rootPath, $_)
        if ($name -eq '.') { $name = Split-Path $_ -Leaf }
        [PSCustomObject]@{ Name = $name; Path = $_; Status = Get-GitStatus $_ }
    } | Sort-Object Name

    $nameWidth = ($repos.Name | Measure-Object -Maximum -Property Length).Maximum + 2
    $branchWidth = ($repos | ForEach-Object { "$($_.Status.Branch)".Length } | Measure-Object -Maximum).Maximum + 2
    foreach ($repo in $repos) {
        # Pad outside the link so the underline doesn't extend past the name.
        $nameText = Format-Hyperlink (ConvertTo-FileUri $repo.Path) (Format-ColorText '96' $repo.Name)
        $line = '  ' + $nameText + (' ' * ($nameWidth - $repo.Name.Length))
        if (-not $repo.Status.Branch) {
            Write-Host ($line + (Format-ColorText '91' "(git can't read this repo)"))
            continue
        }
        $line += Format-ColorText '92' $repo.Status.Branch.PadRight($branchWidth)
        $notes = @()
        $statusText = Format-GitStatus $repo.Status
        if ($statusText) { $notes += $statusText }
        # Nothing to compare against, so ahead/behind can't show unpushed commits.
        if (-not $repo.Status.HasUpstream) { $notes += Format-ColorText '90' '(no upstream)' }
        Write-Host ($line + ($notes -join ' ')).TrimEnd()
    }
}
