{ai, ...}: {
  wsl = {
    enable = true;
    defaultUser = "nixos";
    # Copy this repo into /etc/nixos so the distro rebuilds from its own flake.
    tarball.configPath = ./.;
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    sharedModules = [ai.homeManagerModules.default];
    users.nixos = import ./home.nix;
  };

  networking.hostName = "wsl-print3d";

  nix.settings.experimental-features = ["nix-command" "flakes"];

  system.stateVersion = "26.11";
}
