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

// The epoll backend. Linux only; the meson build adds this file only on Linux.
// epoll is readiness based, so this backend realises the completion contract: it
// arms a descriptor, and when epoll reports it ready it performs the transfer
// itself and posts the finished result. A self-wake eventfd, registered in the
// epoll set, lets a submission on any thread break the reactor thread out of
// epoll_wait.

#include "../internal.h"

#include "serene/utils.h"

#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/epoll.h>
#include <sys/eventfd.h>
#include <unistd.h>

/// One armed descriptor operation, kept until epoll reports it ready.
typedef struct epoll_op_t {
  bool active;
  int fd;
  uint32_t events; // EPOLLIN or EPOLLOUT
  srn_io_op_t op;
  srn_channel_id_t channel;
  void *fiber_data;
  void *buf;
  size_t len;
  int64_t offset;
} epoll_op_t;

typedef struct epoll_state_t {
  int epfd;
  int wake_fd;
  epoll_op_t *ops;
  size_t nops;
  size_t ops_cap;
} epoll_state_t;

/// The union of armed events for `fd` across all active ops.
static uint32_t fd_events(const epoll_state_t *st, int fd) {
  uint32_t ev = 0;
  for (size_t i = 0; i < st->nops; i++) {
    if (st->ops[i].active && st->ops[i].fd == fd) {
      ev |= st->ops[i].events;
    }
  }
  return ev;
}

/// Register `fd` for exactly `events`, or remove it when `events` is zero.
static void rearm_fd(epoll_state_t *st, int fd, uint32_t events) {
  if (events == 0) {
    epoll_ctl(st->epfd, EPOLL_CTL_DEL, fd, nullptr);
    return;
  }
  struct epoll_event ee = {.events = events, .data.fd = fd};
  if (epoll_ctl(st->epfd, EPOLL_CTL_MOD, fd, &ee) == -1 && errno == ENOENT) {
    epoll_ctl(st->epfd, EPOLL_CTL_ADD, fd, &ee);
  }
}

static epoll_op_t *alloc_op(epoll_state_t *st) {
  for (size_t i = 0; i < st->nops; i++) {
    if (!st->ops[i].active) {
      return &st->ops[i];
    }
  }
  if (st->nops == st->ops_cap) {
    size_t cap = st->ops_cap == 0 ? 8 : st->ops_cap * 2;
    epoll_op_t *p = realloc(st->ops, cap * sizeof(epoll_op_t));
    PANIC_IF_NULL(p);
    st->ops = p;
    st->ops_cap = cap;
  }
  return &st->ops[st->nops++];
}

static bool epoll_backend_init(srn_reactor_t *reactor) {
  epoll_state_t *st = calloc(1, sizeof(epoll_state_t));
  if (st == nullptr) {
    return false;
  }
  st->epfd = epoll_create1(EPOLL_CLOEXEC);
  st->wake_fd = -1;
  if (st->epfd == -1) {
    free(st);
    return false;
  }
  st->wake_fd = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
  if (st->wake_fd == -1) {
    close(st->epfd);
    free(st);
    return false;
  }
  struct epoll_event ee = {.events = EPOLLIN, .data.fd = st->wake_fd};
  if (epoll_ctl(st->epfd, EPOLL_CTL_ADD, st->wake_fd, &ee) == -1) {
    close(st->wake_fd);
    close(st->epfd);
    free(st);
    return false;
  }
  reactor->backend_state = st;
  return true;
}

static void epoll_backend_shutdown(srn_reactor_t *reactor) {
  epoll_state_t *st = (epoll_state_t *)reactor->backend_state;
  if (st == nullptr) {
    return;
  }
  close(st->wake_fd);
  close(st->epfd);
  free(st->ops);
  free(st);
  reactor->backend_state = nullptr;
}

static void epoll_backend_submit(srn_reactor_t *reactor, srn_channel_id_t channel,
                                 const srn_io_request_t *request) {
  epoll_state_t *st = (epoll_state_t *)reactor->backend_state;
  epoll_op_t *op = alloc_op(st);
  op->active = true;
  op->fd = request->fd;
  op->events = (request->op == SRN_IO_READ) ? EPOLLIN : EPOLLOUT;
  op->op = request->op;
  op->channel = channel;
  op->fiber_data = request->fiber_data;
  op->buf = request->buf;
  op->len = request->len;
  op->offset = request->offset;
  rearm_fd(st, op->fd, fd_events(st, op->fd));
}

/// Perform a ready operation. Returns false if the descriptor was not actually
/// ready (EAGAIN), so the op stays armed; otherwise deactivates it and fills
/// `*out` with the completion. The caller posts the completion only after it has
/// finished touching the descriptor, so a worker that reaps it can safely close
/// the descriptor.
static bool perform_op(epoll_op_t *op, srn_io_completion_t *out) {
  ssize_t n;
  if (op->op == SRN_IO_READ) {
    n = (op->offset < 0) ? read(op->fd, op->buf, op->len)
                         : pread(op->fd, op->buf, op->len, (off_t)op->offset);
  } else {
    n = (op->offset < 0) ? write(op->fd, op->buf, op->len)
                         : pwrite(op->fd, op->buf, op->len, (off_t)op->offset);
  }
  if (n == -1 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
    return false;
  }
  op->active = false;
  out->fiber_data = op->fiber_data;
  out->result = (n == -1) ? -(int64_t)errno : (int64_t)n;
  return true;
}

static void drain_wake(epoll_state_t *st) {
  uint64_t v;
  while (read(st->wake_fd, &v, sizeof(v)) == sizeof(v)) {
    // Drain the counter so the level-triggered eventfd stops firing.
  }
}

static int timeout_to_ms(int64_t timeout_ns) {
  if (timeout_ns < 0) {
    return -1;
  }
  if (timeout_ns == 0) {
    return 0;
  }
  int64_t ms = (timeout_ns + 999999) / 1000000; // round up
  return (ms > INT_MAX) ? INT_MAX : (int)ms;
}

static void epoll_backend_wait(srn_reactor_t *reactor, int64_t timeout_ns) {
  epoll_state_t *st = (epoll_state_t *)reactor->backend_state;

  struct epoll_event events[64];
  int n = epoll_wait(st->epfd, events, 64, timeout_to_ms(timeout_ns));
  if (n <= 0) {
    return; // timeout, or interrupted; the loop recomputes and retries
  }

  for (int i = 0; i < n; i++) {
    int fd = events[i].data.fd;
    if (fd == st->wake_fd) {
      drain_wake(st);
      continue;
    }
    // Run every ready op on this descriptor, collecting completions but not
    // posting them yet. The descriptor's epoll registration is updated first
    // (below), so by the time a worker can reap a completion the reactor is done
    // with the descriptor and the worker may close it.
    srn_io_completion_t pending[16];
    srn_channel_id_t pending_ch[16];
    int np = 0;
    for (size_t j = 0; j < st->nops; j++) {
      epoll_op_t *op = &st->ops[j];
      if (!op->active || op->fd != fd) {
        continue;
      }
      if ((events[i].events & (op->events | EPOLLERR | EPOLLHUP)) == 0) {
        continue;
      }
      srn_io_completion_t c;
      if (!perform_op(op, &c)) {
        continue; // EAGAIN: still armed
      }
      if (np < 16) {
        pending[np] = c;
        pending_ch[np] = op->channel;
        np++;
      } else {
        srn_reactor_post_completion(reactor, op->channel, c);
      }
    }
    rearm_fd(st, fd, fd_events(st, fd));
    for (int k = 0; k < np; k++) {
      srn_reactor_post_completion(reactor, pending_ch[k], pending[k]);
    }
  }
}

static void epoll_backend_wake(srn_reactor_t *reactor) {
  epoll_state_t *st = (epoll_state_t *)reactor->backend_state;
  uint64_t one = 1;
  ssize_t rc = write(st->wake_fd, &one, sizeof(one));
  (void)rc; // a full counter (EAGAIN) still means the reactor will wake
}

const srn_reactor_backend_t srn_reactor_backend_epoll = {
    .name = "epoll",
    .init = epoll_backend_init,
    .shutdown = epoll_backend_shutdown,
    .submit = epoll_backend_submit,
    .wait = epoll_backend_wait,
    .wake = epoll_backend_wake,
};
