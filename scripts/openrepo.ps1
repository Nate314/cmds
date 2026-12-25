# DESCRIPTION: Open the current repo's GitHub page in the browser, at the current branch

. (Join-Path $PSScriptRoot '_common.ps1')

$repoDir = (Get-Location).ProviderPath
git -C $repoDir rev-parse --git-dir 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host 'Not in a git repo.' -ForegroundColor Red
    exit 1
}

$url = ConvertTo-GitHubRepoUrl $repoDir
if (-not $url) {
    Write-Host "This repo's origin remote isn't on github.com." -ForegroundColor Red
    exit 1
}

# Empty when a specific commit is checked out rather than a branch.
$branch = git -C $repoDir branch --show-current
if ($branch) {
    # GitHub shows a 404 for a branch it doesn't have.
    git -C $repoDir rev-parse --verify --quiet "refs/remotes/origin/$branch" | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $url = ConvertTo-GitHubBranchUrl $repoDir $branch
    } else {
        Write-Host "Branch '$branch' isn't on GitHub yet, so opening the repo's main page." -ForegroundColor Yellow
    }
}

Write-Host "Opening $url" -ForegroundColor Green
Start-Process $url
