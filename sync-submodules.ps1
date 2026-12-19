<#
.SYNOPSIS
  Moves every submodule to the latest commit on its main branch and records
  that in the SOCIO parent repo.

.EXAMPLE
  .\sync-submodules.ps1           # pull main in each submodule, commit the pointer bump
  .\sync-submodules.ps1 -Push     # same, then push the parent repo

  Push your own work inside a submodule (e.g. socioweb) first, then run this.
#>
param([switch]$Push)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$subs = git config -f .gitmodules --get-regexp '^submodule\..*\.path$' | ForEach-Object { ($_ -split ' ', 2)[1] }

foreach ($s in $subs) {
    $branch = git config -f .gitmodules --get "submodule.$s.branch"
    if (-not $branch) { $branch = 'main' }
    Write-Host "== $s ($branch)" -ForegroundColor Cyan

    if (git -C $s status --porcelain) {
        Write-Warning "$s has uncommitted changes; commit or stash them first. Skipping."
        continue
    }
    git -C $s fetch --quiet origin
    git -C $s checkout --quiet $branch
    git -C $s pull --ff-only --quiet origin $branch
    if ($LASTEXITCODE -ne 0) { Write-Warning "$s could not fast-forward; resolve it by hand."; continue }
    $ahead = git -C $s rev-list --count "origin/$branch..HEAD"
    if ([int]$ahead -gt 0) { Write-Warning "$s has $ahead local commit(s) not pushed yet; push them so others can fetch this pointer." }
    git add -- $s
}

$summary = foreach ($s in $subs) {
    git diff --cached --quiet -- $s
    if ($LASTEXITCODE -ne 0) { "$s -> $(git -C $s log -1 --format='%h %s')" }
}

if (-not $summary) {
    Write-Host "All submodules already match their main branch. Nothing to commit." -ForegroundColor Green
    exit 0
}
git commit --quiet -m "chore: sync submodules to latest main" -m ($summary -join "`n") -- $subs
Write-Host "Committed:" -ForegroundColor Green
$summary | ForEach-Object { Write-Host "  $_" }

if ($Push) { git push }
