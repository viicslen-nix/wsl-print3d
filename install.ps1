#Requires -Version 5.1
<#
.SYNOPSIS
    Downloads and imports the wsl-print3d NixOS-WSL distribution.

.DESCRIPTION
    Downloads the latest (or -Version) wsl-print3d.wsl release, verifies its SHA-256, imports it
    as a WSL 2 distribution (default name: NixOS-Print3D), enables WSL mirrored
    networking (needed for the Windows-side OrcaSlicer and ComfyUI MCP servers),
    optionally installs ComfyUI and its Hunyuan3D/SD models on Windows, and
    optionally starts the distribution.
#>
[CmdletBinding()]
param(
    [string]$DistroName = "NixOS-Print3D",
    [string]$InstallDir = "",
    [string]$ComfyUIPath = "",
    [string]$Version = "",
    [switch]$ComfyUI,
    [switch]$NoComfyUI,
    [switch]$NoLaunch
)

$ErrorActionPreference = "Stop"

$Repo = "viicslen-nix/wsl-print3d"
$ReleaseUrl = if ($Version) {
    "https://github.com/$Repo/releases/download/v$($Version.TrimStart('v'))"
} else {
    "https://github.com/$Repo/releases/latest/download"
}
$ShaUrl = "$ReleaseUrl/wsl-print3d.wsl.sha256"

if (-not $InstallDir) {
    $InstallDir = Join-Path (Join-Path $env:USERPROFILE "WSL") $DistroName
}
$workDir = Join-Path ([System.IO.Path]::GetTempPath()) "wsl-print3d-install"

function Write-Step($Message) {
    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Fail($Message) {
    Write-Host ""
    Write-Host "ERROR: $Message" -ForegroundColor Red
    exit 1
}

function Download-File($Url, $Destination) {
    if (Test-Path $Destination) {
        Write-Host "  already present: $(Split-Path $Destination -Leaf)"
        return
    }
    $parent = Split-Path $Destination -Parent
    if ($parent) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    $part = "$Destination.part"
    if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
        $hadPart = Test-Path $part
        & curl.exe -L --fail --retry 3 -C - --progress-bar -o $part $Url
        if ($LASTEXITCODE -ne 0 -and $hadPart) {
            Remove-Item $part -Force -ErrorAction SilentlyContinue
            & curl.exe -L --fail --retry 3 --progress-bar -o $part $Url
        }
        if ($LASTEXITCODE -ne 0) {
            throw "Downloading $Url failed."
        }
    } else {
        Invoke-WebRequest -Uri $Url -OutFile $part -UseBasicParsing
    }
    if (-not (Test-Path $part) -or (Get-Item $part).Length -eq 0) {
        throw "Downloading $Url failed."
    }
    Move-Item -Path $part -Destination $Destination -Force
}

function Get-ComfyUIPath([string]$Path) {
    $candidates = @()
    if ($Path) {
        $candidates += $Path
    }
    $candidates += @(
        (Join-Path $env:USERPROFILE "ComfyUI_windows_portable\ComfyUI"),
        (Join-Path $env:USERPROFILE "ComfyUI"),
        "C:\ComfyUI_windows_portable\ComfyUI",
        "C:\ComfyUI"
    )
    foreach ($candidate in $candidates) {
        if (Test-Path (Join-Path $candidate "main.py")) {
            return (Resolve-Path $candidate).Path.TrimEnd('\')
        }
        if (Test-Path (Join-Path $candidate "ComfyUI\main.py")) {
            return (Resolve-Path (Join-Path $candidate "ComfyUI")).Path.TrimEnd('\')
        }
    }
    return $null
}

function Install-ComfyPortable {
    $root = Join-Path $env:USERPROFILE "ComfyUI_windows_portable"
    $drive = (Get-Item $env:USERPROFILE).PSDrive
    if ($drive -and $drive.Free -lt 30GB) {
        throw ("Not enough free space on {0} for ComfyUI and its models: need at least 30 GB, found {1:N1} GB." -f $drive.Name, ($drive.Free / 1GB))
    }
    Write-Step "Installing ComfyUI (portable NVIDIA build) to $root"
    $archive = Join-Path $workDir "ComfyUI_windows_portable_nvidia.7z"
    Download-File "https://github.com/Comfy-Org/ComfyUI/releases/latest/download/ComfyUI_windows_portable_nvidia.7z" $archive
    $tar = Get-Command tar.exe -ErrorAction SilentlyContinue
    $sevenZip = Get-Command 7z.exe -ErrorAction SilentlyContinue
    if ($tar) {
        & $tar.Source -xf $archive -C $env:USERPROFILE
    } elseif ($sevenZip) {
        & $sevenZip.Source x $archive "-o$env:USERPROFILE" -y
    } else {
        throw "Neither tar.exe nor 7z.exe was found to extract $archive."
    }
    if ($LASTEXITCODE -ne 0) {
        throw "Extracting $archive failed."
    }
    $comfyDir = Join-Path $root "ComfyUI"
    if (-not (Test-Path (Join-Path $comfyDir "main.py"))) {
        throw "ComfyUI extraction did not create $comfyDir\main.py."
    }
    Remove-Item $archive -Force -ErrorAction SilentlyContinue
    return $comfyDir
}

function Install-ComfyModels([string]$ComfyDir) {
    Write-Step "Downloading models into $ComfyDir\models\checkpoints"
    $models = Join-Path $ComfyDir "models\checkpoints"
    New-Item -ItemType Directory -Force -Path $models | Out-Null
    Download-File "https://huggingface.co/Comfy-Org/Hunyuan-3D-2.1/resolve/main/hunyuan_3d_v2.1.safetensors" (Join-Path $models "hunyuan_3d_v2.1.safetensors")
    Download-File "https://huggingface.co/Comfy-Org/stable-diffusion-v1-5-archive/resolve/main/v1-5-pruned-emaonly-fp16.safetensors" (Join-Path $models "v1-5-pruned-emaonly-fp16.safetensors")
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

# Optional Windows-side ComfyUI + models for organic 3D shapes.
if (-not $NoComfyUI) {
    $comfyDir = Get-ComfyUIPath $ComfyUIPath
    if ($ComfyUIPath -and -not $comfyDir) {
        Fail "No ComfyUI main.py found under $ComfyUIPath."
    }
    try {
        if ($comfyDir) {
            Write-Step "ComfyUI found at $comfyDir"
            $wantComfy = [bool]$ComfyUI
            if (-not $wantComfy) {
                $answer = Read-Host "Download the Hunyuan3D 2.1 and SD 1.5 models into it? (about 10 GB) [y/N]"
                $wantComfy = $answer -match '^(y|yes)$'
            }
            if ($wantComfy) {
                Install-ComfyModels $comfyDir
            }
        } elseif ($ComfyUI -or (Get-Command nvidia-smi -ErrorAction SilentlyContinue)) {
            $wantComfy = [bool]$ComfyUI
            if (-not $wantComfy) {
                $answer = Read-Host "Install ComfyUI and its models for organic 3D shapes? (NVIDIA GPU, about 12 GB download) [Y/n]"
                $wantComfy = $answer -notmatch '^(n|no)$'
            }
            if ($wantComfy) {
                $comfyDir = Install-ComfyPortable
                Install-ComfyModels $comfyDir
            }
        } else {
            Write-Host ""
            Write-Host "NVIDIA GPU not found; skipping optional ComfyUI setup. Re-run with -ComfyUI to install it anyway." -ForegroundColor Yellow
        }
    } catch {
        Fail $_.Exception.Message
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

New-Item -ItemType Directory -Force -Path $workDir | Out-Null
$rootfs = Join-Path $workDir "wsl-print3d.wsl"
$shaFile = Join-Path $workDir "wsl-print3d.wsl.sha256"

Write-Step "Downloading the latest rootfs (this can take a few minutes)"
if (Test-Path $rootfs) {
    Remove-Item $rootfs -Force
}
try {
    Invoke-WebRequest -Uri $ShaUrl -OutFile $shaFile -UseBasicParsing
} catch {
    Fail "Downloading $ShaUrl failed."
}

# The first line hashes the whole image; the rest hash the parts it is split into.
$hashes = [ordered]@{}
foreach ($line in Get-Content $shaFile) {
    $fields = $line.Trim() -split "\s+\*?", 2
    if ($fields.Count -eq 2) {
        $hashes[$fields[1]] = $fields[0].ToLowerInvariant()
    }
}
$expected = $hashes["wsl-print3d.wsl"]
$parts = @($hashes.Keys | Where-Object { $_ -match '^wsl-print3d\.wsl\.part\d+$' })
if (-not $expected -or $parts.Count -eq 0) {
    Fail "The release checksum file is malformed. Try again later."
}

try {
    foreach ($name in $parts) {
        $path = Join-Path $workDir $name
        # Keep a part left by an interrupted run only if it matches this release.
        if ((Test-Path $path) -and (Get-FileHash -Path $path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $hashes[$name]) {
            Remove-Item $path -Force
        }
        Download-File "$ReleaseUrl/$name" $path
        if ((Get-FileHash -Path $path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $hashes[$name]) {
            Remove-Item $path -Force
            throw "SHA-256 mismatch on ${name}: the download is corrupted. Run the installer again."
        }
    }
} catch {
    Fail $_.Exception.Message
}

Write-Step "Verifying the download"
$out = [System.IO.File]::Create($rootfs)
try {
    foreach ($name in $parts) {
        $in = [System.IO.File]::OpenRead((Join-Path $workDir $name))
        try {
            $in.CopyTo($out)
        } finally {
            $in.Dispose()
        }
    }
} finally {
    $out.Dispose()
}
$actual = (Get-FileHash -Path $rootfs -Algorithm SHA256).Hash
if ($actual.ToLowerInvariant() -ne $expected) {
    Remove-Item $rootfs -Force -ErrorAction SilentlyContinue
    foreach ($name in $parts) {
        Remove-Item (Join-Path $workDir $name) -Force -ErrorAction SilentlyContinue
    }
    Fail "SHA-256 mismatch: the download is corrupted. Run the installer again."
}
foreach ($name in $parts) {
    Remove-Item (Join-Path $workDir $name) -Force -ErrorAction SilentlyContinue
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
