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

include_directories('.')

conf_data = configuration_data()
conf_data.set('SERENE_VERSION', '"@0@"'.format(meson.project_version()))


configure_file(
  output : 'config.h',
  configuration : conf_data
)

runtime_include_path = include_directories('.')

runtime_files = files(
  'rt/abi.c',
  'rt/engine.c',
  'rt/context.c',
  'rt/errors.c',
  'rt/namespaces.c',
  'rt/strings.c',
  'rt/symbols.c',
  'rt/protocols.c',
  'rt/core.c',
  'rt/impl/seq.c',
  'rt/impl/hashmap.c',
  'rt/mm/default.c',
  'jit/jit.c',
  'utils.c',

)

runtime = static_library(
  'serene.runtime',
  runtime_files,
  install : true,
  dependencies: deps,
  include_directories: runtime_include_path,
)

kernel_files = files(
  'rt/engine.c',
  'rt/context.c',
  'rt/errors.c',
  'rt/impl/seq.c',
  'rt/impl/hashmap.c',
  'rt/mm/default.c',
  'utils.c',
)

kernel = static_library(
  'serene.kernel',
  kernel_files,
  install : true,
  dependencies: deps,
  include_directories: runtime_include_path,
)

alias_target('runtime', runtime)
alias_target('kernel', runtime)
