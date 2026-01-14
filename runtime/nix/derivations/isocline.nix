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
{ stdenv, cmake, ninja, fetchFromGitHub }:
stdenv.mkDerivation {
  name = "isocline";
  version = "1.0.9";
  src = fetchFromGitHub {
    owner = "daanx";
    repo = "isocline";
    rev = "v1.0.9";
    hash = "sha256-9hMvXa9+7XtB2pMQ3mQYccdM0wyscUooMpBwDoh1DiA=";
  };

  outputs = [ "out" "dev" ];
  nativeBuildInputs = [ cmake ninja ];
  cmakeFlags = [ "-DIC_USE_CXX=OFF" ];

  installPhase = ''
    mkdir -p $out/lib
    mkdir -p $dev/lib/pkgconfig
    cp -v libisocline.a $out/lib/
    cp -rv $src/include $dev/

    cat > $dev/lib/pkgconfig/isocline.pc << EOF
    prefix=${placeholder "out"}
    libdir=${placeholder "out"}/lib
    includedir=${placeholder "dev"}/include

    Name: isocline
    Description: Readline replacement
    Version: 1.0.9
    URL: https://github.com/daanx/isocline
    Libs: -L${placeholder "out"}/lib -lisocline
    Libs.private:
    Cflags: -I${placeholder "dev"}/include
    EOF

  '';
}
