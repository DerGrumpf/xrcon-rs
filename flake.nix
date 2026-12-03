{
  description = "xrcon: DarkPlaces rcon protocol in Rust";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Intel Mac only: unstable no longer supports x86_64-darwin
    nixpkgs-x86_64-darwin.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    # Intel Mac only: 26.05 ships rustc 1.95, xrcon needs 1.97
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs-x86_64-darwin";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-x86_64-darwin,
      rust-overlay,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      intelMacPkgs =
        let
          pkgs = nixpkgs-x86_64-darwin.legacyPackages.x86_64-darwin;
          rustBin = rust-overlay.lib.mkRustBin { } pkgs;
          toolchain = rustBin.stable."1.97.0".default.override {
            extensions = [
              "rust-src"
              "rust-analyzer"
            ];
          };
          rustPlatform = pkgs.makeRustPlatform {
            cargo = toolchain;
            rustc = toolchain;
          };
        in
        pkgs
        // {
          cargo = toolchain;
          rustc = toolchain;
          rustfmt = toolchain;
          clippy = toolchain;
          rust-analyzer = toolchain;
          rustPlatform = rustPlatform // {
            rustLibSrc = "${toolchain}/lib/rustlib/src/rust/library";
          };
        };

      pkgsFor =
        system: if system == "x86_64-darwin" then intelMacPkgs else nixpkgs.legacyPackages.${system};
      forAll = f: nixpkgs.lib.genAttrs systems (system: f (pkgsFor system));
    in
    {
      packages = forAll (pkgs: rec {
        default = xrcon;
        xrcon = pkgs.callPackage ./nix/package.nix { inherit (pkgs) rustPlatform; };
      });

      checks = forAll (pkgs: {
        build = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      });

      devShells = forAll (pkgs: {
        default = import ./nix/devshell.nix { inherit pkgs; };
      });
    };
}
