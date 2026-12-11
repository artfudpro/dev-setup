<#
.SYNOPSIS
    One-command developer setup for Windows.

.DESCRIPTION
    Installs the common dev toolset from tools.txt via winget and installs
    the dotfiles in dotfiles/ (see README.md).

    Run dry-run first to see what would happen:
        .\setup-windows.ps1 -DryRun

    Then run for real (from your own account; winget may prompt for
    elevation for some packages such as Docker Desktop):
        .\setup-windows.ps1

.PARAMETER DryRun
    Print every action without installing or changing anything.

.PARAMETER SkipDotfiles
    Install tools only; do not touch dotfiles.

.NOTES
    Safety: read this script before running it. It installs software with
    winget and copies files into your home directory. It never touches
    system files outside the installers' normal locations.
#>
param(
    [switch]$DryRun,
    [switch]$SkipDotfiles
)

$ErrorActionPreference = 'Stop'

$ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$ToolsFile  = Join-Path $ScriptDir 'tools.txt'
$DotfilesDir = Join-Path $ScriptDir 'dotfiles'

function Write-Step {
    param([string]$Message)
    if ($DryRun) { Write-Host "[dry-run] $Message" } else { Write-Host "[run] $Message" }
}

function Write-Note {
    param([string]$Message)
    Write-Host "[note] $Message"
}

function Test-CommandExists {
    param([string]$Command)
    return $null -ne (Get-Command $Command -ErrorAction SilentlyContinue)
}

if (-not (Test-Path $ToolsFile)) {
    Write-Error "Shared tool list not found: $ToolsFile"
    exit 1
}

# --- 1. winget ----------------------------------------------------------------
if (-not (Test-CommandExists 'winget')) {
    Write-Error 'winget was not found. Install "App Installer" from the Microsoft Store, then run this script again.'
    exit 1
}
Write-Note "winget found: $((winget --version).Trim())"

# --- 2. Tools from the shared list --------------------------------------------
foreach ($line in (Get-Content $ToolsFile)) {
    # Skip comments and blank lines.
    if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) {
        continue
    }

    $fields = $line -split '\|'
    $name      = $fields[0].Trim()
    $wingetId  = $fields[3].Trim()
    $checkCmd  = $fields[4].Trim()

    if (Test-CommandExists $checkCmd) {
        Write-Host "[skip] $name (already installed)"
        continue
    }

    if ($wingetId -eq '-') {
        Write-Note "$name is not available via winget — skipping (install it manually, see README.md)."
        continue
    }

    Write-Step "winget install --id $wingetId --accept-source-agreements --accept-package-agreements"
    if (-not $DryRun) {
        winget install --id $wingetId --accept-source-agreements --accept-package-agreements
    }
}

# --- 3. Dotfiles ---------------------------------------------------------------
if ($SkipDotfiles) {
    Write-Note 'Skipping dotfiles (-SkipDotfiles).'
}
else {
    Write-Host 'Installing dotfiles...'

    # .gitconfig — never overwrite an existing one.
    $gitconfig = Join-Path $HOME '.gitconfig'
    if (Test-Path $gitconfig) {
        Write-Note '~/.gitconfig already exists — leaving it alone (merge dotfiles/.gitconfig by hand if you want these settings).'
    }
    else {
        Write-Step "Copy dotfiles/.gitconfig to $gitconfig (remember to edit the [user] name/email placeholders)"
        if (-not $DryRun) {
            Copy-Item (Join-Path $DotfilesDir '.gitconfig') $gitconfig
            Write-Host '[done] Installed ~/.gitconfig — edit the [user] name/email placeholders.'
        }
    }

    # VS Code settings — never overwrite an existing file.
    $vscodeSettings = Join-Path $env:APPDATA 'Code\User\settings.json'
    if (Test-Path $vscodeSettings) {
        Write-Note 'VS Code settings.json already exists — leaving it alone.'
    }
    else {
        Write-Step "Copy dotfiles/vscode-settings.json to $vscodeSettings"
        if (-not $DryRun) {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $vscodeSettings) | Out-Null
            Copy-Item (Join-Path $DotfilesDir 'vscode-settings.json') $vscodeSettings
            Write-Host '[done] Installed VS Code settings.'
        }
    }

    # Shell aliases: dotfiles/aliases.sh is written for bash/zsh (Git Bash,
    # WSL, macOS/Linux). It is not installed into PowerShell automatically;
    # see README.md if you want the same aliases in PowerShell.
    Write-Note 'Shell aliases (dotfiles/aliases.sh) are for bash/zsh (Git Bash / WSL) — not installed into PowerShell. See README.md.'
}

Write-Host ''
Write-Host 'Done. Restart your terminal to pick up the new tools on PATH.'
Write-Host 'If Docker Desktop was installed, open it once to finish its first-run setup.'
