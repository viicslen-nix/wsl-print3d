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
