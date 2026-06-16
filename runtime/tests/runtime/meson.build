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

# Shared by the normal and the ThreadSanitizer test binaries, so the two cannot
# drift.
test_c_args = [
  '-DSERENE_TESTS',
  '-g3',
  '-O2',
  '-fno-omit-frame-pointer',
]
test_link_args = [
  '-Wl,--no-gc-sections',
  '-Wl,--no-as-needed',
]
test_incs = [runtime_include_path, '../include/', '.']

runtime_tests = executable(
  'runtime-tests',
  test_files,
  runtime_files,
  c_args: test_c_args,
  dependencies: deps,
  link_args: test_link_args,
  include_directories: test_incs,
  install: false,
  override_options: ['b_lto=false'],
)

# A ThreadSanitizer-instrumented copy of the test binary, built alongside the
# AddressSanitizer one so every build produces both. TSan cannot be combined with
# the project's default AddressSanitizer build, so this target overrides
# b_sanitize for itself alone. Run it as runtime-tests-tsan.
#
# Clang only: GCC's ThreadSanitizer cannot instrument the standalone
# `atomic_thread_fence` calls in the work-stealing deque (it errors with -Wtsan),
# while Clang's TSan supports them. This is a development-only target, so building
# it under Clang is enough.
if cc.get_id() == 'clang'
  runtime_tests_tsan = executable(
    'runtime-tests-tsan',
    test_files,
    runtime_files,
    c_args: test_c_args,
    dependencies: deps,
    link_args: test_link_args,
    include_directories: test_incs,
    install: false,
    override_options: ['b_lto=false', 'b_sanitize=thread'],
  )
endif
