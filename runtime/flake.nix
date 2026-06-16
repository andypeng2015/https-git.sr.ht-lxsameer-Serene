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
  description = "Serene programming language - runtime";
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
        ./nix/clang.nix
      ];

      perSystem = { config, pkgs, self', system, ... }:
        let
          version = builtins.readFile "${../.version}";

          # derivations = pkgs.callPackage ./src/nix/derivations { inherit version; };
          # sereneFor = platform: (pkgs.pkgsCross.${platform}.callPackage ./src/nix/derivations { inherit version; }).serene;
          runtime-only = pkgs.callPackage ./nix/derivations/serene.nix {
            inherit version;
            buildSerene = false;
          };

        in
        {
          devShells.default = self'.devShells.clang;
          # packages.default = derivations.serene;
          # packages.risc64 = sereneFor "riscv64";
          # packages.x86_64-windows = sereneFor "x86_64-windows";
          packages.runtime = runtime-only;
          packages.api-docs = pkgs.callPackage ./nix/doxygen.nix {
            inherit version;
          };
        };
    };
}
