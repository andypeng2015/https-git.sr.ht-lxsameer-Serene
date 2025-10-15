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

runtime_include_path = include_directories('.')

runtime = static_library(
  'serene.runtime',
  'value.c',
  'abi.c',
  'expressions.c',
  'jit.c',
  'context.c',
  'gc.c',
  'utils.c',
  'seq.c',
  'errors.c',
  install : true,
  dependencies: [gc_dep, llvm_dep],
  include_directories: runtime_include_path,
)

include_directories('.')

conf_data = configuration_data()
conf_data.set('SERENE_VERSION', '@0@'.format(meson.project_version()))

configure_file(
  input : 'config.h.in',
  output : 'config.h',
  configuration : conf_data
)

#runtime_include_path = include_directories('.')
