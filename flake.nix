# Serene programming language
# Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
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
    lscz.url = ./lscz;
    lscz2.url = ./lscz2;
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;


      perSystem = { config, pkgs, self', system, ... }:
        let
          version = builtins.readFile "${./.version}";

          runtime = pkgs.callPackage ./runtime {
            inherit version system;
          };

          docs = pkgs.callPackage ./docs {
            inherit version;
            api-docs = runtime.api-docs;
            idris-docs = inputs.lscz2.outputs.packages.${system}.api-docs;
          };


          pre-commit-check = inputs.pre-commit-hooks.lib.${system}.run {
            src = ./.;

            hooks = {
              nixpkgs-fmt.enable = true;
              shellcheck.enable = true;

              fourmolu = {
                enable = true;
                package = pkgs.fourmolu;
              };

              cabal-fmt.enable = true;
              hlint.enable = true;

              clang-format = {
                enable = true;
                types_or = pkgs.lib.mkForce [ "c" "c++" ];
                package = pkgs.llvmPackages_latest.clang-tools;
                entry = "${pkgs.llvmPackages_latest.clang-tools}/bin/clang-format -style=file --dump-config";
              };
            };
          };


        in
        {
          devShells.default = pkgs.mkShell {
            shellHook = ''
              export CC=clang
              ${pre-commit-check.shellHook}
            '';

            packages = pre-commit-check.enabledPackages;
            inputsFrom = [
              inputs.lscz.outputs.devShells.${system}.default
              runtime.devShells.clang
              inputs.lscz2.outputs.devShells.${system}.default
            ];
          };

          packages = {
            inherit (docs) report website deploy;
            runtime = runtime.runtime.${system};
          };

          checks = { };
        };
    };
}
