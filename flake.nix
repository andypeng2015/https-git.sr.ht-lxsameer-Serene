# Serene Programming Language
#
# Copyright (c) 2019-2024 Sameer Rahmani <lxsameer@gnu.org>
#
# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, version 2.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <http://www.gnu.org/licenses/>.
{
  description = "Serene programming language";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    git-hooks.url = "github:cachix/git-hooks.nix";
    flake-parts.url = "github:hercules-ci/flake-parts";
    haskell-flake.url = "github:srid/haskell-flake";
    systems.url = "github:nix-systems/default";
    treefmt-nix.url = "github:numtide/treefmt-nix";
    treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";
    fourmolu-nix.url = "github:jedimahdi/fourmolu-nix";
  };

  outputs = { self, nixpkgs, git-hooks, flake-parts, ... }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.treefmt-nix.flakeModule
        inputs.fourmolu-nix.flakeModule
        inputs.haskell-flake.flakeModule
      ];

      systems = import inputs.systems;

      flake = { };
      perSystem = { config, self', inputs', system, pkgs, lib, ... }:
        let
          version = "1.0.0";
          utils = pkgs.callPackage ./nix/utils.nix { docs = self'.packages.docs; };
        in
        {
          haskellProjects.default = {
            devShell = {
              hlsCheck.enable = true;
            };

            # What should haskell-flake add to flake outputs?
            # Wire all but the devShell
            autoWire = [ "packages" "apps" "checks" ];
          };

          # Auto formatters. This also adds a flake check to ensure that the
          # source tree was auto formatted.
          treefmt.config = {
            projectRootFile = "flake.nix";

            programs.fourmolu = {
              enable = true;
              package = config.fourmolu.wrapper;
            };

            programs.nixpkgs-fmt.enable = true;
            programs.cabal-fmt.enable = true;
            programs.hlint.enable = true;
          };

          fourmolu.settings = {
            indentation = 2;
            comma-style = "leading";
            record-brace-space = true;
            indent-wheres = true;
            import-export-style = "diff-friendly";
            respectful = true;
            haddock-style = "multi-line";
            newlines-between-decls = 1;
            extensions = [ "ImportQualifiedPost" ];
          };

          devShells.default = pkgs.mkShell {
            inherit (self.checks.${system}.git-hook-check) shellHook;
            name = "Serene";
            meta.description = "Serene development Env";
            inputsFrom = [
              config.treefmt.build.devShell
              config.haskellProjects.default.outputs.devShell
            ];

            packages = with pkgs; [
              cabal-install
              haskellPackages.cabal-fmt
              dj
              wrangler
            ] ++ self.checks.${system}.git-hook-check.enabledPackages;
          };

          packages.docs = pkgs.callPackage ./docs { inherit version; };

          apps = {
            # This may need wrangler login
            deployDocs = {
              type = "app";
              program = "${utils.deployDocs}/bin/deploy-docs";
            };
          };

          checks = {
            git-hook-check = git-hooks.lib.${system}.run {
              src = ./.;
              hooks = {
                nixpkgs-fmt.enable = true;
                clang-format = {
                  enable = true;
                  types_or = pkgs.lib.mkForce [ "c" "c++" ];
                };
                shellcheck.enable = true;
                cmake-format.enable = true;

                yamlfmt.enable = true;

                # Link checker
                lychee = {
                  enable = true;
                  settings.flags = "--exclude-link-local --verbose --exclude gnu.org --progress";
                };
              };
            };
          };
        };
    };
}
