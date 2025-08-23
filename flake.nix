# Serene programming language
# Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.
{
  description = "Serene programming language";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    systems.url = "github:nix-systems/default";
    flake-parts.url = "github:hercules-ci/flake-parts";
    treefmt-nix.url = "github:numtide/treefmt-nix";
    pre-commit-hooks.url = "github:cachix/git-hooks.nix";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;

      imports = [
        inputs.treefmt-nix.flakeModule
      ];

      perSystem = { lib, config, pkgs, self', system, ... }:
        let
          version = "1.0.0";
          docs = pkgs.callPackage ./docs/default.nix { inherit version; };
          clang-unwrapped = pkgs.llvmPackages_latest.clang-unwrapped.overrideAttrs (drv: {
            cmakeFlags = drv.cmakeFlags ++ [
              (lib.cmakeFeature "LLVM_TARGETS_TO_BUILD" "X86;WebAssembly")
            ];
          });

          bintools-unwrapped = pkgs.llvmPackages_latest.bintools-unwrapped.overrideAttrs (drv: {
            cmakeFlags = (drv.cmakeFlags or [ ]) ++ [ (lib.cmakeFeature "LLVM_TARGETS_TO_BUILD" "X86;WebAssembly") ];
          });

          libllvm = pkgs.llvmPackages_latest.libllvm.overrideAttrs (drv: {
            cmakeFlags = (drv.cmakeFlags or [ ]) ++ [ (lib.cmakeFeature "LLVM_TARGETS_TO_BUILD" "X86;WebAssembly") ];
          });

          compiler-rt-no-libc = pkgs.llvmPackages_latest.compiler-rt-no-libc.overrideAttrs (drv: {
            cmakeFlags = (drv.cmakeFlags or [ ]) ++ [ (lib.cmakeFeature "LLVM_TARGETS_TO_BUILD" "X86;WebAssembly") ];
          });

          pkgs' = import inputs.nixpkgs {
            inherit system;
            overlays = [
              (final: prev: {
                llvmPackages_latest = prev.llvmPackages_latest // {
                  inherit clang-unwrapped bintools-unwrapped libllvm compiler-rt-no-libc;
                };

              })
            ];
          };
          stage0 = pkgs'.callPackage ./stage0 {
            inherit version;
          };

          pre-commit-check = inputs.pre-commit-hooks.lib.${system}.run {
            src = ./.;
            # If your hooks are intrusive, avoid running on each commit with a default_states like this:
            # default_stages = ["manual" "pre-push"];
            hooks = {
              nixpkgs-fmt.enable = true;
              shellcheck.enable = true;
              yamlfmt.enable = true;
              lychee = {
                enable = true;
                settings.flags = "--exclude-link-local --verbose --exclude gnu.org";
              };
              golangci-lint = {
                enable = true;
                files = "^stage0/.*\\.go$";
                excludes = [ "^stage0/vendor/.*" ];
                # Pass args to golangci-lint (uses golangci-lint run by default)
                # -c points to config in repo root (adjust if yours is elsewhere)
                args = [
                  "--config"
                  "./stage0/.golangci.yml"
                  "--out-format"
                  "colored-line-number"
                  "./stage0/..."
                ];
              };

            };
          };

        in
        {
          devShells.default = pkgs.mkShell {
            shellHook = ''
              ${pre-commit-check.shellHook}
            '';

            nativeBuildInputs = stage0.nativeBuildInputs ++ (with pkgs;[
              clang
            ]);

            buildInputs = pre-commit-check.enabledPackages;
          };

          packages = {
            inherit (stage0) lscz wasi-libc clang myLLVM;
            w = pkgs'.llvmPackages_serene.clang;

            docs = docs;
          };

          apps = {
            # This may need wrangler login
            deployDocs = {
              type = "app";
              program = "${docs.deploy}/bin/deploy-docs";
            };
          };

          checks = { };
        };
    };
}
