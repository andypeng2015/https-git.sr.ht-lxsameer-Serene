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
  perSystem = { pkgs, lib, ... }:
    let
      ghc = "ghc96";
      diag = final: prev: {
        diagnose = pkgs.haskell.lib.compose.overrideCabal
          (drv: {
            src = pkgs.fetchFromSourcehut {
              owner = "~lxsameer";
              repo = "diag";
              vc = "git";
              rev = "160e8f043700e326db511fab4f0b03a748d95928";
              hash = "sha256-aOYx8lFfmx5wTwmCFGZV7ZwBTTCUbIS7KwLMI6X8joo=";
            };
            libraryHaskellDepends = drv.libraryHaskellDepends ++ [
              prev.aeson
              prev.megaparsec
            ];
            version = "2.7.2";
            broken = false;
          })
          prev.diagnose;
      };
      overrides = lib.lists.foldr lib.composeExtensions (_: _: { }) [ diag ];

      hpkgs = pkgs.haskell.packages.${ghc}.override {
        inherit overrides;
      };

      drv = hpkgs.callCabal2nix "serene" ../. { };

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
          ]);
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
