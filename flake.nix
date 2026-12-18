{
  description = "Importable NixOS-WSL rootfs with the AI 3D-printing profile";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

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

  outputs = {
    nixpkgs,
    nixos-wsl,
    omniflake,
    ai,
    ...
  }: let
    home-manager = omniflake.flakes.home-manager;
  in {
    nixosConfigurations.wsl-print3d = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = {inherit ai;};
      modules = [
        nixos-wsl.nixosModules.default
        home-manager.nixosModules.home-manager
        ./wsl.nix
      ];
    };
  };
}
