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

# Standalone fiber example programs. Each source is a complete program with its
# own main, built into its own executable named after the file. They link the
# runtime static library built by the parent meson.build and inherit the same
# dependencies and include path.
#
# The executables are named fiber_example.<stem>, so 01_hello.c becomes
# fiber_example.01_hello. They are not installed.
fiber_examples = [
  '01_hello',
  '02_yield',
  '03_wait_for',
  '04_suspend_resume',
  '05_parallel',
  '06_request_term',
]

# Reactor-backed examples (timers, async IO, graceful drain). The only backend
# so far is epoll, so these are gated to Linux like the reactor itself.
if host_machine.system() == 'linux'
  fiber_examples += [
    '07_sleep',
    '08_pipe',
    '09_tcp_echo',
    '10_drain',
    '11_tcp_ping_pong',
    '12_http_server',
  ]
endif

foreach example : fiber_examples
  executable(
    'fiber_example.' + example,
    example + '.c',
    link_with: runtime,
    dependencies: deps,
    include_directories: runtime_include_path,
    install: false,
  )
endforeach
