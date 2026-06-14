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
#
# Generates the HTML API reference for the lscz2 (Idris2) compiler via
# `idris2 --mkdoc`. The idris2 toolchain is passed in from the flake's idris2
# input so it matches the dev/build toolchain.
{ stdenv
, idris2
, cmark
}:
stdenv.mkDerivation {
  name = "serene-lscz-docs";

  src = ./..;

  nativeBuildInputs = [ idris2 cmark ];

  buildPhase = ''
    runHook preBuild
    idris2 --mkdoc lscz.ipkg

    # `idris2 --mkdoc` ignores the package `readme`, so render README.md and
    # splice it into the top of the generated index (just inside .container,
    # above the namespace list).
    {
      echo '<section class="readme">'
      cmark README.md
      echo '</section>'
      echo '<br/><hr><br/>'
    } > readme-block.html
    awk -v rf=readme-block.html '
      /<div class="container">/ && !done {
        m = "<div class=\"container\">"
        i = index($0, m)
        print substr($0, 1, i + length(m) - 1)
        while ((getline line < rf) > 0) print line
        print substr($0, i + length(m))
        done = 1; next
      }
      { print }
    ' build/docs/index.html > build/docs/index.html.new
    mv build/docs/index.html.new build/docs/index.html

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r build/docs/. $out/
    runHook postInstall
  '';
}
