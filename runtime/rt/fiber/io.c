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

 A fiber issues IO through a blocking looking wrapper here. The wrapper builds the
 request on the fiber's own stack, suspends, and the suspend's commit submits it
 to the reactor -- after the fiber has fully parked, so the completion can never
 race the park. Each completion carries a pointer to the fiber's on-stack
 waiter. The owning worker drains its channel (srn_reactor_consume) and, per
 completion, copies the outcome into the waiter, readies the fiber, and drops the
 inflight count. The reactor thread only posts completions and wakes the worker;
 it never touches fibers.
  */

#include "serene/rt/fiber/io.h"

#include <assert.h>
#include <errno.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>

#include "rt/reactor/backend.h"
#include "rt/reactor/internal.h"
#include "serene/rt/context.h"
#include "serene/rt/engine.h"
#include "serene/rt/errors.h"
#include "serene/rt/fiber.h"
#include "serene/rt/reactor.h"
#include "serene/utils.h"

/**
 * Lives on the suspended fiber's stack; the worker fills it from the completion
 * and the fiber reads it on resume. It mirrors the completion's payload minus
 * the routing token, and is itself a fallible value (`maybe_error` null on
 * success).
 */
typedef struct io_waiter_t {
  ERROR_HEADER;
  srn_fiber_t *fiber;
  size_t result;
  uint32_t addrlen;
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
 * submission is fenced: the request is never handed to the reactor, the waiter
 * is set to the CANCELED error, and the commit returns false so the worker
 * readies the fiber at once. The fiber then sees a cancelled result from its IO
 * call and unwinds, instead of parking on an op the wind-down would wait out.
 */
static bool reactor_submit_commit(srn_fiber_t *fiber, void *arg) {
  UNUSED(fiber);
  submit_ctx_t *s = (submit_ctx_t *)arg;

  if (!srn_sched_accepting_submissions(s->scheduler)) {
    s->waiter->maybe_error = srn_reactor_errors_static(CANCELED);
    return false; // decline the park; the worker readies us with the error
  }

  srn_reactor_submit(s->reactor, s->channel, &s->request);
  return true; // stay parked; the worker wakes us on the completion
}

/**
 * Runs on the worker loop who owns the channel. Drains this worker's channel
 * and, for each completion, copies the outcome into the waiting fiber's waiter,
 * readies it, and only then drops the inflight count, so quiescence never fires
 * in the gap between a result being produced and its fiber being made runnable.
 * `srn_fiber_ready` here pushes onto the running worker's own deque, keeping the
 * woken fiber local.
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
      w->maybe_error = comps[i].maybe_error;
      w->result      = comps[i].result;
      w->addrlen     = comps[i].addrlen;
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
 * Perform a READ or WRITE synchronously on the calling worker and return its outcome. This blocks
 * the worker os thread for the duration of the syscall; with a single worker it blocks the whole
 * pool. An `offset` of -1 reads or writes at the descriptor's current position. This is the one
 * place this layer maps a raw errno to an error tag, since the syscall runs here rather than in a
 * backend.
 */
static io_waiter_t blocking_io(const srn_reactor_io_request_t *req) {
  assert(req != nullptr);
  ssize_t n;

  if (req->op == SRN_REACTOR_IO_READ) {
    n = req->offset < 0 ? read(req->fd, req->buf, req->len)
                        : pread(req->fd, req->buf, req->len, (off_t)req->offset);
  } else {
    n = req->offset < 0 ? write(req->fd, req->buf, req->len)
                        : pwrite(req->fd, req->buf, req->len, (off_t)req->offset);
  }

  io_waiter_t w = {.fiber = nullptr, .maybe_error = nullptr, .result = 0, .addrlen = 0};
  if (n < 0) {
    srn_error_tag_t err_tag = srn_errno_to_tag(errno, UNKNOWN_IO_ERROR);
    w.maybe_error           = srn_reactor_errors_static(err_tag);
  } else {
    w.result = (size_t)n;
  }
  return w;
}

/**
 * The general submit path: build the request on the calling fiber's stack,
 * submit it as the fiber parks, and return the waiter once the worker consumes
 * the completion and wakes it. Each public wrapper projects the returned waiter
 * into its own result type.
 */
static io_waiter_t io_wait(srn_reactor_io_request_t request) {
  srn_fiber_t *self = srn_fiber_current();
  PANIC_IF_NULL(self);

  srn_reactor_t *reactor = self->ctx->engine->reactor;

  // A READ or WRITE on an fd the backend cannot poll (a regular file on a
  // readiness backend) runs synchronously on this worker. It never reaches the
  // reactor, so it neither suspends nor touches the in-flight count -- the
  // worker is simply busy in the syscall, like a compute-bound fiber.
  if (
    (request.op == SRN_REACTOR_IO_READ || request.op == SRN_REACTOR_IO_WRITE) &&
    fd_needs_blocking(reactor, request.fd)
  ) {
    return blocking_io(&request);
  }

  srn_worker_id_t wid = srn_sched_current_worker_id();
  PANIC_IF(wid == (srn_worker_id_t)-1, "reactor IO requested outside a worker");

  // The waiter and the submit context live on this fiber's stack; the fiber
  // stays parked (its stack preserved) until the completion comes back, so both
  // outlive the suspend.
  io_waiter_t waiter = {.fiber = self, .maybe_error = nullptr, .result = 0, .addrlen = 0};
  request.fiber_data = &waiter;

  submit_ctx_t s = {
    .reactor   = reactor,
    .scheduler = self->ctx->engine->scheduler,
    .waiter    = &waiter,
    .channel   = (size_t)wid,
    .request   = request,
  };
  srn_fiber_suspend(reactor_submit_commit, &s);
  return waiter;
}

srn_error_t *srn_fiber_sleep(uint64_t duration_ns) {
  uint64_t now = srn_now_ns();

  srn_reactor_io_request_t req = {
    .op          = SRN_REACTOR_IO_SLEEP,
    .deadline_ns = now + duration_ns,
  };
  return io_wait(req).maybe_error;
}

srn_io_size_result_t srn_fiber_read(int fd, void *buf, size_t len, int64_t offset) {
  srn_reactor_io_request_t req = {
    .op     = SRN_REACTOR_IO_READ,
    .fd     = fd,
    .buf    = buf,
    .len    = len,
    .offset = offset,
  };
  io_waiter_t w = io_wait(req);
  return (srn_io_size_result_t){.maybe_error = w.maybe_error, .count = w.result};
}

srn_io_size_result_t srn_fiber_write(int fd, const void *buf, size_t len, int64_t offset) {
  srn_reactor_io_request_t req = {
    .op     = SRN_REACTOR_IO_WRITE,
    .fd     = fd,
    .buf    = (void *)buf,
    .len    = len,
    .offset = offset,
  };
  io_waiter_t w = io_wait(req);
  return (srn_io_size_result_t){.maybe_error = w.maybe_error, .count = w.result};
}

srn_io_accept_result_t srn_fiber_accept(int fd, struct sockaddr *addr, socklen_t addr_cap) {
  // Force the accepted socket non-blocking and close-on-exec, so further fiber
  // IO on it never blocks the reactor thread and it does not leak across exec.
  srn_reactor_io_request_t req = {
    .op      = SRN_REACTOR_IO_ACCEPT,
    .fd      = fd,
    .addr    = addr,
    .addrlen = (uint32_t)addr_cap,
    .flags   = SOCK_NONBLOCK | SOCK_CLOEXEC,
  };
  io_waiter_t w = io_wait(req);
  return (srn_io_accept_result_t){
    .maybe_error = w.maybe_error,
    .fd          = (int)w.result,
    .addrlen     = (socklen_t)w.addrlen,
  };
}

srn_error_t *srn_fiber_connect(int fd, const struct sockaddr *addr, socklen_t addrlen) {
  srn_reactor_io_request_t req = {
    .op      = SRN_REACTOR_IO_CONNECT,
    .fd      = fd,
    .addr    = (void *)addr,
    .addrlen = (uint32_t)addrlen,
  };
  return io_wait(req).maybe_error;
}

srn_io_recvfrom_result_t srn_fiber_recvfrom(
  int fd, void *buf, size_t len, int flags, struct sockaddr *addr, socklen_t addr_cap
) {
  srn_reactor_io_request_t req = {
    .op      = SRN_REACTOR_IO_RECVFROM,
    .fd      = fd,
    .buf     = buf,
    .len     = len,
    .flags   = flags,
    .addr    = addr,
    .addrlen = (uint32_t)addr_cap,
  };
  io_waiter_t w = io_wait(req);
  return (srn_io_recvfrom_result_t){
    .maybe_error = w.maybe_error,
    .count       = w.result,
    .addrlen     = (socklen_t)w.addrlen,
  };
}

srn_io_size_result_t srn_fiber_sendto(
  int fd, const void *buf, size_t len, int flags, const struct sockaddr *addr, socklen_t addrlen
) {
  srn_reactor_io_request_t req = {
    .op      = SRN_REACTOR_IO_SENDTO,
    .fd      = fd,
    .buf     = (void *)buf,
    .len     = len,
    .flags   = flags,
    .addr    = (void *)addr,
    .addrlen = (uint32_t)addrlen,
  };
  io_waiter_t w = io_wait(req);
  return (srn_io_size_result_t){.maybe_error = w.maybe_error, .count = w.result};
}

srn_io_size_result_t srn_fiber_recvmsg(int fd, struct msghdr *msg, int flags) {
  srn_reactor_io_request_t req = {
    .op    = SRN_REACTOR_IO_RECVMSG,
    .fd    = fd,
    .buf   = msg,
    .flags = flags,
  };
  io_waiter_t w = io_wait(req);
  return (srn_io_size_result_t){.maybe_error = w.maybe_error, .count = w.result};
}

srn_io_size_result_t srn_fiber_sendmsg(int fd, const struct msghdr *msg, int flags) {
  srn_reactor_io_request_t req = {
    .op    = SRN_REACTOR_IO_SENDMSG,
    .fd    = fd,
    .buf   = (void *)msg,
    .flags = flags,
  };
  io_waiter_t w = io_wait(req);
  return (srn_io_size_result_t){.maybe_error = w.maybe_error, .count = w.result};
}
