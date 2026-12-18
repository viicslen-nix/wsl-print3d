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

  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    extra-substituters = [
      "https://cache.lantian.pub/lantian"
      "https://nix-community.cachix.org"
      "https://cache.nixos-cuda.org"
      "https://cache.numtide.com"
      "https://pi.cachix.org"
      "https://viicslen-nix.cachix.org"
    ];
    extra-trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "pi.cachix.org-1:lGeoGJaZ5ZDabuRzkcD5EBTNnDM4HJ1vqeOxlWk1Flk="
      "viicslen-nix.cachix.org-1:4Ts2m4uHyGKtWs9XDSesqjw3MIOQsOo1EOdxNVLRfpE="
    ];
  };

  system.stateVersion = "26.11";
}
