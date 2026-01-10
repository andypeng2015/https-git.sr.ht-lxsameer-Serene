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
        {
          devShells.default = pkgs.mkShell {
            UTOP_COMMAND = "${pkgs.ocamlPackages.utop}/bin/utop -emacs";
            nativeBuildInputs = (with pkgs;[
              ocamlformat
              rlwrap
            ]);
            packages = (with pkgs.pkgsMusl;[
              ocamlPackages.ocaml
              ocamlPackages.dune_3
              ocamlPackages.findlib
              ocamlPackages.merlin
              ocamlPackages.utop
              ocamlPackages.odoc
              ocamlPackages.ocaml-lsp
              ocamlPackages.ppx_stable
              ocamlPackages.ppx_deriving
              ocamlPackages.alcotest
              musl
              pkgs.pkgsStatic.openssl
              pkgs.pkgsStatic.libev

            ]);
          };

          checks = { };
        };
    };
}
