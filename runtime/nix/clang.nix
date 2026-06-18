# Serene programming language
# Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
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
      triples = [
        "riscv64-linux-gnu"
        "x86_64-unknown-windows"
        "aarch64-linux-musl"
        "wasm32-wasi-musl"
        "x86_64-linux-musl"
        "x86_64-windows-gnu"
        "aarch64-macos-none"
      ];

      mps' = pkgs.stdenv.mkDerivation {
        name = "mps-pkgconfig";
        version = "1.118";
        nativeBuildInputs = [ pkgs.pkg-config ];
        outputs = [ "out" "dev" ];

        # No source
        unpackPhase = "true";
        buildPhase = ''
          mkdir -p $out/
          mkdir -p $dev/lib/pkgconfig/
          cp -rv ${pkgs.mps}/lib* $out/lib/
          cp -rv ${pkgs.mps}/bin $out/
          cp -rv ${pkgs.mps}/include $dev/
        '';

        installPhase = ''
          cat > $dev/lib/pkgconfig/mps.pc << EOF
          prefix=${placeholder "out"}
          libdir=${placeholder "out"}/lib
          includedir=${placeholder "dev"}/include

          Name: libmps
          Description: GC
          Version: 1.118
          URL: https://memory-pool-system.readthedocs.io
          Libs: -L${placeholder "out"}/lib -lmps
          Libs.private:  -lpthread -lrt
          Cflags: -I${placeholder "dev"}/include
          EOF
        '';
      };

      nativeFile = pkgs.writeTextFile {
        name = "native.ini";
        text = ''
          [binaries]
          c = ['ccache', 'clang']
          c_ld = 'lld'
          cpp = ['ccache', 'clang++']
          cpp_ld = 'lld'
          ar = 'llvm-ar'
          strip = 'llvm-strip'
          llvm-config = '${pkgs.llvmPackages_latest.libllvm.dev}/bin/llvm-config'
        '';
      };

      crossFile = triple:
        pkgs.writeTextFile {
          name = "cross-{triple}.ini";
          text = ''
            [binaries]
            c = ['zig', 'cc', '-target', '${triple}']
            c_ld = 'lld'
            cpp = ['zig', 'c++', '-target', '${triple}']
            cpp_ld = 'lld'
            ar = ['zig', 'ar']
            ranlib = ['zig', 'ranlib']
            strip = 'llvm-strip'
            llvm-config = '${pkgs.llvmPackages_latest.libllvm.dev}/bin/llvm-config'

            [host_machine]
            system = 'linux'
            cpu_family = 'x86_64'
            cpu = 'x86_64'
            endian = 'little'
          '';
        };

      crossCompileSetup = triple:
        let
          tr = crossFile triple;
        in
        pkgs.writeScriptBin "setup-cross-compile-${triple}" ''
          #! ${pkgs.stdenv.shell}
            set -ex
            ${pkgs.meson}/bin/meson setup --wipe --cross-file ${tr} build-${triple} "$@"
        '';

      setup = pkgs.writeScriptBin "setup" ''
        #! ${pkgs.stdenv.shell}

        set -ex
        ${pkgs.meson}/bin/meson setup --wipe --native-file ${nativeFile} "$@"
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

        ${setup}/bin/setup -Dbuildtype=release -Dprefer_static=false\
                           -Dstrip=true -Db_pie=true \
                           -Db_sanitize=none -Db_lundef=true \
                           -Db_coverage=false -Db_pgo=off \
                           -Db_lto_mode=thin \
                           build
      '';

      lscz = pkgs.writeScriptBin "lscz" ''
        #! ${pkgs.stdenv.shell}

        set -ex

        ./build/src/lscz/lscz "$@"
      '';

      tests = pkgs.writeScriptBin "tests" ''
        #! ${pkgs.stdenv.shell}
        ./build/tests/runtime/runtime-tests "$@"
      '';

      # Run the test binary under valgrind's memcheck.
      valgrind-tests = pkgs.writeScriptBin "valgrind-tests" ''
        #! ${pkgs.stdenv.shell}
        BUILD="''${1:-build}"
        BIN="$BUILD/tests/runtime/runtime-tests"

        meson setup --wipe -Db_sanitize=none $BUILD
        meson compile -C $BUILD

        exec ${pkgs.valgrind}/bin/valgrind \
          --leak-check=full \
          --show-leak-kinds=definite,indirect \
          --track-origins=yes \
          --error-exitcode=1 \
          "$BIN" "$@"
      '';

      # Run the static analyzers (cppcheck, scan-build) over a build
      # directory.
      analyze = pkgs.writeScriptBin "analyze" ''
        #! ${pkgs.stdenv.shell}
        BUILD="''${1:-build}"
        # Fail loudly rather than silently churn chdir errors when the build dir
        # is wrong (e.g. run from the wrong directory with a relative path).
        if [ ! -f "$BUILD/build.ninja" ]; then
          echo "analyze: '$BUILD' is not a meson build dir (no build.ninja)." >&2
          echo "Run from the runtime dir, or pass the build dir, e.g. 'analyze build'." >&2
          exit 2
        fi

        rc=0
        for tgt in cppcheck scan-build; do
          echo "==> $tgt"
          ${pkgs.ninja}/bin/ninja -C "$BUILD" "$tgt" || rc=1
        done
        exit $rc
      '';

      deps = with pkgs;
        [
          llvmPackages_latest.bintools
          llvmPackages_latest.clang-tools
          llvmPackages_latest.libllvm
          llvmPackages_latest.llvm
          llvmPackages_latest.lldb
          meson
          mps'
          readline
          ninja
          valgrind
          cppcheck
          clang-analyzer
          libxml2
          cmake
          libffi
          upx
          setup
          setup-release
          setup-debug
          compile
          ccache
          pkg-config
          lscz
          rlwrap
          tests
          valgrind-tests
          analyze
          linuxPackages.perf
          doxygen
        ]
        # liburing is Linux only -- it is the preferred reactor backend there.
        ++ lib.optionals stdenv.isLinux [ liburing liburing.dev ]
        ++ (builtins.map crossCompileSetup triples);

      shell = (pkgs.mkShell.override { stdenv = pkgs.llvmPackages_latest.stdenv; }) {
        shellHook = ''
          echo $PKG_CONFIG_PATH
        '';
        #hardeningDisable = [ "fortify" ];
        packages = deps;
      };
    in
    {
      devShells.clang = shell;
      devShells.clang-tests = shell.overrideAttrs (drv: {
        #hardeningDisable = [ "fortify" ];
      });
    };

}
