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
   The bridge between the reactor and the fibers: the only layer that knows
   both.

   A fiber issues IO through a blocking wrapper here. The wrapper builds the
   request on the fiber's own stack, suspends, and the suspend's commit submits
   it to the reactor -- after the fiber has fully parked, so the completion can
   never race the park. Each completion carries a pointer to the fiber's
   on-stack waiter. The owning worker drains its channel (srn_reactor_consume)
   and, per completion, sets the result, readies the fiber, and drops the
   in-flight count. The reactor thread only posts completions and wakes the
   worker; it never touches fibers.
  */

#include <time.h>

#include "internal.h"
#include "serene/rt/context.h"
#include "serene/rt/engine.h"
#include "serene/rt/fiber.h"
#include "serene/rt/reactor.h"
#include "serene/utils.h"

#define SRN_MAX_IO_EVENT_PROCESS 64

/**
 * Lives on the suspended fiber's stack. The worker fills `result` and the
 * fiber reads it on resume.
 */
typedef struct io_waiter_t {
  srn_fiber_t *fiber;
  int64_t result;
} io_waiter_t;

/**
 * Carries the submission across the suspend, on the fiber's stack.
 */
typedef struct submit_ctx_t {
  srn_reactor_t *reactor;
  size_t channel;
  srn_reactor_io_request_t request;
} submit_ctx_t;

// Runs on the worker's loop once the fiber has switched out -- the race-free
// point to hand the request to the reactor. Returns true to stay suspended; the
// worker readies the fiber when it consumes the completion.
/* static bool reactor_submit_commit(srn_fiber_t *fiber, void *arg) { */
/*   (void)fiber; */
/*   submit_ctx_t *s = (submit_ctx_t *)arg; */
/*   srn_reactor_submit(s->reactor, s->channel, &s->request); */
/*   return true; */
/* } */

// Runs on the worker loop who owns the channel. Drains this worker's channel
// and, for each completion, sets the result, readies the waiting fiber, and
// only then drops the inflight count, so quiescence never fires in the gap
// between a result being produced and its fiber being made runnable.
// `srn_fiber_ready` here pushes onto the running worker's own deque, keeping
// the woken fiber local.
void srn_reactor_consume(srn_reactor_t *reactor, size_t channel) {
  // TODO(lxsameer): Make this SRN_MAX_IO_EVENT_PROCESS configurable
  srn_reactor_io_completion_t comps[SRN_MAX_IO_EVENT_PROCESS];
  size_t n;

  while ((n = srn_reactor_reap(reactor, channel, comps, SRN_MAX_IO_EVENT_PROCESS)) > 0) {
    for (size_t i = 0; i < n; i++) {
      io_waiter_t *w = (io_waiter_t *)comps[i].fiber_data;
      w->result = comps[i].result;
      srn_fiber_ready(w->fiber);
      srn_reactor_op_done(reactor);
    }
  }
}

void srn_reactor_controller_start(srn_reactor_t *reactor, int nworkers) {
  PANIC_IF_NULL(reactor);
  // notify just wakes the worker that owns the channel; that worker consumes
  // the CQ itself. The notify context is the scheduler.
  srn_reactor_activate(reactor, (size_t)nworkers, srn_sched_wake_worker);
}

// Build the request on the calling fiber's stack, submit it as the fiber parks,
// and return the result once the worker consumes the completion and wakes it.
/* static int64_t submit_and_wait(srn_reactor_io_request_t request) { */
/*   srn_fiber_t *self = srn_fiber_current(); */
/*   PANIC_IF_NULL(self); */

/*   srn_worker_id_t wid = srn_sched_current_worker_id(); */

/*   PANIC_IF(wid == (size_t)-1, "reactor IO requested outside a worker"); */

/*   io_waiter_t waiter = {.fiber = self, .result = 0}; */
/*   request.fiber_data = &waiter; */

/*   submit_ctx_t s = { */
/*       .reactor = self->ctx->engine->reactor, */
/*       .channel = (size_t)wid, */
/*       .request = request, */
/*   }; */
/*   srn_fiber_suspend(reactor_submit_commit, &s); */
/*   return waiter.result; */
/* } */

/* void srn_fiber_sleep(uint64_t duration_ns) { */
/*   struct timespec ts; */
/*   clock_gettime(CLOCK_MONOTONIC, &ts); */
/*   uint64_t now = (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
 */
/*   submit_and_wait((srn_reactor_io_request_t){.op          = SRN_IO_SLEEP, */
/*                                              .deadline_ns = now +
 * duration_ns}); */
/* } */

/* int64_t srn_fiber_read(int fd, void *buf, size_t len, int64_t offset) { */
/*   return submit_and_wait((srn_reactor_io_request_t){ */
/*       .op = SRN_IO_READ, .fd = fd, .buf = buf, .len = len, .offset =
 * offset}); */
/* } */

/* int64_t srn_fiber_write(int fd, const void *buf, size_t len, int64_t offset)
 * { */
/*   return submit_and_wait((srn_reactor_io_request_t){.op     = SRN_IO_WRITE,
 */
/*                                                     .fd     = fd, */
/*                                                     .buf    = (void *)buf, */
/*                                                     .len    = len, */
/*                                                     .offset = offset}); */
/* } */
