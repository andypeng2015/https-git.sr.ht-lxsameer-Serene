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

#include "internal.h"

#include "serene/rt/engine.h"
#include "serene/rt/mm/interface.h"
#include "serene/utils.h"

#include <errno.h>
#include <stdlib.h>
#include <time.h>

// -----------------------------------------------------------------------------
// Clock
// -----------------------------------------------------------------------------
uint64_t srn_reactor_now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

// -----------------------------------------------------------------------------
// Timer min-heap. Touched only by the reactor thread (drain inserts, fire pops),
// so it needs no lock.
// -----------------------------------------------------------------------------
static void timer_push(srn_reactor_t *r, srn_timer_t t) {
  if (r->ntimers == r->timers_cap) {
    size_t cap = r->timers_cap == 0 ? 16 : r->timers_cap * 2;
    srn_timer_t *p = realloc(r->timers, cap * sizeof(srn_timer_t));
    PANIC_IF_NULL(p);
    r->timers = p;
    r->timers_cap = cap;
  }

  size_t i = r->ntimers++;
  r->timers[i] = t;
  while (i > 0) { // sift up
    size_t parent = (i - 1) / 2;
    if (r->timers[parent].deadline_ns <= r->timers[i].deadline_ns) {
      break;
    }
    srn_timer_t tmp = r->timers[parent];
    r->timers[parent] = r->timers[i];
    r->timers[i] = tmp;
    i = parent;
  }
}

static srn_timer_t timer_pop_min(srn_reactor_t *r) {
  srn_timer_t min = r->timers[0];
  r->timers[0] = r->timers[--r->ntimers];
  size_t i = 0;
  while (true) { // sift down
    size_t l = 2 * i + 1, smallest = i;
    size_t rr = 2 * i + 2;
    if (l < r->ntimers && r->timers[l].deadline_ns < r->timers[smallest].deadline_ns) {
      smallest = l;
    }
    if (rr < r->ntimers && r->timers[rr].deadline_ns < r->timers[smallest].deadline_ns) {
      smallest = rr;
    }
    if (smallest == i) {
      break;
    }
    srn_timer_t tmp = r->timers[i];
    r->timers[i] = r->timers[smallest];
    r->timers[smallest] = tmp;
    i = smallest;
  }
  return min;
}

/// Nanoseconds until the nearest timer, 0 if one is already due, or -1 when the
/// heap is empty. The reactor thread passes this to the backend's wait.
static int64_t timer_next_timeout(srn_reactor_t *r) {
  if (r->ntimers == 0) {
    return -1;
  }
  uint64_t now = srn_reactor_now_ns();
  if (r->timers[0].deadline_ns <= now) {
    return 0;
  }
  return (int64_t)(r->timers[0].deadline_ns - now);
}

static void timer_fire_expired(srn_reactor_t *r) {
  uint64_t now = srn_reactor_now_ns();
  while (r->ntimers > 0 && r->timers[0].deadline_ns <= now) {
    srn_timer_t t = timer_pop_min(r);
    srn_reactor_post_completion(r, t.channel,
                                (srn_io_completion_t){.fiber_data = t.fiber_data, .result = 0});
  }
}

// -----------------------------------------------------------------------------
// Completions
// -----------------------------------------------------------------------------
void srn_reactor_post_completion(srn_reactor_t *reactor, srn_channel_id_t channel,
                                 srn_io_completion_t completion) {
  srn_io_channel_t *ch = &reactor->channels[channel];
  while (!srn_io_ring_push(&ch->cq, &completion)) {
    // The completion queue is full because its consumer has not drained it. It
    // is the sole consumer and will reap; spin until a slot frees.
  }
  // The in-flight count is dropped by the consumer through srn_reactor_op_done,
  // not here: a fiber's waiter must be readied before the op counts as gone, or
  // quiescence could fire in the gap between posting and readying.
  if (reactor->notify != nullptr) {
    reactor->notify(reactor->notify_ctx, channel);
  }
}

void srn_reactor_op_done(srn_reactor_t *reactor) {
  PANIC_IF_NULL(reactor);
  atomic_fetch_sub(&reactor->inflight, 1);
}

bool srn_reactor_idle(srn_reactor_t *reactor) {
  PANIC_IF_NULL(reactor);
  return atomic_load(&reactor->inflight) == 0;
}

// -----------------------------------------------------------------------------
// The reactor thread
// -----------------------------------------------------------------------------
static void process_request(srn_reactor_t *r, srn_channel_id_t channel,
                            const srn_io_request_t *req) {
  switch (req->op) {
  case SRN_IO_NOP:
    srn_reactor_post_completion(r, channel,
                                (srn_io_completion_t){.fiber_data = req->fiber_data, .result = 0});
    break;
  case SRN_IO_SLEEP:
    timer_push(r, (srn_timer_t){.deadline_ns = req->deadline_ns,
                                .channel = channel,
                                .fiber_data = req->fiber_data});
    break;
  case SRN_IO_READ:
  case SRN_IO_WRITE:
    r->backend->submit(r, channel, req);
    break;
  case SRN_IO_CANCEL:
    // TODO(reactor E1): cancellation. Until then, report it unsupported so the
    // waiter unblocks rather than hanging.
    srn_reactor_post_completion(
        r, channel, (srn_io_completion_t){.fiber_data = req->fiber_data, .result = -ENOSYS});
    break;
  }
}

static void drain_submissions(srn_reactor_t *r) {
  srn_io_request_t req;
  for (srn_channel_id_t c = 0; c < r->nchannels; c++) {
    while (srn_io_ring_pop(&r->channels[c].sq, &req)) {
      process_request(r, c, &req);
    }
  }
}

static void reactor_thread_main(void *arg) {
  srn_reactor_t *r = (srn_reactor_t *)arg;
  while (atomic_load_explicit(&r->running, memory_order_acquire)) {
    drain_submissions(r);
    int64_t timeout = timer_next_timeout(r);
    r->backend->wait(r, timeout);
    timer_fire_expired(r);
  }
}

// -----------------------------------------------------------------------------
// Lifecycle
// -----------------------------------------------------------------------------
srn_reactor_t *srn_reactor_init(srn_engine_t *engine) {
  PANIC_IF_NULL(engine);

  // The reactor outlives every context and fiber, so it is allocated from the
  // immortal region rather than a releasable block, the same as the scheduler.
  srn_reactor_t *reactor = srn_mm_immortal_allocate(engine->mm, srn_reactor_t);
  PANIC_IF_NULL(reactor);

  reactor->engine = engine;
  reactor->backend = nullptr;
  reactor->backend_state = nullptr;
  reactor->notify = nullptr;
  reactor->notify_ctx = nullptr;
  reactor->channels = nullptr;
  reactor->nchannels = 0;
  reactor->timers = nullptr;
  reactor->ntimers = 0;
  reactor->timers_cap = 0;
  atomic_init(&reactor->running, false);
  atomic_init(&reactor->inflight, 0);

  return reactor;
}

void srn_reactor_activate(srn_reactor_t *reactor, srn_channel_id_t nchannels,
                          srn_reactor_notify_fn notify, void *notify_ctx) {
  PANIC_IF_NULL(reactor);
  PANIC_IF(nchannels == 0, "reactor: at least one channel is required");

  srn_mm_t *mm = reactor->engine->mm;
  reactor->notify = notify;
  reactor->notify_ctx = notify_ctx;
  reactor->nchannels = nchannels;

  reactor->channels = srn_mm_allocate(mm, (size_t)nchannels * sizeof(srn_io_channel_t));
  PANIC_IF_NULL(reactor->channels);

  for (srn_channel_id_t c = 0; c < nchannels; c++) {
    unsigned char *sqbuf = srn_mm_allocate(mm, SRN_REACTOR_RING_CAP * sizeof(srn_io_request_t));
    unsigned char *cqbuf = srn_mm_allocate(mm, SRN_REACTOR_RING_CAP * sizeof(srn_io_completion_t));
    PANIC_IF_NULL(sqbuf);
    PANIC_IF_NULL(cqbuf);
    srn_io_ring_init(&reactor->channels[c].sq, sqbuf, SRN_REACTOR_RING_CAP,
                     sizeof(srn_io_request_t));
    srn_io_ring_init(&reactor->channels[c].cq, cqbuf, SRN_REACTOR_RING_CAP,
                     sizeof(srn_io_completion_t));
  }

  // Select the backend: the first whose init succeeds. Only epoll exists today,
  // and only on Linux.
#if defined(__linux__)
  PANIC_IF(!srn_reactor_backend_epoll.init(reactor),
           "reactor: the epoll backend failed to initialise");
  reactor->backend = &srn_reactor_backend_epoll;
#else
  PANIC("reactor: no backend is available for this platform");
#endif

  atomic_store_explicit(&reactor->running, true, memory_order_release);
  PANIC_IF(srn_thread_spawn(&reactor->thread, reactor_thread_main, reactor) != SRN_THREAD_OK,
           "reactor: failed to spawn the reactor thread");
}

void srn_reactor_shutdown(srn_reactor_t *reactor) {
  PANIC_IF_NULL(reactor);

  if (!atomic_load_explicit(&reactor->running, memory_order_acquire)) {
    // Never activated, or already shut down. Nothing to release.
    return;
  }

  atomic_store_explicit(&reactor->running, false, memory_order_release);
  reactor->backend->wake(reactor); // break the wait so the loop sees the flag
  srn_thread_join(&reactor->thread);

  reactor->backend->shutdown(reactor);

  srn_mm_t *mm = reactor->engine->mm;
  for (srn_channel_id_t c = 0; c < reactor->nchannels; c++) {
    srn_mm_free(mm, reactor->channels[c].sq.buf);
    srn_mm_free(mm, reactor->channels[c].cq.buf);
  }
  srn_mm_free(mm, reactor->channels);
  reactor->channels = nullptr;

  free(reactor->timers);
  reactor->timers = nullptr;
  reactor->ntimers = 0;
  reactor->timers_cap = 0;
}

// -----------------------------------------------------------------------------
// Channel operations
// -----------------------------------------------------------------------------
void srn_reactor_submit(srn_reactor_t *reactor, srn_channel_id_t channel,
                        const srn_io_request_t *request) {
  PANIC_IF_NULL(reactor);
  PANIC_IF_NULL(request);
  PANIC_IF(channel >= reactor->nchannels, "reactor: channel id out of range");

  atomic_fetch_add(&reactor->inflight, 1);

  srn_io_channel_t *ch = &reactor->channels[channel];
  while (!srn_io_ring_push(&ch->sq, request)) {
    // The submission queue is full. Rouse the reactor to drain it, then retry.
    reactor->backend->wake(reactor);
  }
  // Rouse the reactor so it picks the submission up.
  reactor->backend->wake(reactor);
}

size_t srn_reactor_reap(srn_reactor_t *reactor, srn_channel_id_t channel, srn_io_completion_t *out,
                        size_t max) {
  PANIC_IF_NULL(reactor);
  PANIC_IF_NULL(out);
  PANIC_IF(channel >= reactor->nchannels, "reactor: channel id out of range");

  srn_io_channel_t *ch = &reactor->channels[channel];
  size_t n = 0;
  while (n < max && srn_io_ring_pop(&ch->cq, &out[n])) {
    n++;
  }
  return n;
}
