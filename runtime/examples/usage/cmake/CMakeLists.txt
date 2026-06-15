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

# Build a program against an installed libserene.runtime. Point CMake at the
# install prefix's pkgconfig dir, e.g.
#   PKG_CONFIG_PATH=/usr/local/lib/pkgconfig cmake -S . -B build
#   cmake --build build
cmake_minimum_required(VERSION 3.21)
project(serene_usage_cmake C)

# The runtime's public headers use C23 attributes.
set(CMAKE_C_STANDARD 23)
set(CMAKE_C_STANDARD_REQUIRED ON)

# serene.runtime is found via pkg-config; the imported target carries its
# include path, cflags (incl. -DSRN_WITH_SERENE when built with the Serene
# layer), and transitive libraries.
find_package(PkgConfig REQUIRED)
pkg_check_modules(SERENE_RUNTIME REQUIRED IMPORTED_TARGET serene.runtime)

add_executable(hello hello.c)
target_link_libraries(hello PRIVATE PkgConfig::SERENE_RUNTIME)
