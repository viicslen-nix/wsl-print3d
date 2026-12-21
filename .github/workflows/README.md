# ⚙️ GitHub workflows

| Workflow | Runs on | Does |
| --- | --- | --- |
| [**Checks**](checks.yml) | push to `main`, PRs, manual | Format, lint and evaluate the WSL system — the primary gate |
| [**Secret scan**](gitleaks.yml) | push to `main`, PRs, manual | gitleaks over the working tree |
| [**build**](build.yml) | push to `main`, PRs, manual | Runs release-please, builds `wsl-print3d.wsl`, and when a release PR merges uploads it, split into parts under GitHub's 2 GiB asset limit, to the new `vX.Y.Z` draft release and publishes it |

## Checks

Runs the flake's own `checks` outputs, so CI and a local `nix flake check` agree.

- **`format-and-lint`** builds `checks.x86_64-linux.{treefmt,pre-commit,statix}`:
  treefmt (deadnix, statix, alejandra, shfmt) must leave the tree unchanged,
  and the gitleaks, detect-private-keys and `statix check` pre-commit hooks
  must pass. Fast.
- **`eval-wsl`** evaluates the WSL toplevel to a derivation without building
  it.

## Shared setup

[`.github/actions/setup-nix-build`](../actions/setup-nix-build) is the
composite action behind the build jobs: it installs Nix with flakes and
`accept-flake-config`, which lets the flake's `nixConfig` add the extra binary
caches (`nix-community`, `viicslen-nix`, `numtide`, `pi`, `lantian`,
`nixos-cuda`), and restores `~/.cache/nix` (the fetched flake inputs) keyed on
`flake.lock`. `build.yml` saves that cache on `main`. Pass
`free-disk-space: 'true'` to delete the runner's preinstalled toolchains first;
only `build.yml` does.

`build.yml` also restores and saves the Nix store through
`nix-community/cache-nix-action`, keyed on the flake files. That keeps the
rootfs closure (and anything locally built for it) across runs, so repeated
builds skip compiling and re-fetching them; old store caches are purged after a
successful save to stay under GitHub's cache limit.
