# Serene Programming Language
#
# Copyright (c) 2019-2025 Sameer Rahmani <lxsameer@gnu.org>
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
{ stdenv
, version
, python3
, fetchurl
, python3Packages
, writeShellApplication
, wrangler
, ...
}:
let
  mkdocs-glightbox = python3Packages.buildPythonPackage rec {
    pname = "mkdocs-glightbox";
    version = "0.4.0";
    src = fetchurl {
      url = "https://files.pythonhosted.org/packages/c1/72/b0c2128bb569c732c11ae8e49a777089e77d83c05946062caa19b841e6fb/mkdocs_glightbox-0.4.0-py3-none-any.whl";
      sha256 = "1kvc02nf4yqfmg5w7y29mag9jk69xbba4vn018wbfgjxwzp7n470";
    };
    format = "wheel";
    doCheck = false;
    buildInputs = [ ];
    checkInputs = [ ];
    nativeBuildInputs = [ ];
    propagatedBuildInputs = [ ];
  };

  py = python3.withPackages (p: [
    p.mkdocs-material
    p.mike
    p.mkdocs-git-revision-date-localized-plugin
    mkdocs-glightbox
  ]);
in
rec {
  deploy = writeShellApplication {
    name = "deploy-docs";
    runtimeInputs = [ wrangler ];

    text = ''
      #!${stdenv.shell}
      ${wrangler}/bin/wrangler pages deploy --project-name serene-lang ${docs}/docs
    '';
  };
  docs = stdenv.mkDerivation
    {
      inherit version;
      pname = "serene-website";
      src = ./..;
      nativeBuildInputs = [ py ];

      buildPhase = ''
        mkdir -p $out
        mkdocs build
      '';

      installPhase = ''
        cp -rv build/docs/ $out/
      '';
    }

    }
