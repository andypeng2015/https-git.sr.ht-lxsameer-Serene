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
 Reactor backend interface (internal).

 A backend is the kernel mechanism that realises the completion-based reactor
 contract: epoll, or io_uring backends on Linux, kqueue or IOCP and so on. Each
 backend lives in its own platform-specific file under rt/reactor/backend/ and
 exposes a single vtable instance. The reactor core selects one at activation by
 the first whose `init` succeeds. This header is internal to the runtime and is
 not installed.
*/

#pragma once

#include <stdbool.h>
#include <stdint.h>

#include "serene/rt/reactor.h"

/// One kernel mechanism behind the reactor contract. The reactor core drives
/// these on the reactor thread; a backend never knows about fibers.
typedef struct srn_reactor_backend_t {
  /// A short name for diagnostics, for example "epoll".
  const char *name;
  /// Initialize the backend. Returns false when it is unavailable on this
  /// platform or kernel, so the core can try the next backend.
  bool (*init)(srn_reactor_t *reactor);

  /// Clean up after the backend.
  void (*shutdown)(srn_reactor_t *reactor);

  /// Hand one request to the backend (arm a descriptor). The `channel` is
  /// recorded so the eventual completion is posted back to the right queue.
  /// Only descriptor operations reach a backend; the core handles SRN_IO_NOP
  /// and SRN_IO_SLEEP itself.
  void (*submit)(srn_reactor_t *reactor, srn_channel_id_t channel,
                 const srn_io_request_t *request);

  /// Wait up to `timeout_ns` nanoseconds for events and post any completions; a
  /// negative timeout waits indefinitely. Returns on an event, on the timeout,
  /// or when `wake` is called.
  void (*wait)(srn_reactor_t *reactor, int64_t timeout_ns);

  /// Break a concurrent `wait` out of its sleep, from any thread. This is the
  /// nudge a submission sends so the reactor thread picks the work up.
  void (*wake)(srn_reactor_t *reactor);
} srn_reactor_backend_t;

/// The epoll backend. Defined only on Linux (rt/reactor/backend/epoll.c).
extern const srn_reactor_backend_t srn_reactor_backend_epoll;
