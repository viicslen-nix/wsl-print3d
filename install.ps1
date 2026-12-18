#Requires -Version 5.1
<#
.SYNOPSIS
    Downloads and imports the wsl-print3d NixOS-WSL distribution.

.DESCRIPTION
    Downloads the latest wsl-print3d.wsl release, verifies its SHA-256, imports it
    as a WSL 2 distribution (default name: NixOS-Print3D), enables WSL mirrored
    networking (needed for the Windows-side OrcaSlicer and ComfyUI MCP servers),
    and optionally starts the distribution.
#>
[CmdletBinding()]
param(
    [string]$DistroName = "NixOS-Print3D",
    [string]$InstallDir = "",
    [switch]$NoLaunch
)

$ErrorActionPreference = "Stop"

$Repo = "viicslen-nix/wsl-print3d"
$RootfsUrl = "https://github.com/$Repo/releases/latest/download/wsl-print3d.wsl"
$ShaUrl = "$RootfsUrl.sha256"

if (-not $InstallDir) {
    $InstallDir = Join-Path (Join-Path $env:USERPROFILE "WSL") $DistroName
}

function Write-Step($Message) {
    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Fail($Message) {
    Write-Host ""
    Write-Host "ERROR: $Message" -ForegroundColor Red
    exit 1
}

# Old Windows PowerShell defaults to TLS 1.0, which GitHub rejects.
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
}

if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    Fail "wsl.exe was not found. Windows 10 (2004 or newer) or Windows 11 is required."
}

$previousErrorAction = $ErrorActionPreference
$ErrorActionPreference = "Continue"
$statusOutput = (& wsl.exe --status 2>&1 | Out-String)
$statusCode = $LASTEXITCODE
$ErrorActionPreference = $previousErrorAction
if ($statusCode -ne 0 -and $statusOutput -match "not installed|not enabled|has not been enabled|requires") {
    Write-Host "WSL is not enabled yet." -ForegroundColor Yellow
    Write-Host "Open PowerShell as Administrator and run:"
    Write-Host "    wsl --install --no-distribution"
    Write-Host "Restart your PC, then run this installer again."
    exit 1
}

# Free space check: the compressed image plus the extracted distro.
$checkPath = $InstallDir
while ($checkPath -and -not (Test-Path $checkPath)) {
    $checkPath = Split-Path $checkPath -Parent
}
if ($checkPath) {
    $drive = (Get-Item $checkPath).PSDrive
    if ($drive -and $drive.Free -lt 15GB) {
        Fail ("Not enough free space on {0}: need at least 15 GB, found {1:N1} GB." -f $drive.Name, ($drive.Free / 1GB))
    }
}

# Refuse to clobber an existing distro without consent.
$existing = @()
$previousErrorAction = $ErrorActionPreference
$ErrorActionPreference = "Continue"
try {
    $raw = & wsl.exe -l -q 2>$null
    if ($LASTEXITCODE -eq 0) {
        $existing = @($raw | ForEach-Object { ($_ -replace "`0", "").Trim() } | Where-Object { $_ })
    }
} catch {
} finally {
    $ErrorActionPreference = $previousErrorAction
}
if ($existing -contains $DistroName) {
    $answer = Read-Host "$DistroName is already installed. Replace it? ALL FILES INSIDE IT WILL BE DELETED [y/N]"
    if ($answer -notmatch '^(y|yes)$') {
        Write-Host "Nothing changed."
        exit 0
    }
    Write-Step "Removing the existing $DistroName"
    $ErrorActionPreference = "Continue"
    & wsl.exe --terminate $DistroName *> $null
    & wsl.exe --unregister $DistroName *> $null
    $ErrorActionPreference = $previousErrorAction
}

$workDir = Join-Path ([System.IO.Path]::GetTempPath()) "wsl-print3d-install"
New-Item -ItemType Directory -Force -Path $workDir | Out-Null
$rootfs = Join-Path $workDir "wsl-print3d.wsl"
$shaFile = Join-Path $workDir "wsl-print3d.wsl.sha256"

Write-Step "Downloading the latest rootfs (this can take a few minutes)"
if (Test-Path $rootfs) {
    Remove-Item $rootfs -Force
}
if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
    & curl.exe -L --fail --retry 3 --progress-bar -o $rootfs $RootfsUrl
    if ($LASTEXITCODE -ne 0) {
        Fail "Downloading $RootfsUrl failed."
    }
    & curl.exe -L --fail --retry 3 -s -o $shaFile $ShaUrl
    if ($LASTEXITCODE -ne 0) {
        Fail "Downloading $ShaUrl failed."
    }
} else {
    Invoke-WebRequest -Uri $RootfsUrl -OutFile $rootfs -UseBasicParsing
    Invoke-WebRequest -Uri $ShaUrl -OutFile $shaFile -UseBasicParsing
}

Write-Step "Verifying the download"
$expected = ((Get-Content $shaFile -Raw) -replace "^\s+", "") -split "\s+" | Select-Object -First 1
$actual = (Get-FileHash -Path $rootfs -Algorithm SHA256).Hash
if (-not $expected -or $actual.ToLowerInvariant() -ne $expected.ToLowerInvariant()) {
    Remove-Item $rootfs -Force -ErrorAction SilentlyContinue
    Fail "SHA-256 mismatch: the download is corrupted. Run the installer again."
}
Write-Host "Checksum OK."

Write-Step "Installing $DistroName into $InstallDir"
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null

& wsl.exe --import $DistroName $InstallDir $rootfs --version 2
if ($LASTEXITCODE -ne 0) {
    Fail ("Could not import {0}. Check that virtualization is enabled and WSL 2 is installed (run 'wsl --update' as Administrator)." -f $DistroName)
}

Write-Step "Enabling WSL mirrored networking"
$wslConfig = Join-Path $env:USERPROFILE ".wslconfig"
$configChanged = $false
if (Test-Path $wslConfig) {
    $text = [System.IO.File]::ReadAllText($wslConfig)
    if ($text -match '(?im)^\s*networkingMode\s*=\s*mirrored\s*$') {
        Write-Host "Already enabled."
    } elseif ($text -match '(?im)^\s*networkingMode\s*=') {
        Write-Host "Your .wslconfig already sets networkingMode to a different value; leaving it unchanged." -ForegroundColor Yellow
        Write-Host "The MCP servers expect mirrored networking; change it to networkingMode=mirrored if they cannot connect."
    } else {
        Copy-Item $wslConfig "$wslConfig.bak" -Force
        $newline = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
        $lines = [System.Collections.Generic.List[string]]($text -split "\r?\n")
        $sectionIndex = -1
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i].Trim() -ieq "[wsl2]") {
                $sectionIndex = $i
                break
            }
        }
        if ($sectionIndex -ge 0) {
            $lines.Insert($sectionIndex + 1, "networkingMode=mirrored")
            $newText = $lines -join $newline
        } else {
            $newText = $text.TrimEnd() + $newline + $newline + "[wsl2]" + $newline + "networkingMode=mirrored" + $newline
        }
        [System.IO.File]::WriteAllText($wslConfig, $newText)
        $configChanged = $true
        Write-Host "Added networkingMode=mirrored to .wslconfig (backup: .wslconfig.bak)."
    }
} else {
    [System.IO.File]::WriteAllText($wslConfig, "[wsl2]" + [Environment]::NewLine + "networkingMode=mirrored" + [Environment]::NewLine)
    $configChanged = $true
    Write-Host "Created .wslconfig with networkingMode=mirrored."
}

if ($configChanged) {
    $ErrorActionPreference = "Continue"
    & wsl.exe --shutdown *> $null
    $ErrorActionPreference = $previousErrorAction
}

Write-Host ""
Write-Host "Done. $DistroName is installed." -ForegroundColor Green
Write-Host "Start it any time with:  wsl -d $DistroName"
Write-Host "First run: the harnesses are installed; run one (for example 'opencode') inside the distro."

if (-not $NoLaunch) {
    Write-Host ""
    $answer = Read-Host "Start $DistroName now? [Y/n]"
    if ($answer -notmatch '^(n|no)$') {
        & wsl.exe -d $DistroName
    }
}
