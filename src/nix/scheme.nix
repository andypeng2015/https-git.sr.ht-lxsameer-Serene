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
    # let
    #   # chez-docs = pkgs.akkuPackages.chez-docs; # pkgs.stdenv.mkDerivation {
    #   # nanopass = pkgs.akkuPackages.nanopass;
    #   fmt = pkgs.akkuPackages.wak-fmt;
    #   akkuPkgs = with pkgs.akkuPackages
    #   #   pname = "chez-docs";
    #   #   version = "10.2";
    #   #   src = pkgs.fetchFromGitHub {
    #   #     owner = "hinkelman";
    #   #     repo = "chez-docs";
    #   #     rev = "main";
    #   #     hash = "sha256-pdWVo/aSqdOQT2ccJLU4zLqSYqUbgBV8Jdj8loJQLE0=";
    #   #   };

    #   #   buildPhase = ''
    #   #     mkdir -p $out/lib/chez-docs
    #   #     cp -v chez-docs.sls summary-data.scm chez-docs-data.scm $out/lib/chez-docs/;
    #   #   '';
    #   # };
    # in
    {
      devShells.scheme = pkgs.mkShell {
        SCHEME_BIN = "${pkgs.chez}/bin/scheme";
        # CHEZSCHEMELIBDIRS =
        #   "${pkgs.chez-srfi}/lib:${chez-docs}/lib/scheme-libs/:${fmt}/lib/scheme-libs/:${nanopass}/lib/scheme-libs/";

        nativeBuildInputs = (with pkgs; [
          chez
          akku
          chez-srfi
        ]);
      };
    };
}
