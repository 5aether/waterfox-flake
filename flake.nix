{
  description = "Waterfox (upstream binary) for NixOS, with a programs.waterfox module";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: {
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.waterfox;
        waterfox = pkgs.callPackage ./packages/waterfox/package.nix { };
        waterfox-unwrapped = pkgs.callPackage ./packages/waterfox/unwrapped.nix { };
      });

      overlays.default = final: _prev: {
        waterfox = final.callPackage ./packages/waterfox/package.nix { };
        waterfox-unwrapped = final.callPackage ./packages/waterfox/unwrapped.nix { };
      };

      nixosModules = {
        waterfox = ./modules/waterfox.nix;
        default = self.nixosModules.waterfox;
      };
    };
}
