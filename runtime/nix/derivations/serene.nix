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
, meson
, ninja
, cmake
, pkg-config
, version
, llvmPackages
, buildSerene ? true
}:
stdenv.mkDerivation {
  inherit version;
  pname = "serene-runtime";

  src = ./../..;

  nativeBuildInputs = [
    meson
    ninja
    cmake
    pkg-config
  ] ++ lib.optionals buildSerene [
    llvmPackages.libllvm
  ];

  buildInputs = lib.optionals buildSerene [
    llvmPackages.libllvm
    llvmPackages.llvm
  ];

  mesonFlags = [
    "-Dprefer_static=false"
    "-Dstrip=true"
    "-Db_pie=true"
    "-Db_sanitize=none"
    "-Db_lundef=true"
    "-Db_coverage=false"
    "-Db_pgo=off"
    "-Db_lto_mode=thin"
    "-Dwith-tests=enabled"
    "-Dwith-examples=enabled"
    "-Dwith-serene=${if buildSerene then "enabled" else "disabled"}"
  ];
}
