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
 The fiber side of the reactor: the only layer that knows both fibers and the
 reactor.

 A fiber issues IO through a blocking wrapper here. The wrapper builds the
 request on the fiber's own stack, suspends, and the suspend's commit submits it
 to the reactor -- after the fiber has fully parked, so the completion can never
 race the park. Each completion carries a pointer to the fiber's on-stack
 waiter. The owning worker drains its channel (srn_reactor_consume) and, per
 completion, sets the result, readies the fiber, and drops the in-flight count.
 The reactor thread only posts completions and wakes the worker; it never
 touches fibers.
  */

#include "serene/rt/fiber/io.h"

#include <assert.h>
#include <errno.h>
#include <sys/stat.h>
#include <unistd.h>

#include "rt/reactor/backend.h"
#include "rt/reactor/internal.h"
#include "serene/rt/context.h"
#include "serene/rt/engine.h"
#include "serene/rt/fiber.h"
#include "serene/rt/reactor.h"
#include "serene/utils.h"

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
  srn_scheduler_t *scheduler;
  io_waiter_t *waiter;
  size_t channel;
  srn_reactor_io_request_t request;
} submit_ctx_t;

/**
 * Runs on the worker's loop once the fiber has switched out -- the race free
 * point to hand the request to the reactor. Returns true to stay suspended; the
 * worker readies the fiber when it consumes the completion.
 *
 * If the scheduler is winding down (`srn_sched_drain`/`srn_sched_stop`), the
 * submission is fenced, the request is never handed to the reactor, the waiter
 * is set to a cancelled result, and the commit returns false so the worker
 * readies the fiber at once. The fiber then sees `-ECANCELED` from its IO call
 * and unwinds, instead of parking on an op the wind-down would have to wait
 * out.
 */
static bool reactor_submit_commit(srn_fiber_t *fiber, void *arg) {
  UNUSED(fiber);
  submit_ctx_t *s = (submit_ctx_t *)arg;

  if (!srn_sched_accepting_submissions(s->scheduler)) {
    s->waiter->result = -ECANCELED;
    // decline the park; the worker readies us with the result
    return false;
  }

  srn_reactor_submit(s->reactor, s->channel, &s->request);
  return true; // stay parked; the worker wakes us on the completion
}

/**
 * Runs on the worker loop who owns the channel. Drains this worker's channel
 * and, for each completion, sets the result, readies the waiting fiber, and
 * only then drops the inflight count, so quiescence never fires in the gap
 * between a result being produced and its fiber being made
 * runnable.`srn_fiber_ready` here pushes onto the running worker's own deque,
 * keeping the woken fiber local.
 */
void srn_reactor_consume(srn_reactor_t *reactor, size_t channel) {
  // The drain batch is the configured reap batch -- "most completions a worker
  // drains from its channel in a single pass", which is exactly this loop.
  size_t batch = reactor->ctx->engine->config.reactor.reap_batch;
  srn_reactor_io_completion_t comps[batch];
  size_t n;

  while ((n = srn_reactor_reap(reactor, channel, comps, batch)) > 0) {
    for (size_t i = 0; i < n; i++) {
      io_waiter_t *w = (io_waiter_t *)comps[i].fiber_data;
      w->result      = comps[i].result;
      srn_fiber_ready(w->fiber);
      srn_reactor_op_done(reactor);
    }
  }
}

/**
 * Whether `fd` must be served by a synchronous syscall on the calling worker
 * rather than the reactor. A readiness backend (e.g. epoll, kqueue) cannot wait
 * on a regular file, block device, or directory -- they are never "not ready"
 * -- so a backend that declares SRN_REACTOR_BACKEND_FEAT_FILE_OFFLOAD has those
 * fds served inline here instead. A backend without the flag (io_uring) handles
 * every fd type itself, so this is always false for it. A failed fstat (such as
 * a bad descriptor) returns false, leaving the reactor path to report the
 * error.
 */
static bool fd_needs_blocking(srn_reactor_t *reactor, int fd) {
  assert(reactor != nullptr);
  if ((reactor->backend->features & SRN_REACTOR_BACKEND_FEAT_FILE_OFFLOAD) == 0) {
    return false;
  }

  struct stat st;
  if (fstat(fd, &st) != 0) {
    return false;
  }
  return S_ISREG(st.st_mode) || S_ISBLK(st.st_mode) || S_ISDIR(st.st_mode);
}

/**
 * Perform a READ or WRITE synchronously on the calling worker, returning the
 * byte count or a negative errno. This blocks the worker os thread for the
 * duration of the syscall; with a single worker it blocks the whole pool. That
 * is trade off for regular file IO until a blocking IO thread pool
 * lands (if ever, checkout the TODO in `fiber.h`). An `offset` of -1 reads or
 * writes at the descriptor's current position.
 */
static int64_t blocking_io(const srn_reactor_io_request_t *req) {
  assert(req != nullptr);
  ssize_t n;

  if (req->op == SRN_REACTOR_IO_READ) {
    n = req->offset < 0 ? read(req->fd, req->buf, req->len)
                        : pread(req->fd, req->buf, req->len, (off_t)req->offset);
  } else {
    n = req->offset < 0 ? write(req->fd, req->buf, req->len)
                        : pwrite(req->fd, req->buf, req->len, (off_t)req->offset);
  }
  return n < 0 ? -errno : (int64_t)n;
}

/**
 * Build the request on the calling fiber's stack, submit it as the fiber
 * parks,and return the result once the worker consumes the completion and wakes
 * it.
 */
static int64_t submit_and_wait(srn_reactor_io_request_t request) {
  srn_fiber_t *self = srn_fiber_current();
  PANIC_IF_NULL(self);

  srn_reactor_t *reactor = self->ctx->engine->reactor;

  // A READ or WRITE on an fd the backend cannot poll (a regular file on a
  // readiness backend) runs synchronously on this worker. It never reaches the
  // reactor, so it neither suspends nor touches the in-flight count -- the
  // worker is simply busy in the syscall, like a comput bound fiber.
  if ((request.op == SRN_REACTOR_IO_READ || request.op == SRN_REACTOR_IO_WRITE) &&
      (int)fd_needs_blocking(reactor, request.fd)) {
    return blocking_io(&request);
  }

  srn_worker_id_t wid = srn_sched_current_worker_id();
  PANIC_IF(wid == (srn_worker_id_t)-1, "reactor IO requested outside a worker");

  // The waiter and the submit context live on this fiber's stack; the fiber
  // stays parked (its stack preserved) until the completion comes back, so both
  // outlive the suspend.
  io_waiter_t waiter = {.fiber = self, .result = 0};
  request.fiber_data = &waiter;

  submit_ctx_t s = {
      .reactor   = reactor,
      .scheduler = self->ctx->engine->scheduler,
      .waiter    = &waiter,
      .channel   = (size_t)wid,
      .request   = request,
  };
  srn_fiber_suspend(reactor_submit_commit, &s);
  return waiter.result;
}

int srn_fiber_sleep(uint64_t duration_ns) {
  uint64_t now = srn_now_ns();
  return (int)submit_and_wait(
      (srn_reactor_io_request_t){.op = SRN_REACTOR_IO_SLEEP, .deadline_ns = now + duration_ns});
}

int64_t srn_fiber_read(int fd, void *buf, size_t len, int64_t offset) {
  return submit_and_wait((srn_reactor_io_request_t){
      .op = SRN_REACTOR_IO_READ, .fd = fd, .buf = buf, .len = len, .offset = offset});
}

int64_t srn_fiber_write(int fd, const void *buf, size_t len, int64_t offset) {
  return submit_and_wait((srn_reactor_io_request_t){
      .op = SRN_REACTOR_IO_WRITE, .fd = fd, .buf = (void *)buf, .len = len, .offset = offset});
}
