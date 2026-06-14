# Serene Programming Language
#
# Copyright (c) 2019-2026 Sameer Rahmani <lxsameer@gnu.org>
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
#
# Builds the Serene website: a static Zola landing page with the generated
# runtime (Doxygen) and compiler (Idris2) API references and the typeset
# language report (Typst) mounted alongside it.
{ lib
, stdenv
, version
, runCommand
, zola
, tailwindcss_4
, callPackage
, wrangler
, writeShellApplication
, api-docs
, idris-docs
, ...
}:
let
  report = callPackage ./spec {
    inherit version;
  };
in
lib.fix (self: {
  inherit report;

  landing = stdenv.mkDerivation {
    pname = "serene-landing";
    inherit version;
    src = ./web;

    nativeBuildInputs = [ zola tailwindcss_4 ];
    buildPhase = ''
      runHook preBuild
      # Compile the Tailwind stylesheet (scanning the templates) into the static
      # tree before Zola copies it. The result is plain CSS, no runtime JS.
      mkdir -p static/css
      tailwindcss --input css/app.css --output static/css/style.css --minify
      zola build --output-dir public
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r public/. $out/
      runHook postInstall
    '';
  };

  website = runCommand "serene-website-${version}" { } ''
    mkdir -p $out/docs/runtime/api $out/docs/lscz
    cp -r ${self.landing}/. $out/
    cp -r ${api-docs}/. $out/docs/runtime/api
    cp -r ${idris-docs}/. $out/docs/lscz/
    cp ${report}/serene-report.pdf $out/serene-report.pdf
  '';

  # `nix run .#deploy` publishes the working-tree build to Cloudflare Pages.
  # May require an interactive `wrangler login` (or CLOUDFLARE_API_TOKEN).
  deploy = writeShellApplication {
    name = "deploy-docs";
    runtimeInputs = [ self.website wrangler ];
    text = ''
      site="$(mktemp -d)"
      serene-build-site "$site"
      wrangler pages deploy --project-name serene-lang "$site"
    '';
  };
})
