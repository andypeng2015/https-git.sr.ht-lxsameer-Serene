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
    runtime.url = ./runtime;
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;


      perSystem = { config, pkgs, self', system, ... }:
        let
          version = builtins.readFile "${./.version}";

          docs = pkgs.callPackage ./docs {
            inherit version;
            api-docs = inputs.runtime.outputs.packages.${system}.api-docs;
            idris-docs = inputs.lscz2.outputs.packages.${system}.api-docs;
          };

          pre-commit-check = inputs.pre-commit-hooks.lib.${system}.run {
            src = ./.;

            hooks = {
              nixpkgs-fmt.enable = true;
              shellcheck.enable = true;

              lychee = {
                enable = true;
                settings.flags = "--exclude-link-local --verbose --exclude gnu.org";
              };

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
              };
            };
          };


        in
        {
          devShells.default = pkgs.mkShell {
            shellHook = ''
              ${pre-commit-check.shellHook}
            '';

            packages = pre-commit-check.enabledPackages;
            inputsFrom = [
              inputs.lscz.outputs.devShells.${system}.default
              inputs.runtime.outputs.devShells.${system}.default
              inputs.lscz2.outputs.devShells.${system}.default
            ];
          };

          packages = {
            inherit (docs) report website deploy;
            inherit (inputs.runtime.outputs.packages.${system}) runtime;
          };

          checks = { };
        };
    };
}
