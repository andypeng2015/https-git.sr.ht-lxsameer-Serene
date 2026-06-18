/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This library is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this library.  If not, see <https://www.gnu.org/licenses/>.
 */

/** @file
 Internal reactor backend interface.

 A backend is a set of functions that realises the completion based reactor
 contract: epoll, or io_uring backends on Linux, kqueue or IOCP and so on. Each
 backend lives in its own platform specific file under `rt/reactor/backend/` and
 exposes a single vtable instance. The reactor core selects one at activation.
*/

#pragma once

#include <stdbool.h>

#include "serene/rt/reactor.h"

/** One async system behind the reactor contract. The reactor core drives
these on the reactor thread.
 */
typedef struct srn_reactor_backend_t {
  /// A short name for diagnostics, for example "epoll".
  const char *name;

  /// Initialize the backend in the given `reactor`. Returns false when it is
  /// unavailable on this platform or kernel, so the core can try other
  /// backends.
  bool (*init)(srn_reactor_t *reactor);

  /// Clean up after the backend.
  void (*shutdown)(srn_reactor_t *reactor);
} srn_reactor_backend_t;
