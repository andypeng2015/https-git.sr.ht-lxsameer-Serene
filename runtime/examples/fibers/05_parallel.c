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

// Example 05 -- many fibers across many worker threads (M:N).
//
// The same scheduler runs on more than one OS thread by passing a worker count
// greater than one to `srn_sched_run`. The fibers are distributed across the
// workers, which steal work from one another to stay busy, so the fibers run in
// parallel rather than merely interleaved. The run returns once every worker is
// idle on an empty queue.
//
// Because the fibers run on different threads at the same time, any state they
// share has to be synchronised. This example keeps it simple with a single
// atomic counter that every fiber increments once. After the run the total
// equals the fiber count, with no lost updates.

#include <stdatomic.h>
#include <stdio.h>

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/engine.h"
#include "serene/rt/fiber.h"
#include "serene/rt/mm/interface.h"

static srn_value_t ok;

#define FIBER_COUNT 1000
#define WORKER_COUNT 4

static atomic_int total;

static srn_fiber_result_t increment(srn_context_t *ctx, void *arg) {
  (void)ctx;
  (void)arg;
  // The one piece of shared state. An atomic add is safe from any worker.
  atomic_fetch_add(&total, 1);
  return &ok;
}

int main(void) {
  srn_mm_t *mm = srn_mm_init();
  srn_engine_t *engine = srn_engine_make(mm);
  srn_context_t *ctx = srn_context_make(engine);
  srn_scheduler_t *sched = engine->scheduler;

  atomic_store(&total, 0);
  for (int i = 0; i < FIBER_COUNT; i++) {
    (void)srn_fiber_make(ctx, sched, increment, nullptr, 0);
  }

  printf("running %d fibers across %d workers\n", FIBER_COUNT, WORKER_COUNT);
  srn_sched_run(sched, WORKER_COUNT);

  int counted = atomic_load(&total);
  printf("counted %d (expected %d): %s\n", counted, FIBER_COUNT,
         counted == FIBER_COUNT ? "all fibers ran" : "lost an update");

  srn_context_release(ctx);
  srn_engine_shutdown(engine);
  srn_mm_shutdown(mm);
  return 0;
}
