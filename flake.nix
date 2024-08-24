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
          utils = pkgs.callPackage ./nix/utils.nix { };
        in
        {
          nixit = {
            name = "serene";
            src = ./.;
          };

          packages.docs = pkgs.callPackage ./docs { inherit version; };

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
