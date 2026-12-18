# Formatting, pre-commit hooks, checks and the dev shell.
{self, ...}: {
  perSystem = {
    config,
    pkgs,
    system,
    ...
  }: {
    treefmt.imports = [./treefmt.nix];

    pre-commit.settings = {
      hooks = {
        # treefmt runs `statix fix`, which skips unfixable lints (repeated keys); this fails on them.
        statix-check = {
          enable = true;
          name = "statix check";
          entry = "${pkgs.statix}/bin/statix check";
          pass_filenames = false;
          files = "\\.nix$";
        };

        # gitleaks scans the tree itself, so `pass_filenames` must stay false.
        gitleaks = {
          enable = true;
          name = "gitleaks";
          # Replaces upstream's `git --pre-commit --staged` args, which need a git repo the check sandbox lacks.
          args = ["dir" "--no-banner" "--redact"];
          pass_filenames = false;
        };

        detect-private-keys.enable = true;
      };
    };

    checks =
      {
        statix = pkgs.runCommandLocal "statix-check" {} ''
          ${pkgs.lib.getExe pkgs.statix} check ${./.} && touch $out
        '';
      }
      // pkgs.lib.optionalAttrs (system == "x86_64-linux") {
        host-wsl-print3d = self.nixosConfigurations.wsl-print3d.config.system.build.toplevel;
      };

    devShells.default = pkgs.mkShell {
      packages = with pkgs; [
        git
        just
        alejandra
        deadnix
        statix
        gitleaks
      ];
      shellHook = config.pre-commit.installationScript;
    };
  };
}
