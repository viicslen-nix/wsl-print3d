<div align="center">

# 🖨️ wsl-print3d

**An AI 3D-printing workstation for Windows, in one WSL distro.**

[![Release](https://img.shields.io/github/v/release/viicslen-nix/wsl-print3d?style=flat-square&label=release)](https://github.com/viicslen-nix/wsl-print3d/releases/latest)
[![NixOS-WSL](https://img.shields.io/badge/NixOS--WSL-unstable-5277C3?style=flat-square&logo=nixos&logoColor=white)](https://github.com/nix-community/NixOS-WSL)
[![Windows](https://img.shields.io/badge/Windows_11-WSL_2-0078D4?style=flat-square)](https://learn.microsoft.com/windows/wsl/)
[![Build](https://img.shields.io/github/actions/workflow/status/viicslen-nix/wsl-print3d/build.yml?style=flat-square&label=build)](https://github.com/viicslen-nix/wsl-print3d/actions/workflows/build.yml)
[![Checks](https://img.shields.io/github/actions/workflow/status/viicslen-nix/wsl-print3d/checks.yml?style=flat-square&label=checks)](https://github.com/viicslen-nix/wsl-print3d/actions/workflows/checks.yml)

</div>

An importable NixOS-WSL image with the
[viicslen-nix/ai](https://github.com/viicslen-nix/ai) 3D-printing profile:
**build123d**, **Loupe**, **OrcaSlicer** and **ComfyUI** MCP servers wired
into every harness the profile ships — Claude Code, Codex, opencode, pi,
Copilot and Antigravity.

> [!NOTE]
> No Nix, Linux or WSL experience is needed. Run the installer, sign in to
> your AI provider, and ask for a part.

## Install

In Windows PowerShell:

```powershell
curl.exe -L -o install.cmd https://github.com/viicslen-nix/wsl-print3d/releases/latest/download/install.cmd
.\install.cmd
```

Or download [`install.cmd`](https://github.com/viicslen-nix/wsl-print3d/releases/latest/download/install.cmd)
and double-click it. The installer:

1. checks that WSL is available and there is enough free disk space;
2. downloads the latest image (resuming an interrupted download) and verifies
   its checksums;
3. imports it as a WSL 2 distro named `NixOS-Print3D`, asking before it
   replaces an existing one;
4. if an NVIDIA GPU is found, offers to install the portable ComfyUI and its
   models (see [Models](#models));
5. sets `networkingMode=mirrored` in `%USERPROFILE%\.wslconfig`, keeping a
   `.wslconfig.bak`, so the distro reaches the Windows apps on `127.0.0.1`;
6. offers to start it: `wsl -d NixOS-Print3D`.

Running it again is safe: it fetches the latest image and asks before
replacing the distro.

| Option | Does |
| --- | --- |
| `-Version 0.2.0` | Install a specific [release](https://github.com/viicslen-nix/wsl-print3d/releases) instead of the latest |
| `-DistroName`, `-InstallDir` | Name and location of the distro |
| `-ComfyUI` / `-NoComfyUI` | Set up ComfyUI without asking, or skip it |
| `-ComfyUIPath <dir>` | Download the models into an existing ComfyUI |
| `-NoLaunch` | Don't offer to start the distro at the end |

Both `install.cmd` and `install.ps1` accept them.

<details>
<summary><b>Manual install</b></summary>

The image is larger than GitHub's 2 GiB asset limit, so each release carries
it as `wsl-print3d.wsl.part00`, `.part01`, … plus `wsl-print3d.wsl.sha256`,
which hashes the whole image and each part.

```powershell
# Download every part listed in wsl-print3d.wsl.sha256, then join them
$base = "https://github.com/viicslen-nix/wsl-print3d/releases/latest/download"
curl.exe -L -o wsl-print3d.wsl.part00 "$base/wsl-print3d.wsl.part00"
curl.exe -L -o wsl-print3d.wsl.part01 "$base/wsl-print3d.wsl.part01"
cmd /c copy /b wsl-print3d.wsl.part00+wsl-print3d.wsl.part01 wsl-print3d.wsl

# Import as a new distro (older WSL) …
wsl --import NixOS-Print3D "$env:USERPROFILE\WSL\NixOS-Print3D" wsl-print3d.wsl --version 2

# … or, on WSL 2.4.4+, install it directly (double-click works too)
wsl --install --from-file wsl-print3d.wsl --name NixOS-Print3D
```

</details>

### First start

`wsl -d NixOS-Print3D` lands you as `nixos`, with passwordless sudo
(NixOS-WSL's default); run `passwd` to set one. The repo the image was built
from is copied to `/etc/nixos`, so you can change and rebuild it in place:

```bash
sudo nixos-rebuild switch --flake /etc/nixos#wsl-print3d
```

## Requirements

| | |
| --- | --- |
| **Windows** | Windows 11 22H2+ with WSL 2. Windows 10 2004+ works, but lacks the mirrored networking that reaches the Windows apps |
| **Virtualization** | Enabled in the BIOS/UEFI (usually on by default) |
| **Disk** | About 15 GB for the image and the distro, plus about 15 GB for ComfyUI and its models |
| **Internet** | To download the image; the first `nixos-rebuild` also pulls from the Nix binary caches |
| **AI accounts** | Your own provider sign-in or API keys. The image ships no credentials |
| **Optional** | OrcaSlicer 2.5 for slicing; ComfyUI and an NVIDIA GPU for organic shapes |

> [!TIP]
> Missing WSL? Run `wsl --install --no-distribution` in an Administrator
> PowerShell, reboot, then run the installer. `wsl --version` shows what you
> have.

## How it fits together

Everything AI runs inside the distro. The two apps with a GUI stay on
Windows, and the MCP servers reach them over `127.0.0.1`, which WSL's mirrored
networking shares between the two.

| Tool | Runs on | Used for |
| --- | --- | --- |
| **build123d** + **Loupe** | WSL | Functional CAD parts, and printability checks (walls, overhangs) |
| **OrcaSlicer** | Windows | Slicing, driven through its MCP build or plugin (Preferences → Remote API, or the plugin's Activate) |
| **ComfyUI** | Windows, optional | Organic meshes with Hunyuan3D, on `127.0.0.1:8188` |

The installer turns mirrored networking on; by hand it is this, applied with
`wsl --shutdown`:

```ini
# %USERPROFILE%\.wslconfig
[wsl2]
networkingMode=mirrored
```

<details>
<summary><b>ComfyUI elsewhere, or OrcaSlicer not found</b></summary>

A ComfyUI on another address goes in
`modules.programs.ai.integrations.print3d.organic.comfyUrl` in
[`home.nix`](./home.nix).

If the `orcaslicer` MCP backend cannot discover the Windows OrcaSlicer (it
looks in the local config directory unless told otherwise), give it the
connection through the gateway backend env in [`home.nix`](./home.nix):

```nix
modules.programs.ai.integrations.gateway.settings.backends.orcaslicer.env = {
  ORCA_API_URL = "http://127.0.0.1:<port>";
  ORCA_API_TOKEN = "<token>";
};
```

</details>

## Models

Only organic shapes need models. Functional parts with build123d and Loupe,
and slicing with OrcaSlicer, work without any. Nothing inside the image
downloads them: they live in your Windows ComfyUI.

| Model | Goes in | Size |
| --- | --- | --- |
| [`hunyuan_3d_v2.1.safetensors`](https://huggingface.co/Comfy-Org/Hunyuan-3D-2.1/blob/main/hunyuan_3d_v2.1.safetensors) — Hunyuan3D shape | `ComfyUI/models/checkpoints/` | ~7.4 GB |
| [`v1-5-pruned-emaonly-fp16.safetensors`](https://huggingface.co/Comfy-Org/stable-diffusion-v1-5-archive/blob/main/v1-5-pruned-emaonly-fp16.safetensors) — SD 1.5, for the reference image | `ComfyUI/models/checkpoints/` | ~2.1 GB |

The installer downloads both when you accept its ComfyUI prompt (or pass
`-ComfyUI`); `-ComfyUIPath <dir>` fills a ComfyUI you installed yourself. In
ComfyUI itself, **Workflow Templates → HY 3D 2.1** or ComfyUI Manager offer
the same download.

> [!IMPORTANT]
> Hunyuan3D 2.0 and 2mini need about 5–6 GB of VRAM, 2.1 about 10 GB.
> Tencent's licence does not cover the EU, the UK or South Korea.

## Releases

Versions come from [release-please](https://github.com/googleapis/release-please)
and the [Conventional Commits](https://www.conventionalcommits.org/) on
`main`: `fix:` bumps the patch, `feat:` the minor, and `!` or
`BREAKING CHANGE:` the major. release-please keeps a release PR open that
updates [`CHANGELOG.md`](CHANGELOG.md). Merging it tags `vX.Y.Z`; CI builds
that commit, uploads the image to the draft release, and only then publishes
it, so the installer's latest release always has an image. Pushes and PRs
that touch the Nix code only check that the system builds; run the **build**
workflow by hand to get an image as a workflow artifact.

## Layout

| File | What |
| --- | --- |
| `flake.nix` | Inputs (`nixpkgs`, `flake-parts`, `treefmt-nix`, `git-hooks`, `NixOS-WSL`, `omniflake`, `ai`) and the `wsl-print3d` configuration |
| `wsl.nix` | The WSL host: default user `nixos`, Home Manager wiring, config embedded at `/etc/nixos` |
| `home.nix` | The AI profile: the print3d integration with every harness enabled |
| `dev.nix`, `treefmt.nix` | Formatting, pre-commit hooks, flake checks and the dev shell |
| `Justfile` | `just lint` and `just fmt` |
| `install.cmd`, `install.ps1` | The Windows installer |
| `.github/workflows/` | CI: checks, secret scan, and the image build and release |
| `release-please-config.json`, `.release-please-manifest.json` | Release versioning |
