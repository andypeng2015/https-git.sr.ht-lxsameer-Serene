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
project('serene', 'c', 'cpp',
  version : '0.1',
  meson_version : '>=1.1',
  default_options: [
    'c_std=c23',
    'cpp_std=c++20',
    # do a release (optimised) build by default
    'buildtype=debugoptimized',
    # turn off asserts etc. in release mode
    'b_ndebug=if-release',
    'warning_level=3',
    'werror=true',
    'b_lto=false',
    'b_lundef=false',
    'b_sanitize=address,undefined',
  ])

cc = meson.get_compiler('c')

# in debug mode we automatically enable leak checks
# also true for 'debugoptimized'
if get_option('debug')
    add_project_arguments('-DDEBUG_LEAK', language: [ 'c'])
endif


# C11 and general compile flags
c_args = [
  '-Wno-unused-parameter',
  '-Wwrite-strings',
  # The use of ad hoc "inheritance" in the libuv API may not be safe in the
  # presence of compiler optimizations that depend on strict aliasing.
  '-fno-strict-aliasing',
]

if cc.has_argument('-Wno-used-but-marked-unused')
  c_args += ['-Wno-used-but-marked-unused']
endif

if cc.has_argument('-Wtype-safety')
  c_args += ['-Wtype-safety']
endif

cpp_args = [
  '-fno-rtti',
  '-fno-builtin-strlen',
  # Dedicate a section to each function, so the linker can do a better
  # job on dead code elimination
  '-ffunction-sections',
  '-fdata-sections',
  '-v',
]

linker_args = []

if cc.has_link_argument('-fuse-ld=lld')
  linker_args += ['-fuse-ld=lld', '-Wl,--icf=all']
endif


add_project_link_arguments(linker_args, language: 'c')
add_project_link_arguments(linker_args, language: 'cpp')

# Add compile arguments
add_project_arguments(c_args, language : 'c')
add_project_arguments(cpp_args, language : 'cpp')

# if we're optimising (eg. release mode) we turn off cast checks and g_asserts
if get_option('optimization') not in ['0', 'g']
    add_project_arguments('-DG_DISABLE_CAST_CHECKS', language: ['c'])
    add_project_arguments('-DG_DISABLE_CHECKS', language: ['c'])
    add_project_arguments('-DG_DISABLE_ASSERT', language: ['c'])
endif

buildtype = get_option('buildtype')
if buildtype in ['debug', 'debugoptimized']
  add_project_arguments('-DSERENE_DEBUG=1', language : 'c')
  add_project_arguments('-DSERENE_DEBUG=1', language : 'cpp')
endif


pkg = import('pkgconfig')

# Dependencies
thread_dep = dependency('threads', static : false)

gc_dep = dependency(
  'BDWgc',
  modules : ['BDWgc::gc'],
  static : true,
  required : true,
  include_type: 'system',
)

# gc_dep = dependency(
#   'mps',
#   static : true,
#   required : true,
#   include_type: 'system',
# )

llvm_dep = dependency(
  'llvm',
  static :  false,
  method : 'config-tool',
  version : '>=20.0',
  modules : ['support', 'core', 'orcjit', 'target', 'asmprinter', 'codegen', 'x86']
)

# xml_dep = dependency(
#   'libxml-2.0',
#   method: 'pkg-config',
#   static : false,
#   required : true
# )

# uv_dep = dependency(
#   'libuv',
#   static: false,
#   include_type: 'system',
#   required : true,
# )


# Collect all dependencies
deps = [
  thread_dep,
  gc_dep,
  #uv_dep,
  llvm_dep,
]


#subdir('src/lscz')
subdir('src/runtime')
if get_option('with-tests').enabled()
  subdir('tests')
endif

if get_option('with-benchmarks').enabled()
  subdir('benchmarks')
endif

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
  'LLVM'              : llvm_dep.name(),
  'LLVM version'      : llvm_dep.version(),
  #'libuv'             : uv_dep.version(),
  # 'Allocator'         : allocator_dep.name(),
  # 'Allocator Version' : allocator_dep.version(),
}, section: 'Dependencies')
