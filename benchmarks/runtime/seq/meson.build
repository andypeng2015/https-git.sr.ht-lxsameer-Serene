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

# We don't use `meson tests`

runtime_tests = executable(
  'by_value_vs_ptr',
  'by_value_vs_ptr.c',
  c_args: [
    '-O2',
    '-g',
  ],
  link_with: [runtime],
  include_directories: [runtime_include_path,  '.'],
  install: false,
  override_options: ['b_lto=false'],
)
