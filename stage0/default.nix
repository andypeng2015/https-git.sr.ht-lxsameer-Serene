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
{ lib, stdenv, version, tinygo, wamr, wabt, writeScriptBin }:
lib.fix (self: {

  # This build helper is meant to be run frome the stage0 directory
  build-lscz = writeScriptBin "build-lscz" ''
    #! ${stdenv.shell}
    set -ex

    ${tinygo}/bin/tinygo build -target=wasi -o lscz.wasm -scheduler=none --no-debug -opt=2 -ldflags="-X 'main.Version=${version}'" .
    ${wabt}/bin/wasm-strip lscz.wasm
  '';
  nativeBuildInputs = [ tinygo wamr wabt self.build-lscz ];
})
