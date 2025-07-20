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
  description = "Serene programming language";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    systems.url = "github:nix-systems/default";
    flake-parts.url = "github:hercules-ci/flake-parts";
    treefmt-nix.url = "github:numtide/treefmt-nix";
    pre-commit-hooks.url = "github:cachix/git-hooks.nix";
    agda2hs = {
      url = "github:agda/agda2hs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;

      imports = [
        inputs.treefmt-nix.flakeModule
        ./src/nix/scheme.nix
      ];

      perSystem = { config, pkgs, self', system, ... }:
        let
          version = "1.0.0";
          docs = pkgs.callPackage ./docs/default.nix { inherit version; };
          utils = pkgs.callPackage ./src/nix/utils.nix { inherit docs; };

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

            };
          };

          dev-setup = pkgs.writeShellApplication {
            name = "dev-setup";

            runtimeInputs = self'.devShells.racket.nativeBuildInputs;

            text = ''
              raco pkg install --link -t dir -u ./src/racket/serene-bootstrap
              raco pkg install --link -t dir -u ./src/bootstrap
            '';
          };
        in
        {
          devShells.default = self'.devShells.scheme.overrideAttrs (drv: {
            shellHook = ''
              ${pre-commit-check.shellHook}
            '';

            buildInputs = pre-commit-check.enabledPackages;
          });

          treefmt.config = {
            projectRootFile = "flake.nix";
            programs.yamlfmt.enable = true;
            programs.shellcheck.enable = true;
            programs.jsonfmt.enable = true;
            programs.nixpkgs-fmt.enable = true;
          };


          packages.docs = docs;
          apps = {
            # This may need wrangler login
            deployDocs = {
              type = "app";
              program = "${utils.deployDocs}/bin/deploy-docs";
            };

            # This meant be run on the root of the source tree
            setup = {
              type = "app";
              program = "${dev-setup}/bin/dev-setup";
            };
          };

          checks = { };
        };
    };
}
