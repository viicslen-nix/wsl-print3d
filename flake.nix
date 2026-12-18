{
  description = "Importable NixOS-WSL rootfs with the AI 3D-printing profile";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # home-manager comes from omniflake's index, matching the ai flake's pin.
    omniflake = {
      url = "github:fzakaria/omniflake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ai = {
      url = "github:viicslen-nix/ai";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.omniflake.follows = "omniflake";
    };
  };

  nixConfig = {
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

  outputs = inputs @ {flake-parts, ...}: let
    home-manager = inputs.omniflake.flakes.home-manager;
  in
    flake-parts.lib.mkFlake {inherit inputs;} {
      systems = ["x86_64-linux"];

      imports = [
        inputs.treefmt-nix.flakeModule
        inputs.git-hooks.flakeModule
        ./dev.nix
      ];

      flake.nixosConfigurations.wsl-print3d = inputs.nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {inherit (inputs) ai;};
        modules = [
          inputs.nixos-wsl.nixosModules.default
          home-manager.nixosModules.home-manager
          ./wsl.nix
        ];
      };
    };
}
