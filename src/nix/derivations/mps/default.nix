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
{ stdenv, pkg-config, mps }:
let
  mps' = mps.overrideAttrs
    (drv: {
      patches = [ ./mps.patch ];
    });
in
stdenv.mkDerivation {
  name = "mps-pkgconfig";
  version = "1.118";
  nativeBuildInputs = [ pkg-config ];
  outputs = [ "out" "dev" ];

  # No source
  unpackPhase = "true";
  buildPhase = ''
    mkdir -p $out/
    mkdir -p $dev/lib/pkgconfig/
    cp -rv ${mps'}/lib* $out/lib/
    cp -rv ${mps'}/bin $out/
    cp -rv ${mps'}/include $dev/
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
}
