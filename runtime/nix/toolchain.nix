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
{ lib
, stdenv
, llvmPackages_latest
, gcc
, meson
, ninja
, valgrind
, cppcheck
, clang-analyzer
, libxml2
, cmake
, libffi
, bpftrace
, upx
, ccache
, pkg-config
, rlwrap
, linuxPackages
, doxygen
, liburing
, mkShell
, version
, writeTextFile
, writeScriptBin
, binutils
, callPackage

}:
let
  # perf/SDT tracepoint helpers (probes-clear, probes-add, probes-refresh).
  debug = callPackage ./debug.nix { };

  triples = [
    "riscv64-linux-gnu"
    "x86_64-unknown-windows"
    "aarch64-linux-musl"
    "wasm32-wasi-musl"
    "x86_64-linux-musl"
    "x86_64-windows-gnu"
    "aarch64-macos-none"
  ];

  nativeFile = writeTextFile {
    name = "native.ini";
    text = ''
      [binaries]
      c = ['ccache', 'clang']
      c_ld = 'lld'
      cpp = ['ccache', 'clang++']
      cpp_ld = 'lld'
      ar = 'llvm-ar'
      strip = 'llvm-strip'
      llvm-config = '${llvmPackages_latest.libllvm.dev}/bin/llvm-config'
    '';
  };

  # Same as nativeFile but builds with GCC instead of clang, to keep the runtime
  # compiling cleanly under both toolchains. GCC is referenced by absolute path
  # so it works even though the dev shell's stdenv is clang. llvm-ar/llvm-strip
  # handle GCC's ELF output fine.
  gccNativeFile = writeTextFile {
    name = "native-gcc.ini";
    text = ''
      [binaries]
      c = ['ccache', '${gcc}/bin/gcc']
      cpp = ['ccache', '${gcc}/bin/g++']
      ar = 'llvm-ar'
      strip = 'llvm-strip'
      llvm-config = '${llvmPackages_latest.libllvm.dev}/bin/llvm-config'
    '';
  };

  crossFile = triple:
    writeTextFile {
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
        llvm-config = '${llvmPackages_latest.libllvm.dev}/bin/llvm-config'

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
    writeScriptBin "setup-cross-compile-${triple}" ''
      #! ${stdenv.shell}
        set -ex
        ${meson}/bin/meson setup --wipe --cross-file ${tr} build-${triple} "$@"
    '';

  setup = writeScriptBin "setup" ''
    #! ${stdenv.shell}

    set -ex
    ${meson}/bin/meson setup --wipe --native-file ${nativeFile} "$@"
  '';

  setup-debug = writeScriptBin "setup-debug" ''
    #! ${stdenv.shell}

       set -ex

       ${setup}/bin/setup build
  '';

  compile = writeScriptBin "compile" ''
    #! ${stdenv.shell}
    set -ex

    ${meson}/bin/meson compile -C build "$@"
  '';

  # Build the runtime with GCC in a separate build-gcc/ dir, leaving the
  # canonical clang `build` untouched. Configures once, then just recompiles.
  gcc-build = writeScriptBin "gcc-build" ''
    #! ${stdenv.shell}
    set -ex

    [ -f build-gcc/build.ninja ] || \
      ${meson}/bin/meson setup --native-file ${gccNativeFile} build-gcc
    ${meson}/bin/meson compile -C build-gcc "$@"
  '';

  setup-release = writeScriptBin "setup-release" ''
    #! ${stdenv.shell}

    set -ex

    ${setup}/bin/setup -Dbuildtype=release -Dprefer_static=false\
                       -Dstrip=true -Db_pie=true \
                       -Db_sanitize=none -Db_lundef=true \
                       -Db_coverage=false -Db_pgo=off \
                       -Db_lto_mode=thin \
                       build
  '';

  tests = writeScriptBin "tests" ''
    #! ${stdenv.shell}
    ./build/tests/runtime/runtime-tests "$@"
  '';

  # Run the test binary under valgrind's memcheck. Quiet on success: valgrind
  # runs with -q (only error reports, no banner/summary), and the configure/
  # build and the test output are captured and printed only if something fails.
  valgrind-tests = writeScriptBin "valgrind-tests" ''
    #! ${stdenv.shell}
    set -u
    BUILD="''${1:-build}"
    BIN="$BUILD/tests/runtime/runtime-tests"
    LOG="$(mktemp)"
    trap 'rm -f "$LOG"' EXIT

    # valgrind and ASan are mutually exclusive, so build with sanitizers off.
    # Show the build log only if configure/compile fails.
    if ! { ${meson}/bin/meson setup --wipe -Db_sanitize=none "$BUILD" \
           && ${meson}/bin/meson compile -C "$BUILD"; } >"$LOG" 2>&1; then
      cat "$LOG"
      exit 1
    fi

    # The test output streams to the terminal as usual; -q keeps valgrind itself
    # quiet except for error reports, and --error-exitcode=1 makes any of them
    # fail the run. The script's exit status is valgrind's.
    ${valgrind}/bin/valgrind \
      -q \
      --leak-check=full \
      --show-leak-kinds=definite,indirect \
      --track-origins=yes \
      --error-exitcode=1 \
      "$BIN" "$@"
  '';

  # Run the static analyzers (cppcheck, scan-build) over a build
  # directory.
  analyze = writeScriptBin "analyze" ''
    #! ${stdenv.shell}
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
      ${ninja}/bin/ninja -C "$BUILD" "$tgt" || rc=1
    done
    exit $rc
  '';

  deps = [
    llvmPackages_latest.bintools
    llvmPackages_latest.clang-tools
    llvmPackages_latest.libllvm
    llvmPackages_latest.llvm
    llvmPackages_latest.lldb
    llvmPackages_latest.clang
    meson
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
    gcc-build
    ccache
    pkg-config
    rlwrap
    linuxPackages.perf
    doxygen
    tests
    valgrind-tests
    analyze
  ]
  # liburing is Linux only -- it is the preferred reactor backend there.
  ++ lib.optionals stdenv.isLinux [
    liburing
    liburing.dev
    debug.probes-clear
    debug.probes-add
    debug.probes-refresh
    bpftrace
  ]
  ++ (builtins.map crossCompileSetup triples);

  shell = (mkShell.override { stdenv = llvmPackages_latest.stdenv; }) {
    shellHook = ''
      echo $PKG_CONFIG_PATH
    '';
    #hardeningDisable = [ "fortify" ];
    packages = deps;
  };
in
{
  inherit deps;
  devShells.clang = shell;
  devShells.clang-tests = shell.overrideAttrs (drv: {
    #hardeningDisable = [ "fortify" ];
  });
}
