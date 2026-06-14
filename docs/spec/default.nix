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
{ stdenv
, source-sans-pro
, gyre-fonts
, makeFontsConf
, typst
, version

}:
let
  typst' = typst.withPackages (p: with p; [
    cetz
    codly
    codly-languages
    curryst
  ]);

  fontsConf = makeFontsConf {
    fontDirectories = [
      source-sans-pro
      gyre-fonts
    ];
  };

in
stdenv.mkDerivation {
  pname = "serene-report";
  inherit version;
  src = ./.;

  nativeBuildInputs = [ typst' source-sans-pro gyre-fonts ];
  buildInputs = [ typst' ];

  buildPhase = ''
    runHook preBuild
    # cp "${fontsConf}" fonts.conf
    export FONTCONFIG_FILE="$PWD/fonts.conf"
    export XDG_CACHE_HOME="$PWD/.cache"
    mkdir -p $PWD/.cache

    typst compile serene-report.typ --input serene_version=${version}
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp serene-report.pdf $out/
    runHook postInstall
  '';

}
