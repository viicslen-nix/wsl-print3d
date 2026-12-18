# wsl-print3d

An importable NixOS-WSL rootfs with the [viicslen-nix/ai](https://github.com/viicslen-nix/ai) 3D-printing profile: build123d, Loupe, OrcaSlicer MCP and ComfyUI MCP wired into every harness the profile ships (Claude Code, Codex, opencode, pi, Copilot, Antigravity).

CI builds `wsl-print3d.wsl` on every push to `main` and attaches it to the [latest release](https://github.com/viicslen-nix/wsl-print3d/releases/latest), together with `install.cmd` and `install.ps1`.

## Requirements

- **Windows 11 (22H2 or newer)** with **WSL 2** enabled — or Windows 10 (2004 or newer), where the image still works but WSL's mirrored networking (needed to reach the Windows-side OrcaSlicer/ComfyUI on `127.0.0.1`) is unavailable. Check with `wsl --version` in PowerShell; if WSL is missing, run `wsl --install --no-distribution` in an Administrator PowerShell, reboot, then run the installer.
- **Hardware virtualization** enabled in the BIOS/UEFI (usually on by default).
- **About 15 GB free disk space** for the download and the imported distro. Models are extra (several GB each, see below).
- **Internet access** to download the rootfs from GitHub Releases. The first `nixos-rebuild` inside the distro also downloads packages from the Nix binary caches.
- **Your own AI provider accounts/API keys.** The image installs the harnesses and MCP servers; it contains no credentials. Sign in (or set your API keys) inside the distro on first use.
- Optional, only if you want the Windows-side integrations:
  - **OrcaSlicer 2.5** with its MCP plugin / Remote API enabled, for slicer control.
  - **ComfyUI** with an NVIDIA GPU and its model files, for organic 3D shapes (Hunyuan3D). ComfyUI is not installed by this image.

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
2. downloads the latest `wsl-print3d.wsl` and its SHA-256, and verifies the checksum;
3. imports it as a WSL 2 distro named `NixOS-Print3D` (it asks before replacing an existing one);
4. sets `networkingMode=mirrored` in `%USERPROFILE%\.wslconfig` (a backup is kept as `.wslconfig.bak`) so the distro can reach the Windows-side OrcaSlicer and ComfyUI on `127.0.0.1`;
5. offers to start it: `wsl -d NixOS-Print3D`.

Running it again is safe: it re-downloads the latest rootfs and asks before replacing the distro. Pass `-DistroName`, `-InstallDir` or `-NoLaunch` when running `install.ps1` directly.

### Manual install

```powershell
# Download the latest rootfs
curl.exe -L -o wsl-print3d.wsl https://github.com/viicslen-nix/wsl-print3d/releases/latest/download/wsl-print3d.wsl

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
- **ComfyUI** is optional and stays on Windows. It listens on `127.0.0.1:8188` by default; if yours is elsewhere, change `modules.programs.ai.integrations.print3d.organic.comfyUrl` in [home.nix](./home.nix).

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

1. **A Hunyuan3D shape checkpoint** in `ComfyUI/models/checkpoints/`. For Hunyuan3D 2.1 that is the single file [`hunyuan_3d_v2.1.safetensors`](https://huggingface.co/Comfy-Org/hunyuan3D_2.1_repackaged/blob/main/hunyuan_3d_v2.1.safetensors) (about 7.4 GB). Hunyuan3D 2.0 works too (for example `hunyuan3d-dit-v2-mv.safetensors`); use the model files the workflow asks for.
2. **A text-to-image checkpoint** (Stable Diffusion 1.5 or SDXL) in `ComfyUI/models/checkpoints/`, used when the agent generates a reference image before making it 3D.

The easiest way to get them is inside ComfyUI on Windows: open **Workflow Templates → HY 3D 2.1** (or **HY 3D 2.0**), and accept the model download prompt, or install them with ComfyUI Manager. You can also download them from Hugging Face by hand into `ComfyUI/models/checkpoints/`. The MCP server does not download models onto the Windows machine for you.

VRAM: Hunyuan3D 2.0 shape generation and 2mini need about 5–6 GB; Hunyuan3D 2.1 needs about 10 GB. Tencent's Hunyuan3D licence does not cover the EU, UK or South Korea.

## Layout

| File | What |
| --- | --- |
| `flake.nix` | Inputs (`nixpkgs`, `flake-parts`, `treefmt-nix`, `git-hooks`, `NixOS-WSL`, `omniflake`, `ai`) and the `wsl-print3d` configuration |
| `wsl.nix` | WSL host: default user `nixos`, home-manager wiring, config embedded at `/etc/nixos` |
| `home.nix` | The AI profile: print3d integration with every harness enabled |
| `dev.nix`, `treefmt.nix` | Formatting, pre-commit hooks, flake checks and the dev shell |
| `Justfile` | `just lint` and `just fmt` |
| `install.cmd`, `install.ps1` | Windows installer for non-technical users |
| `.github/workflows/` | CI: checks, secret scan, and the rootfs build/publish |
