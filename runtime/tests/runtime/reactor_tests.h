/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#pragma once

#include <stdatomic.h>
#include <stdint.h>

#include <serene/rt/fiber.h>
#include <serene/rt/fiber/thread.h>
#include <serene/rt/reactor.h>

#include "acutest.h"
#include "base.h"
#include "rt/reactor/ring.h"

#include <fcntl.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define REACTOR_TESTS(X)                                             \
  X("reactor::ring_single_thread", test_reactor_ring_single_thread), \
      X("reactor::ring_spsc_stress", test_reactor_ring_spsc_stress), \
      X("reactor::lifecycle", test_reactor_lifecycle),               \
      X("reactor::nop", test_reactor_nop),                           \
      X("reactor::sleep", test_reactor_sleep),                       \
      X("reactor::read_write", test_reactor_read_write),             \
      X("reactor::fiber_sleep", test_reactor_fiber_sleep),           \
      X("reactor::fiber_pipe", test_reactor_fiber_pipe),             \
      X("reactor::fiber_stop_inflight", test_reactor_fiber_stop_inflight)

// ---------------------------------------------------------------------------
// C1: the SPSC ring on its own.
// ---------------------------------------------------------------------------

static void test_reactor_ring_single_thread() {
  constexpr size_t CAP = 4;
  unsigned char storage[CAP * sizeof(uint64_t)];
  srn_io_ring_t r;
  srn_io_ring_init(&r, storage, CAP, sizeof(uint64_t));

  TEST_CHECK(srn_io_ring_empty(&r));

  for (uint64_t i = 0; i < CAP; i++) {
    TEST_CHECK(srn_io_ring_push(&r, &i));
  }
  uint64_t overflow = 99;
  TEST_CHECK(!srn_io_ring_push(&r, &overflow)); // full

  uint64_t v = 0;
  TEST_CHECK(srn_io_ring_pop(&r, &v) && v == 0);
  TEST_CHECK(srn_io_ring_pop(&r, &v) && v == 1);

  uint64_t a = 4, b = 5;
  TEST_CHECK(srn_io_ring_push(&r, &a));
  TEST_CHECK(srn_io_ring_push(&r, &b));

  for (uint64_t expect = 2; expect <= 5; expect++) {
    TEST_CHECK(srn_io_ring_pop(&r, &v) && v == expect);
  }
  TEST_CHECK(srn_io_ring_empty(&r));
  TEST_CHECK(!srn_io_ring_pop(&r, &v)); // empty
}

typedef struct ring_producer_arg {
  srn_io_ring_t *ring;
  uint64_t count;
} ring_producer_arg;

static void ring_producer(void *p) {
  ring_producer_arg *a = (ring_producer_arg *)p;
  for (uint64_t i = 0; i < a->count; i++) {
    while (!srn_io_ring_push(a->ring, &i)) {
      // Ring full: spin until the consumer frees a slot.
    }
  }
}

static void test_reactor_ring_spsc_stress() {
  constexpr size_t CAP = 64;
  constexpr uint64_t N = 100000;

  unsigned char storage[CAP * sizeof(uint64_t)];
  srn_io_ring_t r;
  srn_io_ring_init(&r, storage, CAP, sizeof(uint64_t));

  ring_producer_arg arg = {.ring = &r, .count = N};
  srn_thread_t producer;
  TEST_ASSERT(srn_thread_spawn(&producer, ring_producer, &arg) ==
              SRN_THREAD_OK);

  bool in_order = true;
  for (uint64_t i = 0; i < N; i++) {
    uint64_t v;
    while (!srn_io_ring_pop(&r, &v)) {
      // Ring empty: spin until the producer adds the next value.
    }
    if (v != i) {
      in_order = false;
      break;
    }
  }
  TEST_CHECK(in_order);
  TEST_CHECK(srn_thread_join(&producer) == SRN_THREAD_OK);
}

// ---------------------------------------------------------------------------
// Reactor end to end. These act as the "worker": submit on a channel, then spin
// on reap until the reactor thread posts the completion.
// ---------------------------------------------------------------------------

static void reactor_test_notify(void *ctx, srn_channel_id_t channel) {
  (void)channel;
  atomic_fetch_add((_Atomic int *)ctx, 1);
}

static uint64_t reactor_test_now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static srn_io_completion_t reactor_test_await(srn_reactor_t *r,
                                              srn_channel_id_t channel) {
  srn_io_completion_t c;
  while (srn_reactor_reap(r, channel, &c, 1) == 0) {
    // Spin until the reactor posts the completion.
  }
  return c;
}

// C0: allocate and tear down with no channels or thread.
static void test_reactor_lifecycle() {
  MAKE_ENGINE(mm, engine);
  srn_reactor_t *reactor = srn_reactor_init(engine);
  TEST_ASSERT(reactor != nullptr);
  srn_reactor_shutdown(reactor);
  SHUTDOWN_ENGINE(mm, engine);
}

// C2/C3: a no-op round-trips submit -> reactor thread (epoll wait woken by the
// self-wake eventfd) -> completion, and the notify seam fires.
static void test_reactor_nop() {
  MAKE_ENGINE(mm, engine);
  srn_reactor_t *r = srn_reactor_init(engine);

  _Atomic int notified = 0;
  srn_reactor_activate(r, 1, reactor_test_notify, &notified);

  int marker           = 0;
  srn_io_request_t req = {.op = SRN_IO_NOP, .fiber_data = &marker};
  srn_reactor_submit(r, 0, &req);

  srn_io_completion_t c = reactor_test_await(r, 0);
  TEST_CHECK(c.fiber_data == &marker);
  TEST_CHECK(c.result == 0);

  // The completion becomes visible before notify runs (post pushes the queue,
  // then notifies), so check the seam only after shutdown has joined the
  // thread.
  srn_reactor_shutdown(r);
  TEST_CHECK(atomic_load(&notified) >= 1);

  SHUTDOWN_ENGINE(mm, engine);
}

// C4: a sleep fires no earlier than its deadline.
static void test_reactor_sleep() {
  MAKE_ENGINE(mm, engine);
  srn_reactor_t *r = srn_reactor_init(engine);

  _Atomic int notified = 0;
  srn_reactor_activate(r, 1, reactor_test_notify, &notified);

  int marker           = 0;
  uint64_t start       = reactor_test_now_ns();
  uint64_t duration    = 50ULL * 1000000ULL; // 50ms
  srn_io_request_t req = {.op          = SRN_IO_SLEEP,
                          .deadline_ns = start + duration,
                          .fiber_data  = &marker};
  srn_reactor_submit(r, 0, &req);

  srn_io_completion_t c = reactor_test_await(r, 0);
  uint64_t elapsed      = reactor_test_now_ns() - start;

  TEST_CHECK(c.fiber_data == &marker);
  TEST_CHECK(c.result == 0);
  // Fired no earlier than the deadline (allow a small scheduling slack below).
  TEST_CHECK(elapsed >= duration - 5ULL * 1000000ULL);

  srn_reactor_shutdown(r);
  SHUTDOWN_ENGINE(mm, engine);
}

// C5: a write and a read over a pipe, both driven through the reactor.
static void test_reactor_read_write() {
  MAKE_ENGINE(mm, engine);
  srn_reactor_t *r = srn_reactor_init(engine);

  _Atomic int notified = 0;
  srn_reactor_activate(r, 1, reactor_test_notify, &notified);

  int fds[2];
  TEST_ASSERT(pipe(fds) == 0);
  fcntl(fds[0], F_SETFL, O_NONBLOCK);
  fcntl(fds[1], F_SETFL, O_NONBLOCK);

  char wbuf[]    = "hello";
  char rbuf[16]  = {0};
  int write_mark = 1;
  int read_mark  = 2;

  srn_io_request_t wreq = {.op         = SRN_IO_WRITE,
                           .fd         = fds[1],
                           .buf        = wbuf,
                           .len        = 5,
                           .offset     = -1,
                           .fiber_data = &write_mark};
  srn_io_request_t rreq = {.op         = SRN_IO_READ,
                           .fd         = fds[0],
                           .buf        = rbuf,
                           .len        = sizeof(rbuf),
                           .offset     = -1,
                           .fiber_data = &read_mark};
  srn_reactor_submit(r, 0, &wreq);
  srn_reactor_submit(r, 0, &rreq);

  int64_t write_result = -1;
  int64_t read_result  = -1;
  for (int got = 0; got < 2;) {
    srn_io_completion_t c;
    if (srn_reactor_reap(r, 0, &c, 1) == 0) {
      continue;
    }
    if (c.fiber_data == &write_mark) {
      write_result = c.result;
    } else if (c.fiber_data == &read_mark) {
      read_result = c.result;
    }
    got++;
  }

  TEST_CHECK(write_result == 5);
  TEST_CHECK(read_result == 5);
  TEST_CHECK(memcmp(rbuf, "hello", 5) == 0);

  close(fds[0]);
  close(fds[1]);
  srn_reactor_shutdown(r);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// C7/C8: IO from within fibers, through srn_sched_run.
// ---------------------------------------------------------------------------

// A fiber entry must return a non-null result, so the IO entries hand back
// this.
static int reactor_io_done           = 0;
static _Atomic int reactor_sleep_ran = 0;

static srn_fiber_result_t reactor_io_sleep_entry(srn_context_t *ctx,
                                                 void *arg) {
  (void)ctx;
  (void)arg;
  srn_fiber_sleep(30ULL * 1000000ULL); // 30ms
  atomic_store(&reactor_sleep_ran, 1);
  return &reactor_io_done;
}

// C7: a fiber suspends on a timer and the run quiesces only after it fires.
static void test_reactor_fiber_sleep() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  srn_scheduler_t *sched = engine->scheduler;

  atomic_store(&reactor_sleep_ran, 0);
  uint64_t start = reactor_test_now_ns();
  (void)srn_fiber_make(ctx, sched, reactor_io_sleep_entry, nullptr, 0);
  srn_sched_run(sched, 1);
  uint64_t elapsed = reactor_test_now_ns() - start;

  TEST_CHECK(atomic_load(&reactor_sleep_ran) == 1);
  TEST_CHECK(elapsed >= 25ULL * 1000000ULL);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

typedef struct reactor_pipe_io {
  int rfd;
  int wfd;
  char buf[16];
  int64_t nread;
  int64_t nwrite;
} reactor_pipe_io;

static srn_fiber_result_t reactor_io_writer_entry(srn_context_t *ctx,
                                                  void *arg) {
  (void)ctx;
  reactor_pipe_io *p = (reactor_pipe_io *)arg;
  p->nwrite          = srn_fiber_write(p->wfd, "hello", 5, -1);
  return &reactor_io_done;
}

static srn_fiber_result_t reactor_io_reader_entry(srn_context_t *ctx,
                                                  void *arg) {
  (void)ctx;
  reactor_pipe_io *p = (reactor_pipe_io *)arg;
  p->nread           = srn_fiber_read(p->rfd, p->buf, sizeof(p->buf), -1);
  return &reactor_io_done;
}

// C7: two fibers talk over a pipe, one reading and one writing, across two
// workers. The reading fiber suspends until the write makes the pipe readable.
static void test_reactor_fiber_pipe() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  srn_scheduler_t *sched = engine->scheduler;

  int fds[2];
  TEST_ASSERT(pipe(fds) == 0);
  fcntl(fds[0], F_SETFL, O_NONBLOCK);
  fcntl(fds[1], F_SETFL, O_NONBLOCK);

  reactor_pipe_io p = {
      .rfd = fds[0], .wfd = fds[1], .buf = {0}, .nread = -1, .nwrite = -1};
  (void)srn_fiber_make(ctx, sched, reactor_io_reader_entry, &p, 0);
  (void)srn_fiber_make(ctx, sched, reactor_io_writer_entry, &p, 0);
  srn_sched_run(sched, 2);

  TEST_CHECK(p.nwrite == 5);
  TEST_CHECK(p.nread == 5);
  TEST_CHECK(memcmp(p.buf, "hello", 5) == 0);

  close(fds[0]);
  close(fds[1]);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static srn_fiber_result_t reactor_io_stuck_entry(srn_context_t *ctx,
                                                 void *arg) {
  (void)ctx;
  reactor_pipe_io *p = (reactor_pipe_io *)arg;
  char b[8];
  // No one ever writes the pipe, so this read never completes.
  p->nread = srn_fiber_read(p->rfd, b, sizeof(b), -1);
  return &reactor_io_done;
}

static srn_fiber_result_t reactor_io_stopper_entry(srn_context_t *ctx,
                                                   void *arg) {
  (void)ctx;
  srn_sched_stop((srn_scheduler_t *)arg);
  return &reactor_io_done;
}

// C8: a stop is requested while a fiber is parked on IO that will never
// complete. The run must still return, and shutdown reaps the parked fiber. The
// engine is shut down before the context is released, because the parked
// fiber's struct lives in the context block and shutdown walks the registry.
static void test_reactor_fiber_stop_inflight() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  srn_scheduler_t *sched = engine->scheduler;

  int fds[2];
  TEST_ASSERT(pipe(fds) == 0);
  fcntl(fds[0], F_SETFL, O_NONBLOCK);
  fcntl(fds[1], F_SETFL, O_NONBLOCK);

  reactor_pipe_io p = {.rfd = fds[0], .wfd = fds[1], .nread = -1};
  (void)srn_fiber_make(ctx, sched, reactor_io_stuck_entry, &p, 0);
  (void)srn_fiber_make(ctx, sched, reactor_io_stopper_entry, sched, 0);

  srn_sched_run(sched, 1); // returns despite the stuck read

  TEST_CHECK(p.nread == -1); // the stuck read never completed

  srn_engine_shutdown(
      engine); // reaps the parked fiber while ctx is still alive
  srn_context_release(ctx);
  srn_mm_shutdown(mm);
  close(fds[0]);
  close(fds[1]);
}
