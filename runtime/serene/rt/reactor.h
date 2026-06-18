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
 Reactor overview

 The reactor is in charge of all the IO in the runtime.

 It is completion based and modeled after
 [io_uring](https://man7.org/linux/man-pages/man7/io_uring.7.html); a submission
 describes a whole request, and a completion reports its result. The reactor
 utilizes different backends for different platforms.
 A readiness backend such as epoll performs the transfer itself when the
 descriptor signals readiness and posts the finished result, so the contract is
 the common subset every platform can honour.

 A worker and the reactor talk through a channel: a channel is a pair of
 submission queue (SQ) and a completion queue (CQ), a SQ carrying
 requests toward the reactor and a CQ carrying results back. There
 is one channel per worker. The reactor owns every channel; a worker holds only
 the channel id and never touches a raw queue.

 Each request carries `fiber_data`, an opaque token the reactor round-trips
 untouched: it rides in on the submission and comes back out on the completion,
 and is how a finished result finds the fiber that was waiting.
*/

#pragma once

#include <stddef.h>

typedef struct srn_engine_t srn_engine_t;
typedef struct srn_reactor_backend_t srn_reactor_backend_t;

/// The implementation is internal to the runtime
typedef struct srn_reactor_t srn_reactor_t;

// -----------------------------------------------------------------------------
// Lifecycle
// -----------------------------------------------------------------------------
/// Allocate the IO reactor from the engine.
[[nodiscard]] [[gnu::nonnull(1)]] srn_reactor_t *
srn_reactor_init(srn_engine_t *engine);

/// Tear the reactor down: stop and join the reactor thread and release its
/// channels.
[[gnu::nonnull(1)]] void srn_reactor_shutdown(srn_reactor_t *reactor);
