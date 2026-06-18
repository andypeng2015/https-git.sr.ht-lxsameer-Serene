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
 It turns asynchronous operations -- timers and descriptor reads and writes --
 into completions, and hands each finished operation back to the fiber that was
 waiting on it. The reactor calls `srn_fiber_ready` (through a notify seam the
 scheduler supplies) when an awaited event arrives.

 The reactor is completion based and modeled after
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
#include <stdint.h>

typedef struct srn_engine_t srn_engine_t;

/// The reactor. Opaque; its layout is private to the reactor core.
typedef struct srn_reactor_t srn_reactor_t;

/// Names a channel, the per-worker submission/completion queue pair. Equal to
/// the worker number, so the scheduler maps one to the other directly.
typedef uint16_t srn_channel_id_t;

/// The operation a submission asks the reactor to perform.
typedef enum srn_io_op_t {
  /// Completes immediately with a zero result. Exercises the
  /// submit-and-complete
  /// path on its own, with no descriptor and no kernel mechanism.
  SRN_IO_NOP = 0,
  /// Wait out a deadline. Uses `deadline_ns`; no descriptor.
  SRN_IO_SLEEP,
  /// Read from a descriptor into `buf`. Uses `fd`, `buf`, `len`, `offset`.
  SRN_IO_READ,
  /// Write `buf` to a descriptor. Uses `fd`, `buf`, `len`, `offset`.
  SRN_IO_WRITE,
  /// Cancel one in-flight operation, named by its `fiber_data`.
  SRN_IO_CANCEL,
} srn_io_op_t;

/// A submission: one request a fiber places on its channel. The reactor copies
/// it into the submission queue, so the struct itself need not outlive the
/// call; a buffer it points at (`buf`) must stay valid until the operation
/// completes.
typedef struct srn_io_request_t {
  srn_io_op_t op;
  /// The descriptor for SRN_IO_READ and SRN_IO_WRITE; ignored otherwise.
  int fd;
  /// The transfer buffer for SRN_IO_READ and SRN_IO_WRITE.
  void *buf;
  /// The transfer length, in bytes, for SRN_IO_READ and SRN_IO_WRITE.
  size_t len;
  /// The file offset for SRN_IO_READ and SRN_IO_WRITE; -1 reads at the current
  /// position.
  int64_t offset;
  /// The wake deadline for SRN_IO_SLEEP, on the monotonic clock, in
  /// nanoseconds.
  uint64_t deadline_ns;
  /// Opaque token, round-tripped to the matching completion. The reactor never
  /// reads it. For SRN_IO_CANCEL it names the target operation.
  void *fiber_data;
} srn_io_request_t;

/// A completion: the result of one submission, echoed back on the channel.
typedef struct srn_io_completion_t {
  /// The `fiber_data` of the submission this completes.
  void *fiber_data;
  /// Bytes transferred, zero, or a negative errno on failure.
  int64_t result;
} srn_io_completion_t;

/// The seam the scheduler supplies so the reactor can announce that a channel
/// has completions, without the reactor knowing about workers or parking. The
/// reactor calls it after placing completions on `channel`; the scheduler wakes
/// that channel's worker if it is parked.
typedef void (*srn_reactor_notify_fn)(void *ctx, srn_channel_id_t channel);

/// Allocate the reactor from the engine. The reactor outlives every context and
/// fiber, so it is engine scoped. It does not run until it is activated.
[[nodiscard]] [[gnu::nonnull(1)]] srn_reactor_t *
srn_reactor_init(srn_engine_t *engine);

/// Bring the reactor up: allocate `nchannels` channels (one per worker) and
/// start the reactor thread. `notify` is called with `notify_ctx` whenever a
/// channel gains completions.
[[gnu::nonnull(1)]] void srn_reactor_activate(srn_reactor_t *reactor,
                                              srn_channel_id_t nchannels,
                                              srn_reactor_notify_fn notify,
                                              void *notify_ctx);

/// Tear the reactor down: stop and join the reactor thread and release its
/// channels. The reactor struct itself is engine scoped and is reclaimed with
/// the engine.
[[gnu::nonnull(1)]] void srn_reactor_shutdown(srn_reactor_t *reactor);

/// Place a request on `channel`'s submission queue and rouse the reactor.
[[gnu::nonnull(1, 3)]] void srn_reactor_submit(srn_reactor_t *reactor,
                                               srn_channel_id_t channel,
                                               const srn_io_request_t *request);

/// Drain up to `max` completions from `channel`'s completion queue into `out`,
/// returning how many were taken.
[[gnu::nonnull(1, 3)]] size_t srn_reactor_reap(srn_reactor_t *reactor,
                                               srn_channel_id_t channel,
                                               srn_io_completion_t *out,
                                               size_t max);

/// Drop the in-flight count by one. The consumer of a completion calls this
/// after it has finished acting on it (for fibers, after the waiting fiber is
/// readied), so that "in flight" reaches zero only once every result has been
/// both produced and handled.
[[gnu::nonnull(1)]] void srn_reactor_op_done(srn_reactor_t *reactor);

/// Whether the reactor has no operations in flight. The scheduler folds this
/// into quiescence: a pool with parked workers and an empty run queue is only
/// truly done when the reactor is idle too.
[[nodiscard]] [[gnu::nonnull(1)]] bool srn_reactor_idle(srn_reactor_t *reactor);

// -----------------------------------------------------------------------------
// Scheduler bridge and fiber-facing IO
// -----------------------------------------------------------------------------

/// Activate the reactor for a scheduler run with `nworkers` channels, wiring
/// its completions to wake the right fibers. Called by srn_sched_run.
[[gnu::nonnull(1)]] void srn_reactor_bridge_start(srn_reactor_t *reactor,
                                                  int nworkers);

/// Suspend the calling fiber for `duration_ns` nanoseconds.
void srn_fiber_sleep(uint64_t duration_ns);

/// Read up to `len` bytes from `fd` into `buf`, suspending the calling fiber
/// until the read completes. `offset` of -1 reads at the current position.
/// Returns bytes read, or a negative errno.
[[gnu::nonnull(2)]] int64_t srn_fiber_read(int fd, void *buf, size_t len,
                                           int64_t offset);

/// Write up to `len` bytes from `buf` to `fd`, suspending the calling fiber
/// until the write completes. `offset` of -1 writes at the current position.
/// Returns bytes written, or a negative errno.
[[gnu::nonnull(2)]] int64_t srn_fiber_write(int fd, const void *buf, size_t len,
                                            int64_t offset);
