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
{ stdenv, wrangler, writeShellApplication, docs }: rec {
  # getPkgs = system: overlays:
  #   if system == "x86_64-linux" then
  #     import nixpkgs
  #       {
  #         inherit system overlays;
  #         linker = "lld";
  #         crossSystem = nixpkgs.lib.systems.examples.musl64 // {
  #           useLLVM = true;
  #         };
  #       }
  #   else
  #     import nixpkgs { inherit system overlays; };

  # build = writeShellApplication {
  #   name = "build";
  #   runtimeInputs = [ cmake ninja ];

  #   text = ''
  #     #!${stdenv.shell}
  #     ${cmake}/bin/cmake -G Ninja -DSERENE_ENABLE_TIDY=ON \
  #                        -DSERENE_DISABLE_CCACHE=ON \
  #                        "$@"
  #   '';
  # };
  # compile = writeShellApplication {
  #   name = "compile";
  #   runtimeInputs = [ ninja ];

  #   text = ''
  #     #!${stdenv.shell}
  #     ${build}/bin/build "$@"
  #     ${ninja}/bin/ninja -j "$(nproc)"
  #   '';
  # };

  deployDocs = writeShellApplication {
    name = "deploy-docs";
    runtimeInputs = [ wrangler ];

    text = ''
      #!${stdenv.shell}
      ${wrangler}/bin/wrangler pages deploy --project-name serene-lang ${docs}/docs
    '';
  };
}
