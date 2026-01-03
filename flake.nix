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
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;

      imports = [
        # inputs.treefmt-nix.flakeModule
      ];

      perSystem = { config, pkgs, self', system, ... }:
        let
          pre-commit-check = inputs.pre-commit-hooks.lib.${system}.run {
            src = ./.;

            hooks = {
              nixpkgs-fmt.enable = true;
              shellcheck.enable = true;

              lychee = {
                enable = true;
                settings.flags = "--exclude-link-local --verbose --exclude gnu.org";
              };
              clang-format = {
                enable = true;
                types_or = pkgs.lib.mkForce [ "c" "c++" ];
                package = pkgs.llvmPackages_latest.clang-tools;
              };

              lscz-dune-fmt = {
                enable = true;
                name = "dune";
                entry = "${pkgs.ocamlPackages.dune_3}/bin/dune fmt --root ./lscz";
              };
            };
          };

        in
        {
          devShells.default = pkgs.mkShell {
            shellHook = ''
              ${pre-commit-check.shellHook}
            '';

            buildInputs = pre-commit-check.enabledPackages;
          };

          checks = { };
        };
    };
}
