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


runtime = static_library(
  'serene.jit',
  'jit.c',
  link_args: [],
  link_with: [
    runtime,
  ],
  install : true,
  dependencies : [
    gc_dep,
    llvm_dep,
  ],
)

include_directories('.')

conf_data = configuration_data()
conf_data.set('SERENE_VERSION', '@0@'.format(meson.project_version()))

configure_file(
  input : 'jit_config.h.in',
  output : 'jit_config.h',
  configuration : conf_data
)

include_directories('.')
