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

# We don't use `meson tests`

test_files = files(
  'main.c'
)

runtime_tests = executable(
  'runtime-tests',
  test_files,
  runtime_files,
  chaos_files,
  c_args: [
    # '-U_FORTIFY_SOURCE',
    # '-D_FORTIFY_SOURCE=0',
    '-DSERENE_TESTS',
    '-g3',
    '-O2',
    '-fno-omit-frame-pointer',
  ],
  #link_with: [runtime],
  dependencies: deps,
  link_args: [
    '-Wl,--no-gc-sections',
    '-Wl,--no-as-needed',
  ],
  include_directories: [runtime_include_path, '../include/', '.'],
  install: false,
  override_options: ['b_lto=false'],
)
