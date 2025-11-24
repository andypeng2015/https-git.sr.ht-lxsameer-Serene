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
  'rt/value.c',
  'rt/abi.c',
  'rt/engine.c',
  'rt/expressions.c',
  'rt/context.c',
  'rt/errors.c',
  'rt/impl/seq.c',
  'rt/impl/hashmap.c',
  'rt/mm/default.c',
  'jit/jit.c',
  'gc/gc.c',
  'utils.c',

  install : true,
  dependencies: [gc_dep, llvm_dep],
  include_directories: runtime_include_path,
)

alias_target('runtime', runtime)

include_directories('.')

conf_data = configuration_data()
conf_data.set('SERENE_VERSION', '"@0@"'.format(meson.project_version()))


configure_file(
  output : 'config.h',
  configuration : conf_data
)
