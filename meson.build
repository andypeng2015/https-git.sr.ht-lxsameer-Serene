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
project('serene', 'c',
  version : '0.1',
  meson_version : '>=1.1',
  default_options: [
    'c_std=c23',
    # do a release (optimised) build by default
    'buildtype=debugoptimized',
    # turn off asserts etc. in release mode
    'b_ndebug=if-release',
    'warning_level=3',
    'werror=true',

    # We want static linking only
    #'default_library=static',
    #'prefer_static=true',
    'b_lto=true',
    'b_lundef=false',
    'b_sanitize=address,undefined',
  ])

# if we're optimising (eg. release mode) we turn off cast checks and g_asserts
if get_option('optimization') not in ['0', 'g']
    add_project_arguments('-DG_DISABLE_CAST_CHECKS', language: ['c'])
    add_project_arguments('-DG_DISABLE_CHECKS', language: ['c'])
    add_project_arguments('-DG_DISABLE_ASSERT', language: ['c'])
endif

# in debug mode we automatically enable leak checks
# also true for 'debugoptimized'
if get_option('debug')
    add_project_arguments('-DDEBUG_LEAK', language: [ 'c'])
endif

cc = meson.get_compiler('c')

# C11 and general compile flags
c_args = [
  '-Wno-unused-parameter',
  '-Wshadow',
  '-Wwrite-strings',
  '-Wno-used-but-marked-unused',
]

# Add compile arguments
add_project_arguments(c_args, language : 'c')

pkg = import('pkgconfig')

# Dependencies
thread_dep = dependency('threads', static : true)

gc_dep = dependency(
  'BDWgc',
  modules: ['BDWgc::gc'],
  static : true,
  required : true,
  include_type: 'system',
)

uthash_inc = include_directories(get_option('uthash-prefix') + '/include')
uthash_dep = declare_dependency(include_directories : uthash_inc)

# readline_dep = dependency(
#   'readline',
#   # TODO: build a static readline
#   # static : true,
#   include_type: 'system',
#   required : true,
# )

isocline_dep = dependency(
  'isocline',
  static : true,
  include_type: 'system',
  required : true,
)

allocator_dep = dependency(
  'mimalloc',
  static : true,
  include_type: 'system',
  required : true,
)

# Collect all dependencies
deps = [
  thread_dep,
  uthash_dep,
  isocline_dep,
  gc_dep,
]


subdir('src/bootstrap')
summary({
  'C standard'        : get_option('c_std'),
  'Build type'        : get_option('buildtype'),
  'Disable asserts?'  : get_option('b_ndebug'),
  'Warning level'     : get_option('warning_level'),
}, section: 'Build Options')

# Linking & optimization
summary({
  'Default library'   : get_option('default_library'),
  'Prefer static'     : get_option('prefer_static'),
  'Link‑time opt.'    : get_option('b_lto'),
  'Sanitizers'        : get_option('b_sanitize'),
}, section: 'Linking & Optimization')

# Compiler details
summary({
  'Compiler ID'       : cc.get_id(),
  'Compiler version'  : cc.version(),
}, section: 'Compiler')

# Dependencies
summary({
  'pthread'           : thread_dep,
  'GC'                : gc_dep.name(),
  'GC version'        : gc_dep.version(),
  'Allocator'         : allocator_dep.name(),
  'Allocator Version' : allocator_dep.version(),
  'isocline'          : isocline_dep,
  'uthash'            : uthash_dep,
}, section: 'Dependencies')
