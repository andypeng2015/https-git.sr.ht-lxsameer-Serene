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
    pre-commit-hooks.url = "github:cachix/git-hooks.nix";
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;

      imports = [ ];

      perSystem = { config, pkgs, self', system, ... }:
        let
          version = "1.0.0";
        in
        {
          devShells.default = pkgs.mkShell {
            IDRIS2_LSP_PATH = "${pkgs.idris2Packages.idris2Lsp}/bin/idris2-lsp";
            IDRIS2_BIN_PATH = "${pkgs.idris2Packages.idris2}/bin/idris2";
            packages = (with pkgs;[
              idris2Packages.idris2
              idris2Packages.idris2Api
              idris2Packages.idris2Lsp
              idris2Packages.pack
              chez
            ]);
          };
        };
    };
}
