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
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    idris2.url = "github:idris-lang/Idris2";
    idris2.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs@{ flake-parts, idris2, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];

      perSystem = { pkgs, system, ... }:
        let
          idris2Pkgs = idris2.packages.${system};
        in
        {
          devShells.default = pkgs.mkShell {
            buildInputs = [
              idris2Pkgs.idris2
              idris2Pkgs.support
              idris2Pkgs.idris2Api
              pkgs.rlwrap
              pkgs.idris2Packages.pack
            ];

            shellHook = ''
              export PACK_DIR="$HOME/.pack"
              echo "Idris2 $(idris2 --version)"
              echo "pack   $(pack --version)"
            '';
          };

          packages.default = idris2.buildIdris.${system} {
            ipkgName = "lscz";
            src = ./.;
            idrisLibraries = [ ];
          };

        };
    };
}
