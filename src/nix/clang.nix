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
  perSystem = { pkgs, ... }:
    let
      nativeFile = pkgs.writeTextFile {
        name = "native.ini";
        text = ''
          [binaries]
          c = ['ccache', 'clang']
          c_ld = 'lld'
          llvm-config = '${pkgs.llvmPackages_latest.libllvm.dev}/bin/llvm-config'
        '';
      };

      setup = pkgs.writeScriptBin "setup" ''
        #! ${pkgs.stdenv.shell}

        set -ex

        ${pkgs.meson}/bin/meson setup --wipe -Duthash-prefix=${pkgs.uthash} --native-file ${nativeFile} "$@"
      '';

      setup-debug = pkgs.writeScriptBin "setup-debug" ''
        #! ${pkgs.stdenv.shell}

           set -ex

           ${setup}/bin/setup build
      '';

      compile = pkgs.writeScriptBin "compile" ''
        #! ${pkgs.stdenv.shell}

           set -ex

           ${pkgs.meson}/bin/meson compile -C build "$@"
      '';

      setup-release = pkgs.writeScriptBin "setup-release" ''
        #! ${pkgs.stdenv.shell}

        set -ex

        ${setup}/bin/setup -Dbuildtype=release -Dprefer_static=true\
                           -Dstrip=true -Db_pgo=generate -Db_pie=true \
                           -Duthash-prefix=${pkgs.uthash} build/release
      '';

      lsc0 = pkgs.writeScriptBin "lsc0" ''
        #! ${pkgs.stdenv.shell}

        set -ex

        ./build/src/bootstrap/lsc0 "$@"
      '';

      gc = pkgs.callPackage ./derivations/boehmgc.nix { };
      mimalloc' = pkgs.mimalloc.overrideAttrs (drv: {
        cmakeFlags = drv.cmakeFlags ++ [
          "-DMI_USE_LIBATOMIC=OFF"
          "-DMI_BUILD_SHARED=OFF"
        ];
      });


      deps = with pkgs;
        [
          llvmPackages_latest.bintools
          llvmPackages_latest.clang-tools
          llvmPackages_latest.libllvm
          llvmPackages_latest.llvm
          meson
          ninja
          valgrind
          pkgsStatic.libxml2
          gc
          cmake
          libffi
          libedit
          uthash
          upx
          setup
          setup-release
          setup-debug
          compile
          ccache
          pkg-config
          criterion
          pkgsStatic.libuv
          lsc0
          framac
          readline
          mimalloc'
        ];
    in
    {
      packages.gc = gc;
      packages.allocator = mimalloc';
      devShells.clang = (pkgs.mkShell.override { stdenv = pkgs.llvmPackages_latest.stdenv; }) {
        shellHook = ''
          echo $PKG_CONFIG_PATH
        '';
        nativeBuildInputs = deps;
        buildInputs = deps;
      };
    };
}
