# ⚙️ GitHub workflows

| Workflow | Runs on | Does |
| --- | --- | --- |
| [**Checks**](checks.yml) | push to `main`, PRs, manual — not for docs or installer-only changes | Format, lint and evaluate the WSL system — the primary gate |
| [**Secret scan**](gitleaks.yml) | push to `main`, PRs, manual | gitleaks over the working tree |
| [**build**](build.yml) | push to `main` and PRs that touch `*.nix`, `flake.lock` or CI; manual | Builds the system to prove it builds; a manual run also uploads the WSL image as an artifact |
| [**release**](release.yml) | push to `main` | Runs release-please; when its release PR merges, builds `wsl-print3d.wsl`, uploads it to the `vX.Y.Z` draft release in parts under GitHub's 2 GiB asset limit, then publishes it |

Superseded Checks, Secret scan and build runs on the same ref are cancelled.
release never is, so a release cannot be left in draft.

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
composite action behind every Nix job: it installs Nix with flakes and
`accept-flake-config`, which lets the flake's `nixConfig` add the extra binary
caches (`nix-community`, `viicslen-nix`, `numtide`, `pi`, `lantian`,
`nixos-cuda`), and caches `~/.cache/nix` (the fetched flake inputs) keyed on
`flake.lock`.

- **`free-disk-space: 'true'`** deletes the runner's preinstalled toolchains
  first. It skips removing apt packages and docker images, which take minutes
  and are not needed for the room.
- **`nix-store-cache: 'true'`** restores the Nix store through
  `nix-community/cache-nix-action`, keyed on the flake files, so builds skip
  compiling and re-fetching the closure. Only `main` saves it: a PR's 2+ GB
  cache would evict `main`'s under the 10 GB repo limit, and PRs restore
  `main`'s anyway. Old store caches are purged after a save. The job needs
  `actions: write`.
