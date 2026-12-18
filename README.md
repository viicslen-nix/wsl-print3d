# wsl-print3d

An importable NixOS-WSL rootfs with the [viicslen-nix/ai](https://github.com/viicslen-nix/ai) 3D-printing profile: build123d, Loupe, OrcaSlicer MCP and ComfyUI MCP wired into every harness the profile ships (Claude Code, Codex, opencode, pi, Copilot, Antigravity).

CI builds `wsl-print3d.wsl` on every push to `main` and attaches it to the [latest release](https://github.com/viicslen-nix/wsl-print3d/releases/latest).

## Import into WSL

On Windows, with WSL 2 installed:

```powershell
# Download the latest rootfs
curl.exe -L -o wsl-print3d.wsl https://github.com/viicslen-nix/wsl-print3d/releases/latest/download/wsl-print3d.wsl

# Import as a new distro (older WSL) …
wsl --import NixOS-Print3D "$env:USERPROFILE\NixOS-Print3D" wsl-print3d.wsl --version 2

# … or, on WSL 2.4.4+, install it directly (double-click works too)
wsl --install --from-file wsl-print3d.wsl --name NixOS-Print3D
```

Then start it:

```powershell
wsl -d NixOS-Print3D
```

You land as the `nixos` user, which has passwordless sudo (nixos-wsl's default). Run `passwd` if you want a password. The repo this image was built from is copied to `/etc/nixos`:

```bash
sudo nixos-rebuild switch --flake /etc/nixos#wsl-print3d
```

## Harnesses and MCP servers

Everything runs inside the distro. The MCP servers reach the two Windows-side apps through WSL's mirrored networking, so `127.0.0.1` is shared between Windows and WSL.

Enable mirrored networking in `%USERPROFILE%\.wslconfig`:

```ini
[wsl2]
networkingMode=mirrored
```

Then restart WSL with `wsl --shutdown`.

- **OrcaSlicer** stays on Windows. Install OrcaSlicer 2.5 with the OrcaSlicer MCP build or the MCP plugin, and turn the connection on (Preferences → Remote API, or the plugin's Activate).
- **ComfyUI** is optional and stays on Windows too. It listens on `127.0.0.1:8188` by default; if yours is elsewhere, change `modules.programs.ai.integrations.print3d.organic.comfyUrl` in [home.nix](./home.nix). Remember to put a Hunyuan3D and a text-to-image checkpoint into its `models` directory first.

If the `orcaslicer` MCP backend cannot discover the Windows OrcaSlicer (it looks in the local config directory unless told otherwise), pass its own connection details through the gateway backend env in [home.nix](./home.nix):

```nix
modules.programs.ai.integrations.gateway.settings.backends.orcaslicer.env = {
  ORCA_API_URL = "http://127.0.0.1:<port>";
  ORCA_API_TOKEN = "<token>";
};
```

## Layout

| File | What |
| --- | --- |
| `flake.nix` | Inputs (`nixpkgs`, `flake-parts`, `treefmt-nix`, `git-hooks`, `NixOS-WSL`, `omniflake`, `ai`) and the `wsl-print3d` configuration |
| `wsl.nix` | WSL host: default user `nixos`, home-manager wiring, config embedded at `/etc/nixos` |
| `home.nix` | The AI profile: print3d integration with every harness enabled |
| `dev.nix`, `treefmt.nix` | Formatting, pre-commit hooks, flake checks and the dev shell |
| `Justfile` | `just lint` and `just fmt` |
| `.github/workflows/` | CI: checks, secret scan, and the rootfs build/publish |
