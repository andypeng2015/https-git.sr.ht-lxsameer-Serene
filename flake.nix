# serene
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
  description = "Serene programming language";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    systems.url = "github:nix-systems/default";
    flake-parts.url = "github:hercules-ci/flake-parts";
    nixit.url = "git+https://git.sr.ht/~lxsameer/nixit";
    pre-commit-hooks.url = "github:cachix/git-hooks.nix";
    # nixit.url = "/home/lxsameer/src/nixit";
  };

  outputs = { nixit, ... }@inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;

      imports = [
        nixit.flakeModules.haskell
      ];
      perSystem = { config, pkgs, self', system, ... }:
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
          agda-and-lib = pkgs.agda.withPackages (p: [
            p.standard-library

          ]);

          pre-commit-check = inputs.pre-commit-hooks.lib.${system}.run {
            src = ./.;
            # If your hooks are intrusive, avoid running on each commit with a default_states like this:
            # default_stages = ["manual" "pre-push"];
            hooks = {
              nixpkgs-fmt.enable = true;
              shellcheck.enable = true;
              yamlfmt.enable = true;
              lychee = {
                enable = true;
                settings.flags = "--exclude-link-local --verbose --exclude gnu.org";
              };

              # override a package with a different version
              fourmolu.enable = true;
              # fourmolu.package = pkgs.haskellPackages.formolu;
              # fourmolu.settings.defaultExtensions = [ "lhs" "hs" ];
            };
          };


        in
        {
          nixit = {
            name = "serene";
            src = ./.;
            haskell.overrides = [ hpkgs ];
          };

          devShells.default = self'.devShells.haskell.overrideAttrs (drv:
            {
              AGDA_PATH = "${agda-and-lib}/bin/agda";
              SERENE_TEST_DIR = ./test/data;
              shellHook = ''
                ${pre-commit-check.shellHook}
              '';

              nativeBuildInputs = drv.nativeBuildInputs ++ (with pkgs;[
                chez
                rlwrap
                idris2Packages.idris2
                idris2Packages.pack
                idris2Packages.idris2Lsp

                agda-and-lib
                ghc
                haskell-language-server
                hlint
              ]);
              buildInputs = pre-commit-check.enabledPackages;
            });

          packages.docs = docs;
          apps = {
            # This may need wrangler login
            deployDocs = {
              type = "app";
              program = "${utils.deployDocs}/bin/deploy-docs";
            };
          };

          checks = { };
        };
    };
}
