{
  description = "Matic Portal: build the Rust crates and deploy the router to Cloudflare Workers";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, flake-utils, rust-overlay }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ rust-overlay.overlays.default ];
        };

        rustToolchain = pkgs.rust-bin.stable.latest.default.override {
          extensions = [ "rust-src" "rust-analyzer" "clippy" "rustfmt" ];
          targets = [ "wasm32-unknown-unknown" ];
        };

        # The README / wrangler.toml expect worker-build 0.1.x (matching
        # worker 0.5); nixpkgs ships a much newer one, so pin it here.
        worker-build = pkgs.rustPlatform.buildRustPackage rec {
          pname = "worker-build";
          version = "0.1.2";
          src = pkgs.fetchCrate {
            inherit pname version;
            hash = "sha256-VWsUSUUSASONWmRI/eLZDDBAJGUkx1XpLLT/1Z1BMXo=";
          };
          cargoLock.lockFile = "${src}/Cargo.lock";
          nativeBuildInputs = [ pkgs.pkg-config ];
          buildInputs = [ pkgs.openssl pkgs.zstd ];
          doCheck = false;
        };
      in
      {
        packages.worker-build = worker-build;

        devShells.default = pkgs.mkShell {
          packages = [
            rustToolchain
            worker-build
            # worker-build embeds wasm-pack, which picks these up from PATH
            # instead of downloading prebuilt (non-NixOS) binaries.
            pkgs.wasm-bindgen-cli_0_2_100 # must match wasm-bindgen in crates/Cargo.lock
            pkgs.binaryen # wasm-opt
            pkgs.esbuild
            pkgs.wrangler
            pkgs.pkg-config
            pkgs.openssl
          ];
        };
      });
}
