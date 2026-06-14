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
, graphviz
, doxygen
, doxygen-awesome-css
, dejavu_fonts
, makeFontsConf
, version
}:
let
  fontsConf = makeFontsConf {
    fontDirectories = [
      dejavu_fonts
    ];
  };
in
stdenv.mkDerivation (final: {
  pname = "serene-runtime-docs";
  inherit version;

  src = ./..;

  nativeBuildInputs = [ doxygen graphviz ];

  buildPhase = ''
    runHook preBuild
    cp "${fontsConf}" fonts.conf
    export FONTCONFIG_FILE="$PWD/fonts.conf"
    export XDG_CACHE_HOME="$PWD/.cache"
    mkdir -p $PWD/.cache

    # Doxygen is so dump, it needs hand holding finding
    # the source files
    export SERENE_VERSION=${version};
    export SERENE_SRC=${final.src};

    # The Doxyfile references the theme at ./doxygen-awesome-css; supply it.
    cp -r ${doxygen-awesome-css}/share/doxygen-awesome-css ./doxygen-awesome-css
    doxygen Doxyfile
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r doxy-out/html/. $out/
    runHook postInstall
  '';
})
