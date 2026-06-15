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

# Build a program against an installed libserene.runtime. Configure with the
# install prefix's pkgconfig dir on PKG_CONFIG_PATH, e.g.
#   PKG_CONFIG_PATH=/usr/local/lib/pkgconfig meson setup build
#   meson compile -C build
project(
  'serene-usage-meson',
  'c',
  # The runtime's public headers use C23 attributes.
  default_options : ['c_std=c23'],
)

# Resolved through pkg-config (serene.runtime.pc). It carries the include path,
# -DSRN_WITH_SERENE when the runtime was built with the Serene layer, and the
# transitive link libraries.
serene_runtime = dependency('serene.runtime')

executable('hello', 'hello.c', dependencies : serene_runtime)
