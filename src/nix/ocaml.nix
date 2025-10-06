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
{ ... }:
{
  perSystem = { pkgs, lib, inputs', system, ... }:
    {
      devShells.ocaml = pkgs.mkShell {
        UTOP_COMMAND = "${pkgs.ocamlPackages.utop}/bin/utop -emacs";
        buildInputs = (with pkgs;[
          ocamlPackages.ocaml
          ocamlPackages.dune_3
          ocamlPackages.findlib
          ocamlPackages.merlin
          ocamlPackages.utop
          ocamlPackages.odoc
          ocamlPackages.ocaml-lsp
          ocamlPackages.ppx_stable
          ocamlPackages.ppx_deriving
          ocamlformat
          rlwrap
        ]);
      };
    };
}
