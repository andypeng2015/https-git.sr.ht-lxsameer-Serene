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
 Reactor internals shared between the core (reactor.c) and the backends. Not
 installed. The public header keeps `srn_reactor_t` opaque; this one spells out
 its layout so a backend can reach the channels and post completions.
*/

#pragma once

#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>

#include "backend.h"
#include "ring.h"
#include "serene/rt/fiber/thread.h"
#include "serene/rt/reactor.h"

/// Slots per submission and completion ring, per channel. A power of two.
#define SRN_REACTOR_RING_CAP 256

/// A channel: the per-worker submission and completion ring pair.
typedef struct srn_io_channel_t {
  srn_io_ring_t sq; // requests: worker -> reactor
  srn_io_ring_t cq; // completions: reactor -> worker
} srn_io_channel_t;

/// A pending timer, kept in the reactor's min-heap ordered by `deadline_ns`.
/// Set up and fired only on the reactor thread, so it needs no lock.
typedef struct srn_timer_t {
  uint64_t deadline_ns;
  srn_channel_id_t channel;
  void *fiber_data;
} srn_timer_t;

struct srn_reactor_t {
  srn_engine_t *engine;

  /// The chosen kernel mechanism and its private state, set at activation.
  const srn_reactor_backend_t *backend;
  void *backend_state;

  /// The scheduler's wake seam and its context, set at activation.
  srn_reactor_notify_fn notify;
  void *notify_ctx;

  /// One channel per worker, indexed by `srn_channel_id_t`.
  srn_io_channel_t *channels;
  srn_channel_id_t nchannels;

  /// The reactor thread and its run flag. The thread loops until `running` is
  /// cleared and it is roused.
  srn_thread_t thread;
  _Atomic bool running;

  /// Operations submitted but not yet completed. Quiescence needs this to reach
  /// zero. Bumped on submit, dropped when a completion is posted.
  _Atomic size_t inflight;

  /// Timer min-heap, reactor-thread-local (no lock).
  srn_timer_t *timers;
  size_t ntimers;
  size_t timers_cap;
};

/// The monotonic clock in nanoseconds, the time base for timers and deadlines.
uint64_t srn_reactor_now_ns(void);

/// Place a completion on `channel`'s completion queue, drop the in-flight
/// count, and notify the scheduler. Called from the reactor thread by the core
/// (for immediate ops) and by a backend (when an operation finishes).
[[gnu::nonnull(1)]] void
srn_reactor_post_completion(srn_reactor_t *reactor, srn_channel_id_t channel,
                            srn_io_completion_t completion);
