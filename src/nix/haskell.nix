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
    let
      hpkgs = pkgs.haskell.packages.ghc98;
      agdaPkgs = pkgs.agdaPackages.overrideScope (final: prev: {
        agda2hs = final.callPackage ./agda2hs.nix { };
      });

      drv = hpkgs.callCabal2nix "serene" ../../. { };


      agda-deps = agdaPackages: (with agdaPackages; [
        standard-library
        agda2hs.base
        agda2hs.containers

      ]);

      agda-and-lib = agdaPkgs.agda.withPackages agda-deps;

      library-file = agdaPkgs.mkLibraryFile (agda-deps agdaPkgs);

      agda2hs' = pkgs.writeScriptBin "agda2hs" ''
        #! ${pkgs.stdenv.shell}

        ${hpkgs.agda2hs}/bin/agda2hs --with-compiler=${hpkgs.ghc}/bin/ghc --library-file=${library-file} "$@"
      '';

      agda2hsConfig = ./agda2hs.config.yml;

      # My wrapper to make calling agda2hs easier
      agdaCompile = pkgs.writeScriptBin "a2hs" ''
        #! ${pkgs.stdenv.shell}

        ${agda2hs'}/bin/agda2hs --config=${agda2hsConfig} "$@"

      '';

      drv' = drv.env.overrideAttrs
        (old: {
          nativeBuildInputs = old.nativeBuildInputs ++ (with hpkgs;[
            cabal-install
            ghcid
            cabal-fmt
            hpack
            pkgs.yamlfmt
            ghc
            haskell-language-server
            hlint
            agda-and-lib
            agda2hs'
            agdaCompile
          ]);
          AGDA_PATH = "${agda-and-lib}/bin/agda";
          AGDA_MODE_PATH = "${agda-and-lib}/bin/agda-mode";
          AGDA2HS_PATH = "${agda2hs'}/bin/agda2hs";
        });

    in
    {
      packages.default = drv.overrideAttrs (drv: { dontCheck = false; enableLibraryProfiling = true; });
      devShells.haskell = drv';

      treefmt.config = {
        projectRootFile = "flake.nix";
        programs.yamlfmt.enable = true;
        programs.shellcheck.enable = true;
        programs.jsonfmt.enable = true;

        programs.fourmolu = {
          enable = true;
          package = pkgs.fourmolu;
        };
        programs.nixpkgs-fmt.enable = true;
        programs.cabal-fmt.enable = true;
        programs.hlint.enable = true;
      };
    };
}
