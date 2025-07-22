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
executable(
  'lsc0',
  'main.c',
  dependencies : deps,
  #link_args : static_link_args,
  install : true
)

executable(
  'lsc0-repl',
  'cwalk/cwalk.c',

  'lsc0-repl.c',
  dependencies : deps,
  #link_args : static_link_args,
  install : true
)

conf_data = configuration_data()
conf_data.set('HAVE_JEMALLOC', 1)
conf_data.set('HAVE_BOEHM_GC', 1)
conf_data.set('VERSION', '"@0@"'.format(meson.project_version()))

configure_file(
  input : 'config.h.in',
  output : 'config.h',
  configuration : conf_data
)

include_directories('.')
