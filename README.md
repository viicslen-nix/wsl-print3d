# wsl-print3d

An importable NixOS-WSL rootfs with the [viicslen-nix/ai](https://github.com/viicslen-nix/ai) 3D-printing profile: build123d, Loupe, OrcaSlicer MCP and ComfyUI MCP wired into every harness the profile ships (Claude Code, Codex, opencode, pi, Copilot, Antigravity).

Each [release](https://github.com/viicslen-nix/wsl-print3d/releases) (`vX.Y.Z`) carries `wsl-print3d.wsl`, `install.cmd` and `install.ps1`; see [Releases](#releases). The image is larger than GitHub's 2 GiB asset limit, so it is published as `wsl-print3d.wsl.part00`, `.part01`, … plus `wsl-print3d.wsl.sha256`, which hashes the whole image and each part.

## Requirements

- **Windows 11 (22H2 or newer)** with **WSL 2** enabled — or Windows 10 (2004 or newer), where the image still works but WSL's mirrored networking (needed to reach the Windows-side OrcaSlicer/ComfyUI on `127.0.0.1`) is unavailable. Check with `wsl --version` in PowerShell; if WSL is missing, run `wsl --install --no-distribution` in an Administrator PowerShell, reboot, then run the installer.
- **Hardware virtualization** enabled in the BIOS/UEFI (usually on by default).
- **About 15 GB free disk space** for the download and the imported distro. Letting the installer set up ComfyUI and its models adds about 15 GB (see below).
- **Internet access** to download the rootfs from GitHub Releases. The first `nixos-rebuild` inside the distro also downloads packages from the Nix binary caches.
- **Your own AI provider accounts/API keys.** The image installs the harnesses and MCP servers; it contains no credentials. Sign in (or set your API keys) inside the distro on first use.
- Optional, only if you want the Windows-side integrations:
  - **OrcaSlicer 2.5** with its MCP plugin / Remote API enabled, for slicer control.
  - **ComfyUI** with an NVIDIA GPU, for organic 3D shapes (Hunyuan3D). The installer can install ComfyUI and download its models for you; the NixOS image itself does not run ComfyUI.

No Nix, Linux or WSL experience is needed to install it.

## Install (one-click)

In Windows PowerShell:

```powershell
curl.exe -L -o install.cmd https://github.com/viicslen-nix/wsl-print3d/releases/latest/download/install.cmd
.\install.cmd
```

Or download [`install.cmd`](https://github.com/viicslen-nix/wsl-print3d/releases/latest/download/install.cmd) and double-click it.

The installer:

1. checks that WSL is available and there is enough free disk space;
2. downloads the parts of the latest `wsl-print3d.wsl` (resuming an interrupted download), joins them and verifies the checksums;
3. imports it as a WSL 2 distro named `NixOS-Print3D` (it asks before replacing an existing one);
4. if an NVIDIA GPU is detected, offers to install the portable ComfyUI, download the Hunyuan3D 2.1 and SD 1.5 models into it, and skip that prompt with `-NoComfyUI` (use `-ComfyUI` to install without asking, or `-ComfyUIPath` to fill an existing ComfyUI folder);
5. sets `networkingMode=mirrored` in `%USERPROFILE%\.wslconfig` (a backup is kept as `.wslconfig.bak`) so the distro can reach the Windows-side OrcaSlicer and ComfyUI on `127.0.0.1`;
6. offers to start it: `wsl -d NixOS-Print3D`.

Running it again is safe: it re-downloads the latest rootfs and asks before replacing the distro. Pass `-Version 0.2.0` to install a specific release, or `-DistroName`, `-InstallDir`, `-ComfyUIPath`, `-ComfyUI`, `-NoComfyUI` or `-NoLaunch`; both `install.cmd` and `install.ps1` accept them.

### Manual install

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

Then start it with `wsl -d NixOS-Print3D`. You land as the `nixos` user, which has passwordless sudo (nixos-wsl's default). Run `passwd` if you want a password. The repo this image was built from is copied to `/etc/nixos`:

```bash
sudo nixos-rebuild switch --flake /etc/nixos#wsl-print3d
```

## Harnesses and MCP servers

Everything runs inside the distro. The MCP servers reach the two Windows-side apps through WSL's mirrored networking, so `127.0.0.1` is shared between Windows and WSL:

```ini
# %USERPROFILE%\.wslconfig
[wsl2]
networkingMode=mirrored
```

Apply it with `wsl --shutdown`. The installer does this for you.

- **OrcaSlicer** stays on Windows. Install OrcaSlicer 2.5 with the OrcaSlicer MCP build or the MCP plugin, and turn the connection on (Preferences → Remote API, or the plugin's Activate).
- **ComfyUI** is optional and stays on Windows. The installer can download the portable NVIDIA build to `%USERPROFILE%\ComfyUI_windows_portable` and fetch the models into `ComfyUI\models\checkpoints`; start it with `run_nvidia_gpu.bat` there. It listens on `127.0.0.1:8188` by default; if yours is elsewhere, change `modules.programs.ai.integrations.print3d.organic.comfyUrl` in [home.nix](./home.nix).

If the `orcaslicer` MCP backend cannot discover the Windows OrcaSlicer (it looks in the local config directory unless told otherwise), pass its own connection details through the gateway backend env in [home.nix](./home.nix):

```nix
modules.programs.ai.integrations.gateway.settings.backends.orcaslicer.env = {
  ORCA_API_URL = "http://127.0.0.1:<port>";
  ORCA_API_TOKEN = "<token>";
};
```

## Models (only for organic 3D shapes)

Nothing in this image or in CI downloads models: the rootfs ships the harnesses and MCP servers, and ComfyUI on Windows uses its own `models` folder. Functional parts made with build123d/Loupe and slicing through OrcaSlicer work without any of this.

Organic mesh generation (the `comfyui` MCP tools, Hunyuan3D) needs two kinds of model in your Windows ComfyUI:

1. **A Hunyuan3D shape checkpoint** in `ComfyUI/models/checkpoints/`: [`hunyuan_3d_v2.1.safetensors`](https://huggingface.co/Comfy-Org/Hunyuan-3D-2.1/blob/main/hunyuan_3d_v2.1.safetensors) (about 7.4 GB).
2. **A text-to-image checkpoint** (Stable Diffusion 1.5) in `ComfyUI/models/checkpoints/`, used when the agent generates a reference image before making it 3D: [`v1-5-pruned-emaonly-fp16.safetensors`](https://huggingface.co/Comfy-Org/stable-diffusion-v1-5-archive/blob/main/v1-5-pruned-emaonly-fp16.safetensors) (about 2.1 GB).

The installer downloads both into the Windows ComfyUI automatically when you accept its ComfyUI prompt (or pass `-ComfyUI`). If you install ComfyUI yourself, you can instead use **Workflow Templates → HY 3D 2.1** and accept its model download prompt, use ComfyUI Manager, or run the installer with `-ComfyUIPath <your ComfyUI folder>` to fetch the models there. Nothing is downloaded inside the NixOS image.

VRAM: Hunyuan3D 2.0 shape generation and 2mini need about 5–6 GB; Hunyuan3D 2.1 needs about 10 GB. Tencent's Hunyuan3D licence does not cover the EU, UK or South Korea.

## Releases

Versions come from [release-please](https://github.com/googleapis/release-please) and the [Conventional Commits](https://www.conventionalcommits.org/) on `main`: `fix:` bumps the patch, `feat:` the minor version, and a `!` or `BREAKING CHANGE:` the major. release-please keeps a release PR open that updates `CHANGELOG.md` and `version.txt`; merging it tags `vX.Y.Z`, CI builds that commit, uploads the image to the release and only then publishes it, so the installer's "latest" always has an image. Every other push and PR still builds the image as a workflow artifact.

## Layout

| File | What |
| --- | --- |
| `flake.nix` | Inputs (`nixpkgs`, `flake-parts`, `treefmt-nix`, `git-hooks`, `NixOS-WSL`, `omniflake`, `ai`) and the `wsl-print3d` configuration |
| `wsl.nix` | WSL host: default user `nixos`, home-manager wiring, config embedded at `/etc/nixos` |
| `home.nix` | The AI profile: print3d integration with every harness enabled |
| `dev.nix`, `treefmt.nix` | Formatting, pre-commit hooks, flake checks and the dev shell |
| `Justfile` | `just lint` and `just fmt` |
| `install.cmd`, `install.ps1` | Windows installer for non-technical users |
| `.github/workflows/` | CI: checks, secret scan, and the rootfs build/release |
| `release-please-config.json`, `.release-please-manifest.json` | Release versioning |
