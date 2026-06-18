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
 The bridge between the reactor and the fibers: the only layer that knows both.

 A fiber issues IO through a blocking wrapper here. The wrapper builds the
 request on the fiber's own stack, suspends, and the suspend's commit submits it
 to the reactor -- after the fiber has fully parked, so the completion can never
 race the park. Each completion carries a pointer to the fiber's on-stack waiter;
 the reactor thread runs `bridge_notify`, which sets the result, readies the
 fiber, and only then drops the in-flight count, so quiescence never fires in the
 gap between a result being produced and its fiber being made runnable.
*/

#include "serene/rt/context.h"
#include "serene/rt/engine.h"
#include "serene/rt/fiber.h"
#include "serene/rt/reactor.h"
#include "serene/utils.h"

#include <time.h>

/// Lives on the suspended fiber's stack. The reactor fills `result` and the
/// fiber reads it on resume.
typedef struct io_waiter_t {
  srn_fiber_t *fiber;
  int64_t result;
} io_waiter_t;

/// Carries the submission across the suspend, on the fiber's stack.
typedef struct submit_ctx_t {
  srn_reactor_t *reactor;
  srn_channel_id_t channel;
  srn_io_request_t request;
} submit_ctx_t;

// Runs on the worker's loop once the fiber has switched out -- the race-free
// point to hand the request to the reactor. Returns true to stay suspended; the
// reactor readies the fiber when the operation completes.
static bool reactor_submit_commit(srn_fiber_t *fiber, void *arg) {
  (void)fiber;
  submit_ctx_t *s = (submit_ctx_t *)arg;
  srn_reactor_submit(s->reactor, s->channel, &s->request);
  return true;
}

// Runs on the reactor thread. Drains a channel's completions, and for each one
// readies the waiting fiber before dropping the in-flight count.
static void bridge_notify(void *ctx, srn_channel_id_t channel) {
  srn_reactor_t *reactor = (srn_reactor_t *)ctx;
  srn_io_completion_t comps[64];
  size_t n;
  while ((n = srn_reactor_reap(reactor, channel, comps, 64)) > 0) {
    for (size_t i = 0; i < n; i++) {
      io_waiter_t *w = (io_waiter_t *)comps[i].fiber_data;
      w->result = comps[i].result;
      srn_fiber_ready(w->fiber);
      srn_reactor_op_done(reactor);
    }
  }
}

void srn_reactor_bridge_start(srn_reactor_t *reactor, int nworkers) {
  PANIC_IF_NULL(reactor);
  srn_reactor_activate(reactor, (srn_channel_id_t)nworkers, bridge_notify, reactor);
}

// Build the request on the calling fiber's stack, submit it as the fiber parks,
// and return the result once the reactor wakes the fiber.
static int64_t submit_and_wait(srn_io_request_t request) {
  srn_fiber_t *self = srn_fiber_current();
  PANIC_IF_NULL(self);
  int wid = srn_sched_current_worker_id();
  PANIC_IF(wid < 0, "reactor IO requested outside a worker");

  io_waiter_t waiter = {.fiber = self, .result = 0};
  request.fiber_data = &waiter;

  submit_ctx_t s = {
      .reactor = self->ctx->engine->reactor,
      .channel = (srn_channel_id_t)wid,
      .request = request,
  };
  srn_fiber_suspend(reactor_submit_commit, &s);
  return waiter.result;
}

void srn_fiber_sleep(uint64_t duration_ns) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  uint64_t now = (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
  submit_and_wait((srn_io_request_t){.op = SRN_IO_SLEEP, .deadline_ns = now + duration_ns});
}

int64_t srn_fiber_read(int fd, void *buf, size_t len, int64_t offset) {
  return submit_and_wait(
      (srn_io_request_t){.op = SRN_IO_READ, .fd = fd, .buf = buf, .len = len, .offset = offset});
}

int64_t srn_fiber_write(int fd, const void *buf, size_t len, int64_t offset) {
  return submit_and_wait((srn_io_request_t){
      .op = SRN_IO_WRITE, .fd = fd, .buf = (void *)buf, .len = len, .offset = offset});
}
