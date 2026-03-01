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
  description = "Serene programming language - lscz";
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

      imports = [ ];

      perSystem = { config, pkgs, self', system, ... }:
        let
          version = "1.0.0";
          hpkgs = pkgs.haskell.packages.ghc98;
          drv = hpkgs.callCabal2nix "lscz" ./. { };
          agda' = pkgs.agda.withPackages (p: [ p.standard-library p.agdarsec ]);

        in
        {
          devShells.default = pkgs.mkShell {
            AGDA_PATH = "${agda'}/bin/agda";
            AGDA_MODE_PATH = "${agda'}/bin/agda-mode";

            packages = (with hpkgs;[
              cabal-install
              ghcid
              cabal-fmt
              hpack
              ghc
              haskell-language-server
              hlint
              agda'
            ]);
          };
          packages.default = drv;
        };
    };
}
