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
{ lib
, stdenv
, version
, wabt
, fetchFromGitHub
, compiledb
, cppcheck
, criterion
, pkg-config
, llvmPackages_latest
  # ^^^ This has to have WebAssembly support otherwise it will not work
, wamr
, writeScriptBin
, writeText
, zig_0_14
}:
let
  llvm-major = lib.versions.major llvmPackages_latest.clang-unwrapped.version;
  zig = zig_0_14;
  wasi-libc = stdenv.mkDerivation (final: {
    pname = "wasi-libc";
    version = "wasi-sdk-27";
    src = fetchFromGitHub {
      owner = "WebAssembly";
      repo = "wasi-libc";
      rev = final.version;
      hash = "sha256-RIjph1XdYc1aGywKks5JApcLajbNFEuWm+Wy/GMHddg=";
      fetchSubmodules = true;
    };

    postPatch = ''
      substituteInPlace Makefile \
        --replace-fail "-Werror" ""
      substituteInPlace Makefile \
        --replace-fail "diff "  "echo "

      #      "finish: check-symbols" "finish: no-check-symbols"
      patchShebangs scripts/install-include-headers.sh

      # Simple fix for https://github.com/WebAssembly/wasi-libc/issues/583
      sed -i 's|BULK_MEMORY_THRESHOLD|20|g' \
      libc-top-half/musl/src/string/memmove.c \
      libc-top-half/musl/src/string/memset.c \
      libc-top-half/musl/src/string/memcpy.c
    '';

    enableParallelBuilding = true;

    # We just build right into the install paths, per the `preBuild`.
    dontInstall = true;

    preFixup = ''
      ln -s $out/sysroot/share/wasm32-wasi/undefined-symbols.txt $out/sysroot/lib/wasm32-wasi/wasi.imports
    '';


    nativeBuildInputs = [
      llvmPackages_latest.clang-unwrapped
      llvmPackages_latest.libllvm
      llvmPackages_latest.lld
      llvmPackages_latest.clang-unwrapped.lib
    ];

    buildInputs = [ llvmPackages_latest.clang-unwrapped.lib ];

    customCCFlasg = [

    ];
    buildPhase = ''
      export SYSROOT=${builtins.placeholder "out"}/sysroot
      mkdir -p "$SYSROOT"/{lib,include,share} # "$SYSROOT_INC" "$SYSROOT_SHARE"

      export clang_version=$(echo | clang -dM -E -|grep '__clang_major__' | cut -d' ' -f 3)

      # Install headers manually (normally done by top-level make rules).
      SYSROOT_INC=$SYSROOT/include TARGET_TRIPLE=wasm32-wasi bash scripts/install-include-headers.sh
      make CC=${llvmPackages_latest.clang-unwrapped}/bin/clang-$clang_version \
           SYSROOT=$SYSROOT \
           AR="${llvmPackages_latest.libllvm}/bin/llvm-ar" \
           NM="${llvmPackages_latest.libllvm}/bin/llvm-nm" \
           EXTRA_CFLAGS="-isystem ${llvmPackages_latest.clang-unwrapped.lib}/lib/clang/$clang_version/include"
    '';
  });

  extra-cflags = [
    "-isystem ${llvmPackages_latest.clang-unwrapped.lib}/lib/clang/${llvm-major}/include"
    "-g"
  ];

  # The compile db and bear have trouble with compilers that need subcommands like `zig cc`
  zigcc = writeScriptBin "zig-cc" ''
    #! ${stdenv.shell}
    ${zig}/bin/zig cc "$@"
  '';

  mocked-make = writeScriptBin "m" ''
    #! ${stdenv.shell}
    set -ex
    # https://github.com/WebAssembly/wasi-libc/issues/619#issuecomment-3218741011
    ${compiledb}/bin/compiledb make -j 30 LD='zig-cc' CC='zig-cc' \
         SYSROOT=${wasi-libc}/sysroot \
         EXTRA_CFLAGS="${lib.strings.concatStringsSep " " extra-cflags}" "$@"
  '';

  run-tests = writeScriptBin "run-tests" ''
    #! ${stdenv.shell}
    set -ex

    ${mocked-make}/bin/m stage0-tests-native
    ./build/native/tests/tests "$@"
  '';

  make-lscz = writeScriptBin "make-lscz" ''
    #! ${stdenv.shell}
    set -ex
    echo "${zigcc}/bin/clang-21"
    ${compiledb}/bin/compiledb make LD='zig-cc' CC='zig-cc' \
         SYSROOT=${wasi-libc}/sysroot \
         EXTRA_CFLAGS="${lib.strings.concatStringsSep " " extra-cflags}" "$@"
  '';

  lscz-wasi = writeScriptBin "lscz-wasi" ''
    #! ${stdenv.shell}
    set -ex
    ${wamr}/bin/iwasm ./build/stage0/lscz/lscz.wasm "$@"
  '';

  lscz-native = writeScriptBin "lscz-native" ''
    #! ${stdenv.shell}
    set -ex
    ./build/stage0/lscz/lscz "$@"
  '';

  nativeBuildInputs = [
    wabt
    zig
    make-lscz
    wamr
    zigcc
    llvmPackages_latest.clang-tools
    cppcheck
    mocked-make
    lscz-native
    lscz-wasi
    criterion
    pkg-config
    run-tests
  ];
in
{ inherit wasi-libc nativeBuildInputs mocked-make; }
