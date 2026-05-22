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
project('serene', 'c', 'cpp',
        version: files('.version')[0],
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

version = meson.project_version()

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
thread_dep = dependency('threads')


llvm_dep = dependency(
  'llvm',
  static :  false,
  method : 'config-tool',
  version : '>=20.0',
  modules : ['support', 'core', 'orcjit', 'target', 'asmprinter', 'codegen', 'x86']
)


mps_dep = dependency('mps',
  static : true,
  required : true,
  include_type: 'system',
  method : 'pkg-config'
)

readline_dep = dependency(
  'readline',
  # TODO: build a static readline
  # static : true,
  include_type: 'system',
  required : true,
)


# Collect all dependencies
deps = [
  thread_dep,
  llvm_dep,
  mps_dep,
]

include_directories('.')

conf_data = configuration_data()
conf_data.set('SERENE_VERSION', '"@0@"'.format(version))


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
  'rt/pairs.c',
  'rt/keywords.c',
  'rt/seqs.c',
  'rt/maps.c',
  'rt/sets.c',
  'rt/print.c',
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

pkg.generate(
  runtime,
  name: 'serene.runtime',
  version: version,
)

chaos_files = files(
  'chaos/reader.c',
)

libchaos = static_library(
  'libchaos',
  runtime_files,
  chaos_files,
  install : true,
  dependencies: deps,
  include_directories: runtime_include_path,
)

chaos = executable(
  'chaos',
  'chaos/main.c',
  link_with: libchaos,
  include_directories: runtime_include_path,
)

pkg.generate(
  libchaos,
  name: 'serene.runtime',
  version: version,
)

if get_option('with-tests').enabled()
  subdir('tests')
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
  'LLVM'              : llvm_dep.name(),
  'mps'               : mps_dep,
  'readline'          : readline_dep,
  'LLVM version'      : llvm_dep.version(),
}, section: 'Dependencies')
