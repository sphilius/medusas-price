# deploy_pages.ps1 - export the Web build and publish it to GitHub Pages.
#
#   .\tools\deploy_pages.ps1              export, then publish
#   .\tools\deploy_pages.ps1 -SkipExport  publish the build already in build\web
#
# Where it goes: the gh-pages branch of this repo's origin, served at
# https://sphilius.github.io/medusas-price/ (Settings > Pages > Deploy from a branch,
# gh-pages, / (root)). The branch holds only the built files, and each deploy replaces
# it (one commit, force-pushed), so old 40 MB builds do not pile up in the repo.
# The deploy commit names the source branch and commit, so you can tell what is live.
# GitHub Pages caches files for up to 10 minutes: after a deploy, hard-refresh if the
# old build still shows. It is HTTPS, so phones load it without the Chrome flag.
param(
    [switch]$SkipExport,
    # Extra lines for the deploy commit message (for example a co-author trailer).
    [string]$Note = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$web = Join-Path $root 'build\web'

# 1. Export (same command as play_web.ps1). `godot` is the profile function or godot.cmd on PATH.
if (-not $SkipExport) {
    if (-not (Get-Command godot -ErrorAction SilentlyContinue)) {
        Write-Host 'godot command not found. Open a new PowerShell window (loads the profile) and retry.' -ForegroundColor Red
        exit 1
    }
    New-Item -ItemType Directory -Force -Path $web | Out-Null
    Write-Host 'Exporting Web build...' -ForegroundColor Cyan
    $ErrorActionPreference = 'Continue'
    $log = godot --headless --path $root --export-release 'Web' 'build/web/index.html' 2>&1 | ForEach-Object { "$_" }
    $exportCode = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $log | Where-Object { $_ -match 'ERROR' } | ForEach-Object { Write-Host $_ -ForegroundColor Red }
    if ($exportCode -ne 0) {
        Write-Host "Export failed (exit $exportCode)." -ForegroundColor Red
        exit 1
    }
}
if (-not (Test-Path (Join-Path $web 'index.html'))) {
    Write-Host "No build in $web. Run without -SkipExport." -ForegroundColor Red
    exit 1
}

# 2. Stage the files in a throwaway folder with its own git repo.
$stage = Join-Path ([System.IO.Path]::GetTempPath()) 'medusas-price-pages'
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Path $stage | Out-Null
Copy-Item -Path (Join-Path $web '*') -Destination $stage -Recurse
# .nojekyll: serve the files as they are (no Jekyll pass), which also deploys faster.
New-Item -ItemType File -Path (Join-Path $stage '.nojekyll') | Out-Null

$sha = git -C $root rev-parse --short HEAD
$branch = git -C $root branch --show-current
$dirty = if (git -C $root status --porcelain --untracked-files=no) { ' (with uncommitted changes)' } else { '' }
$message = "Deploy $branch @ $sha$dirty"
if ($Note) { $message += "`n`n$Note" }

# 3. Commit and force-push to gh-pages. The commit uses this repo's git identity.
$name = git -C $root config user.name
$email = git -C $root config user.email
git -C $stage init -q -b gh-pages
git -C $stage -c "user.name=$name" -c "user.email=$email" add -A
git -C $stage -c "user.name=$name" -c "user.email=$email" commit -q -m $message
$remote = git -C $root remote get-url origin
Write-Host "Publishing $branch @ $sha to gh-pages..." -ForegroundColor Cyan
git -C $stage push -f $remote gh-pages
if ($LASTEXITCODE -ne 0) {
    Write-Host 'Push failed.' -ForegroundColor Red
    exit 1
}
Remove-Item -Recurse -Force $stage
Write-Host 'Done. Live in about a minute at https://sphilius.github.io/medusas-price/' -ForegroundColor Green
