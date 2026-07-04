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

# GCC flags comparing a `[[gnu::nonnull]]` argument to null (-Wnonnull-compare),
# but the runtime deliberately keeps a defensive PANIC_IF_NULL guard on such
# parameters. Clang does not warn here, so this is GCC-only.
#
# We need to check those null values, since we will reach out to the runtime
# code via a JITed code paths, so the compiler directives won't help
# us there.
if cc.get_id() == 'gcc'
  c_args += ['-Wno-nonnull-compare']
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

# Whether to build the Serene language layer (value model, ABI, JIT, namespaces,
# keywords) on top of the substrate. When off, the library is just the substrate
# (memory manager, fibers, data structures) and needs no LLVM.
serene_enabled = get_option('with-serene').allowed()
if serene_enabled
  add_project_arguments('-DSRN_WITH_SERENE', language: ['c', 'cpp'])
endif

# Dependencies
deps = []

# LLVM backs the JIT and the value model, so it is pulled in only for the Serene
# language layer.
if serene_enabled
  llvm_dep = dependency(
    'llvm',
    static :  false,
    method : 'config-tool',
    version : '>=20.0',
    modules : ['support', 'core', 'orcjit', 'target', 'asmprinter', 'codegen', 'x86']
  )
  deps += llvm_dep
endif

# readline_dep = dependency(
#   'readline',
#   # TODO: build a static readline
#   # static : true,
#   include_type: 'system',
#   required : true,
# )

# # io_uring, via liburing -- Linux only. It is the preferred reactor backend on
# # Linux. Other platforms use a different backend (kqueue, IOCP), so liburing is
# # only required, and only linked, on Linux.
# if host_machine.system() == 'linux'
#   uring_dep = dependency('liburing', method: 'pkg-config')
#   deps += uring_dep
# endif

include_directories('.')

conf_data = configuration_data()
conf_data.set('SERENE_VERSION', '"@0@"'.format(version))


configure_file(
  output : 'config.h',
  configuration : conf_data
)

runtime_include_path = include_directories('.')

# Substrate: memory manager, fibers, data structures, the engine/context
# backbone, and utils. No value model, no LLVM. Always built.
runtime_files = files(
  'rt/configuration.c',
  'rt/engine.c',
  'rt/context.c',
  'rt/errors.c',
  'rt/impl/seq.c',
  'rt/impl/hashmap.c',
  'rt/impl/spsc_ring.c',
  'rt/impl/pqmh.c',
  'rt/mm/default.c',
  'rt/fiber/fiber.c',
  'rt/fiber/scheduler.c',
  'rt/fiber/io.c',
  'rt/fiber/platform/stack_posix.c',
  'rt/reactor/reactor.c',
  'rt/reactor/backend/epoll.c',
  'utils.c',
)

# Serene language layer: the value model, ABI, JIT, namespaces, keywords. Built
# only when with-serene is enabled.
if serene_enabled
  runtime_files += files(
    'rt/abi.c',
    'rt/namespaces.c',
    'rt/strings.c',
    'rt/symbols.c',
    'rt/protocols.c',
    'rt/core.c',
    'rt/lists.c',
    'rt/keywords.c',
    'rt/seqs.c',
    'rt/maps.c',
    'rt/print.c',
    'jit/jit.c',
  )
endif


# Platform and architecture specific implementations. Each file carries an
# in-source target-macro guard (__linux__, __unix__/__APPLE__, __x86_64__, ...),
# so the ones that do not match the target compile to empty translation units.
# The whole set is therefore listed unconditionally: the same sources can be
# handed to a cross compiler and only the files matching the target emit
# symbols. New backends and architectures (kqueue.c, iocp.c, thread_win32.c,
# ctx_aarch64.c, switch_aarch64.S and so on) join the lists here.
runtime_files += files(
  # OS-thread backend (mutex/cond/thread).
  'rt/fiber/platform/thread_posix.c',
  # Context switch: srn_fiber_swap/srn_fiber_trampoline plus srn_fiber_ctx_make.
  'rt/fiber/arch/switch_x86_64.S',
  'rt/fiber/arch/ctx_x86_64.c',
)

thread_dep = dependency('threads')
deps += thread_dep


runtime = static_library(
  'serene.runtime',
  runtime_files,
  install : true,
  dependencies: deps,
  include_directories: runtime_include_path,
)

# Install the public headers so a consumer can `#include "serene/rt/..."`. They
# land under ${includedir}/serene, which the pkg-config Cflags point at.
install_subdir(
  'serene',
  install_dir : get_option('includedir'),
)

# `SRN_WITH_SERENE` changes the srn_engine_t layout and gates parts of the public
# API in the installed headers, so a consumer MUST compile with the same setting
# the library was built with. Export it from the package when the layer is on.
serene_pc_cflags = serene_enabled ? ['-DSRN_WITH_SERENE'] : []

pkg.generate(
  runtime,
  name : 'serene.runtime',
  description : 'Serene runtime',
  version : version,
  extra_cflags : serene_pc_cflags,
)

# AddressSanitizer-instrumented variant of the runtime, compiled with ASan
# regardless of the global b_sanitize option. Link this (instead of the plain
# runtime) into a user's program when that program is built with ASan: the fiber
# context switch carries __sanitizer_*_switch_fiber annotations (rt/fiber/fiber.c)
# that exist only when the runtime itself is compiled with -fsanitize=address, so
# an ASan program must link an ASan-built runtime or every fiber switch desyncs
# the sanitizer.
if get_option('asan-runtime').enabled()
  asan_args = ['-fsanitize=address', '-fno-omit-frame-pointer']
  runtime_asan = static_library(
    'serene.runtime.asan',
    runtime_files,
    install : true,
    dependencies: deps,
    include_directories: runtime_include_path,
    c_args : asan_args,
  )

  pkg.generate(
    runtime_asan,
    name : 'serene.runtime.asan',
    description : 'AddressSanitizer-instrumented Serene runtime. Link into ASan-built programs.',
    version : version,
    extra_cflags : serene_pc_cflags,
  )
endif

# chaos_files = files(
#   'chaos/reader.c',
# )

# libchaos = static_library(
#   'libchaos',
#   runtime_files,
#   chaos_files,
#   install : true,
#   dependencies: deps,
#   include_directories: runtime_include_path,
# )

# chaos = executable(
#   'chaos',
#   'chaos/main.c',
#   link_with: libchaos,
#   include_directories: runtime_include_path,
# )

# pkg.generate(
#   libchaos,
#   name: 'serene.runtime',
#   version: version,
# )

if get_option('with-tests').enabled()
  subdir('tests')
endif

if get_option('with-examples').enabled()
  subdir('examples/fibers')
endif

# -----------------------------------------------------------------------------
# Static and dynamic analysis targets
# -----------------------------------------------------------------------------
# scan-build (the Clang static analyzer) and clang-tidy targets are generated by
# meson on their own, because a .clang-tidy file is present and both tools are on
# PATH. Run them with:
#   meson compile -C <build> scan-build
#   meson compile -C <build> clang-tidy        # or clang-tidy-fix
# cppcheck and valgrind are wired below.

# cppcheck: a third static lens, complementing clang-tidy and scan-build. It
# reads the compiler database, so it sees the real include paths and defines.
cppcheck = find_program('cppcheck', required: false)
if cppcheck.found()
  run_target(
    'cppcheck',
    command: [
      cppcheck,
      '--project=' + (meson.project_build_root() / 'compile_commands.json'),
      '--enable=warning,performance,portability',
      '--inline-suppr',
      '--quiet',
      '--error-exitcode=1',
      # third_party is vendored; do not lint it.
      '--suppress=*:*third_party*',
    ],
  )
endif

# valgrind (memcheck) over the test binary. It cannot run on a sanitized build,
# so this target exists only when the build has no sanitizer
# (`meson setup -Db_sanitize=none ...`). Note also that fiber stacks are mmap'd
# and switched in hand-written asm, so without VALGRIND_STACK_REGISTER
# annotations in the fiber code valgrind reports spurious stack-switch errors.
# ASan + UBSan (default) and TSan (runtime-tests-tsan) are the primary dynamic
# checks; this is a secondary cross-check.
valgrind = find_program('valgrind', required: false)
if valgrind.found() and get_option('with-tests').enabled() and get_option(
  'b_sanitize',
) == 'none'
  run_target(
    'valgrind',
    command: [
      valgrind,
      '--leak-check=full',
      '--errors-for-leak-kinds=definite',
      '--error-exitcode=1',
      runtime_tests,
    ],
  )
endif

# TODO: Add a custom target to use clang-doc or doxygen to generate the docs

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
  'Serene layer'      : serene_enabled,
  'pthread'           : thread_dep,
}, section: 'Dependencies')

if serene_enabled
  summary({
    'LLVM'            : llvm_dep.name(),
    'LLVM version'    : llvm_dep.version(),
  }, section: 'Dependencies')
endif
