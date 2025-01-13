# serene
# Copyright (C) 2024 lxsameer <lxsameer@lxsameer.com>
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
    nixpkgs.url = "github:nixos/nixpkgs/nixos-24.05";
    systems.url = "github:nix-systems/default";
    flake-parts.url = "github:hercules-ci/flake-parts";
    nixit.url = "git+https://git.sr.ht/~lxsameer/nixit";
    # nixit.url = "/home/lxsameer/src/nixit";
  };

  outputs = { nixit, ... }@inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;

      imports = [
        nixit.flakeModules.haskell
      ];
      perSystem = { config, pkgs, self', ... }:
        let
          version = "1.0.0";
          docs = pkgs.callPackage ./docs/default.nix { inherit version; };
          utils = pkgs.callPackage ./nix/utils.nix { inherit docs; };
          hpkgs = final: prev: {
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
        in
        {
          nixit = {
            name = "serene";
            src = ./.;
            haskell.overrides = [ hpkgs ];
          };

          devShells.default = self'.devShells.haskell.overrideAttrs (drv:
            let
              agda-and-lib = pkgs.agda.withPackages (p: [ p.standard-library ]);
            in
            {
              AGDA_PATH = "${agda-and-lib}/bin/agda";
              nativeBuildInputs = drv.nativeBuildInputs ++ [
                agda-and-lib
                pkgs.ghc
                pkgs.haskell-language-server
                pkgs.hlint
              ];
            });

          packages.docs = docs;

          apps = {
            # This may need wrangler login
            deployDocs = {
              type = "app";
              program = "${utils.deployDocs}/bin/deploy-docs";
            };
          };
        };
    };
}
