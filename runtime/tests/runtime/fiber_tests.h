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

#include <stdint.h>

#include "base.h"
#include "serene/rt/fiber.h"

#define FIBER_TESTS(X)                                                        \
  X("fiber::types", test_fiber_types), X("fiber::switch", test_fiber_switch), \
      X("fiber::stack", test_fiber_stack)

static void test_fiber_types() {
  // Phase 0 smoke test: the public types exist and the build/test wiring works.
  // The saved context is a single stack-pointer word.
  TEST_CHECK(sizeof(srn_fiber_ctx_t) == sizeof(void *));
  // The lifecycle states run from creation to completion in order.
  TEST_CHECK(SRN_FIBER_NEW == 0);
  TEST_CHECK(SRN_FIBER_NEW < SRN_FIBER_READY);
  TEST_CHECK(SRN_FIBER_READY < SRN_FIBER_RUNNING);
  TEST_CHECK(SRN_FIBER_RUNNING < SRN_FIBER_SUSPENDED);
  TEST_CHECK(SRN_FIBER_SUSPENDED < SRN_FIBER_DONE);
}

// The POSIX provider hands back a guard-paged region: `guard` is the mmap base
// (the PROT_NONE page), `limit` is the low end of the usable area one page
// above it, and `start` is the high end where the stack pointer begins.
static void test_fiber_stack() {
  size_t page = srn_mm_get_os_page_size();

  srn_fiber_stack_t s = srn_fiber_stack_alloc(0);

  TEST_CHECK(s.guard != nullptr);
  TEST_CHECK(s.limit != nullptr);
  TEST_CHECK(s.start != nullptr);
  // The guard sits exactly one page below the usable region.
  TEST_CHECK((char *)s.limit == (char *)s.guard + page);
  // The usable region is non-empty, page-aligned, and at least the default.
  TEST_CHECK((char *)s.start > (char *)s.limit);
  TEST_CHECK(((uintptr_t)s.limit & (page - 1)) == 0);
  TEST_CHECK(srn_fiber_stack_size(s) >= SRN_FIBER_DEFAULT_STACK_SIZE);

  // The whole usable region is writable end to end; the guard is left alone.
  ((char *)s.limit)[0]  = (char)0x5A;
  ((char *)s.start)[-1] = (char)0x5A;

  srn_fiber_stack_free(s);
}

// Ping-pong: a worker fiber and the calling thread hand control back and forth.
// This exercises the whole switch path -- srn_fiber_ctx_make seeds the worker,
// the first srn_fiber_switch starts it via the trampoline, each yield resumes
// the thread, and the worker finishes with srn_fiber_switch_final. The worker
// runs on a real guard-paged stack from the provider.
static srn_fiber_t fiber_pp_thread;
static srn_fiber_t fiber_pp_worker;
static int fiber_pp_ticks;
static int fiber_pp_rounds;

static void fiber_pp_entry(void *arg) {
  UNUSED(arg);
  srn_fiber_on_entry(&fiber_pp_thread);
  for (int i = 0; i < fiber_pp_rounds; i++) {
    fiber_pp_ticks++;
    srn_fiber_switch(&fiber_pp_worker, &fiber_pp_thread);
  }
  srn_fiber_switch_final(&fiber_pp_thread);
}

static void test_fiber_switch() {
  srn_fiber_init_thread(&fiber_pp_thread);

  srn_fiber_stack_t worker_stack = srn_fiber_stack_alloc(0);

  fiber_pp_worker       = (srn_fiber_t){};
  fiber_pp_worker.stack = worker_stack;
  fiber_pp_worker.state = SRN_FIBER_NEW;
  srn_fiber_ctx_make(&fiber_pp_worker.fiber_ctx, worker_stack, fiber_pp_entry,
                     nullptr);

  fiber_pp_ticks  = 0;
  fiber_pp_rounds = 5;

  // `rounds` yields, plus one more switch to let the worker run to completion.
  for (int i = 0; i <= fiber_pp_rounds; i++) {
    srn_fiber_switch(&fiber_pp_thread, &fiber_pp_worker);
  }

  TEST_CHECK(fiber_pp_ticks == fiber_pp_rounds);
  TEST_CHECK(fiber_pp_thread.state == SRN_FIBER_RUNNING);

  srn_fiber_stack_free(worker_stack);
}
