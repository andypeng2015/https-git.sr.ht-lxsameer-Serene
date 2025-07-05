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
, hpkgs
, fetchFromGitHub
, agda
, agdaPackages
, writeScriptBin
}:
let
  version = "1.3";
  src = fetchFromGitHub {
    owner = "agda";
    repo = "agda2hs";
    hash = "sha256-5XaZAAHs8VcRIaWr4tbWlPmLQScgRA/JrFH1EiA2VTM=";
    rev = "39e9b0c76b9e38028b628bcf5a0894c94a56549d";
  };


in
lib.fix (self: {
  base = agdaPackages.mkDerivation {
    inherit version src;
    pname = "base";
    includePaths = [ "lib/base" ];
    libraryName = "base";
    libraryFile = "lib/base/base.agda-lib";

    buildPhase = ''
      # Haskell.Extra.Delay and Haskell.Prim.Thunk use sized types
      echo "{-# OPTIONS --sized-types #-}" > Everything.agda
      echo "module Everything where" >> Everything.agda
      find lib/base -name '*.agda' | sed -e "s|lib/base\/||;s|\/|.|g;s|\.agda\$||;s|^|import |" >> Everything.agda

      agda --erasure -i lib/base Everything.agda
      rm Everything.agda Everything.agdai
    '';

    meta = { };
  };

  containers = (agdaPackages.mkDerivation {
    inherit version src;
    pname = "containers";

    includePaths = [ "lib/containers/agda" ];

    libraryName = "containers";
    libraryFile = "lib/containers/containers.agda-lib";
    #-l${self.base}/lib/base/base.agda-lib
    buildPhase = ''
      # Haskell.Extra.Delay and Haskell.Prim.Thunk use sized types
      echo "{-# OPTIONS --sized-types #-}" > Everything.agda
      echo "module Everything where" >> Everything.agda
      find lib/containers/agda -name '*.agda' | sed -e "s|lib/containers/agda\/||;s|lib/containers\/||;s|\/|.|g;s|\.agda\$||;s|^|import |" >> Everything.agda

      agda --erasure -i lib/containers/agda --library base -i . Everything.agda
      rm Everything.agda Everything.agdai
    '';

    meta = { };
  }).overrideAttrs (drv:
    let
      basedep = agda.withPackages (_: [ self.base ]);
    in
    {
      buildInputs = [ basedep ];
    });

  agdaPkgs = agdaPackages.overrideScope (final: prev: {
    agda2hs = self;
  });

  serene-agda-deps = agdaPackages: (with agdaPackages; [
    standard-library
    self.base
    self.containers
  ]);

  serene-agda = self.agdaPkgs.agda.withPackages self.serene-agda-deps;

  library-file = self.agdaPkgs.mkLibraryFile (self.serene-agda-deps self.agdaPkgs);
  agda2hs' = writeScriptBin "agda2hs" ''
    #! ${stdenv.shell}

    ${hpkgs.agda2hs}/bin/agda2hs --with-compiler=${hpkgs.ghc}/bin/ghc --library-file=${self.library-file} "$@"
  '';

  agda2hsConfig = ./agda2hs.config.yml;

  # My wrapper to make calling agda2hs easier
  agdaCompile = writeScriptBin "a2hs" ''
    #! ${stdenv.shell}

    ${self.agda2hs'}/bin/agda2hs --config=${self.agda2hsConfig} -o src/generated_haskell "$@"
  '';

  agda' = agda.withPackages (p: [ p.standard-library ]);
  agdaGHC = writeScriptBin "a2ghc" ''
    #! ${stdenv.shell}

    ${self.agda'}/bin/agda --compile-dir=./src/generated_haskell --ghc-dont-call-ghc --ghc-strict-data --ghc-strict "$@"
  '';
})
