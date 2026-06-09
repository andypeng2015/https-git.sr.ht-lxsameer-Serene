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

#include <stdatomic.h>

#include "serene/rt/context.h"
#include "serene/rt/engine.h"
#include "serene/rt/fiber.h"
#include "serene/rt/mm/interface.h"
#include "serene/utils.h"

#define SCHED_LOG(FMT, ...) DBG("SCHED", FMT __VA_OPT__(, ) __VA_ARGS__)

// -----------------------------------------------------------------------------
// Model
// -----------------------------------------------------------------------------
// Scheduler decides what runs next. It owns the ready queue and the picking
// policy (FIFO for now). It does not run fibers. A per-thread worker executes
// them: it runs the worker loop, switching into the chosen fiber and back. A
// fiber yields, suspends, or finishes by switching to its worker's loop fiber,
// which is therefore the resumer.
//
// This is the 1:N arrangement -- one scheduler, one worker, one thread. M:N
// adds more workers and threads draining the same scheduler. The scheduler
// stays singular.

// Defined here, not in fiber.h, which only forward declares `srn_scheduler_t`.
// Consumers hold a `srn_scheduler_t *` and never see the layout. Two reasons:
//
//  1. The layout can evolve without recompiling or disturbing consumers. Going
//     M:N this struct grows a lock, per-thread local queues, a worker array, a
//     reactor handle, steal state -- none of which should ripple into every
//     translation unit that includes `fiber.h`.
//
//  2. It makes the decide/execute boundary physical. The scheduler owns the
//     ready queue and the picking policy. The worker loop and fibers must reach
//     it only through enqueue/yield/ready. Keeping the fields private means no
//     caller *can* poke the queue directly -- the encapsulation is the
//     contract, enforced by the compiler rather than by convention.
struct srn_scheduler_t {
  srn_engine_t *engine;
  // Ready queue. Fibers are threaded through their intrusive `link` field, so
  // no per-entry allocation. A fiber is on at most one queue at a time.
  //
  // FIFO, not LIFO, for fairness: a yielding fiber is appended to the tail, so
  // the other ready fibers run before it comes round again -- round-robin. LIFO
  // would push the yielder back to the head and resume it immediately, starving
  // its peers and defeating yield. (With a single ready fiber either order just
  // resumes it -- the intended no-op.)
  srn_fiber_t *ready_head;
  srn_fiber_t *ready_tail;
  // Registry: head of the doubly-linked list (through `reg_prev`/`reg_next`) of
  // every live fiber, on a different axis from the ready queue. A fiber joins
  // at srn_fiber_make and leaves when reaped, so the list is every fiber the
  // scheduler is still responsible for, including SUSPENDED ones that sit on no
  // run queue. It is how the scheduler accounts for and cleans them up.
  srn_fiber_t *registry;
};

// Per thread execution context. The worker loop fiber represents the thread
// itself and is the resumer for every fiber this worker runs.
typedef struct srn_worker_t {
  srn_scheduler_t *sched;
  srn_fiber_t loop;
  srn_fiber_t *current;
  // TODO(lxsameer): Maybe add the ring to hold the free stacks to recycle here?
} srn_worker_t;

// The worker driving this thread, or null when this thread is not running the
// worker loop (srn_sched_run is not active here). It lives on srn_sched_run's
// stack frame for the duration of the loop. This is the seam that resolves the
// resumer, the current fiber, and "are we in a fiber?" -- all per-thread state
// that cannot live in the single shared scheduler.
static _Thread_local srn_worker_t *current_worker = nullptr;

// -----------------------------------------------------------------------------
// Lifecycle
// -----------------------------------------------------------------------------

srn_scheduler_t *srn_sched_init(srn_engine_t *engine) {
  PANIC_IF_NULL(engine);
  // The scheduler outlives every context and fiber, so it is allocated from the
  // immortal region rather than a releasable block.
  srn_scheduler_t *sched = srn_mm_immortal_allocate(engine->mm, srn_scheduler_t);
  PANIC_IF_NULL(sched);
  sched->engine = engine;
  sched->ready_head = nullptr;
  sched->ready_tail = nullptr;
  sched->registry = nullptr;
  // srn_engine_make will store this scheduler in the engine
  return sched;
}

// Insert at the head of the registry.
static void registry_add(srn_scheduler_t *sched, srn_fiber_t *fiber) {
  fiber->reg_prev = nullptr;
  fiber->reg_next = sched->registry;
  if (sched->registry != nullptr) {
    sched->registry->reg_prev = fiber;
  }
  sched->registry = fiber;
}

// Unlink from the registry. O(1), thanks to the back pointer.
static void registry_remove(srn_scheduler_t *sched, srn_fiber_t *fiber) {
  if (fiber->reg_prev != nullptr) {
    fiber->reg_prev->reg_next = fiber->reg_next;
  } else {
    sched->registry = fiber->reg_next;
  }
  if (fiber->reg_next != nullptr) {
    fiber->reg_next->reg_prev = fiber->reg_prev;
  }
  fiber->reg_prev = nullptr;
  fiber->reg_next = nullptr;
}

void srn_sched_register(srn_scheduler_t *sched, srn_fiber_t *fiber) {
  PANIC_IF_NULL(sched);
  PANIC_IF_NULL(fiber);
  registry_add(sched, fiber);
}

void srn_sched_shutdown(srn_scheduler_t *sched) {
  PANIC_IF_NULL(sched);
  // Any fiber still in the registry never finished: it was left parked in
  // SRN_FIBER_SUSPENDED with no party able to wake it (a deadlock), or never
  // got to run. Release its stack so it does not leak. The fiber structs
  // themselves live in context blocks and are reclaimed with those blocks, not
  // here. The scheduler is immortal-allocated, so it is not freed either.
  //
  // Unlike the reap path, this unmaps for good: shutdown runs after the worker
  // is gone, so the per-thread stack ring from the fiber.h TODO no longer
  // exists and there is nothing to recycle into. (Draining that ring, when it
  // exists, also belongs here.)
  srn_fiber_t *fiber = sched->registry;
  while (fiber != nullptr) {
    srn_fiber_t *next = fiber->reg_next;
    SCHED_LOG("shutdown reaping unfinished fiber '%s' (suspended with no waker?)",
              fiber->name != nullptr ? fiber->name : "<unnamed>");
    // TODO(lxsameer): Free up the ring here as well
    srn_fiber_stack_free(fiber->stack);
    fiber->reg_prev = nullptr;
    fiber->reg_next = nullptr;
    fiber = next;
  }
  sched->registry = nullptr;
}

// Append a fiber at the tail of the ready queue. The caller must already set
// the fiber's `state`. The `link` is cleared first so it marks the end of a
// null-terminated queue, and any stale `link` from a previous time on a queue is
// dropped. An empty queue (null tail) means this fiber is also the new head,
// otherwise splice it onto the current tail.
static void sched_push(srn_scheduler_t *sched, srn_fiber_t *fiber) {
  fiber->link = nullptr;
  if (sched->ready_tail == nullptr) {
    sched->ready_head = fiber;
  } else {
    sched->ready_tail->link = fiber;
  }
  sched->ready_tail = fiber;
}

void srn_sched_enqueue(srn_scheduler_t *sched, srn_fiber_t *fiber) {
  PANIC_IF_NULL(sched);
  PANIC_IF_NULL(fiber);

  // Set `READY` and append. This path enqueues a fiber that no other thread can
  // be waking. That is a fresh fiber from `srn_fiber_make` (`NEW`), or the
  // running fiber putting itself back on the queue from `srn_fiber_yield`
  // (`RUNNING`). Neither is parked, so no waker can touch its `state` here and a
  // plain store is correct. Waking a parked (`SUSPENDED`) fiber is the one
  // contended transition, and it goes through `srn_fiber_ready`, which makes the
  // flip with a compare-and-swap.
  fiber->state = SRN_FIBER_READY;
  sched_push(sched, fiber);
}

// Pop the next ready fiber, or null when the queue is empty.
static srn_fiber_t *sched_dequeue(srn_scheduler_t *sched) {
  PANIC_IF_NULL(sched);

  srn_fiber_t *fiber = sched->ready_head;
  if (fiber == nullptr) {
    return nullptr;
  }

  sched->ready_head = fiber->link;
  if (sched->ready_head == nullptr) {
    sched->ready_tail = nullptr;
  }
  fiber->link = nullptr;
  return fiber;
}

// Drive a worker on the calling thread: pull the next ready fiber, run it, and
// dispatch on how it gave up the CPU, until the ready queue drains. Owns the
// current_worker thread-local for its duration.
static void worker_run(srn_worker_t *worker) {
  srn_scheduler_t *sched = worker->sched;
  current_worker = worker;

  for (;;) {
    srn_fiber_t *fiber = sched_dequeue(sched);
    // An empty ready queue ends the run. For 1:N with no IO this is correct:
    // nothing is left to run. A fiber still parked in SRN_FIBER_SUSPENDED here
    // has no party to wake it -- a deadlock -- so exiting and letting shutdown
    // reclaim it is the right outcome.
    //
    // TODO(lxsameer): once the IO reactor exists (a later phase), an empty
    // queue no longer means "done": if fibers are blocked on IO, poll the
    // reactor here and continue when it wakes them, instead of exiting.
    if (fiber == nullptr) {
      break;
    }

    worker->current = fiber;
    // The worker loop is the single owner of the RUNNING transition, for both a
    // fiber's first run and every resume after a yield. The launcher no longer
    // sets it.
    fiber->state = SRN_FIBER_RUNNING;

    srn_fiber_switch(&worker->loop, fiber);
    // `fiber` has switched back. It is no longer on any queue -- it was removed
    // at dequeue above, and re-added only if it yielded. How it gave up the CPU
    // is read from the fiber, not the queue. A fiber that parked left a commit
    // on itself (`park_commit` set), a finished one is `DONE`, and a yielded one
    // is `READY` and already back on the queue.
    if (fiber->park_commit != nullptr) {
      // The fiber parked. It is fully off the CPU now, with its context saved,
      // so this is the first moment it is safe to wake. Stamp `SUSPENDED` here,
      // rather than in `srn_fiber_suspend` before the switch, so the label only
      // ever marks a fiber that is parked and safe to resume. A waker flipping
      // `SUSPENDED` to `READY` can therefore never catch a fiber that is still
      // parking, even one poked out of band (a cancel, say) rather than through
      // its own commit.
      fiber->state = SRN_FIBER_SUSPENDED;

      // `park_commit` and `park_arg` are one-shot. They only carry the commit
      // across the switch, and it is about to run, so clearing them loses
      // nothing. The next suspend sets them again, and the fiber never reads
      // them on resume.
      srn_fiber_park_fn commit = fiber->park_commit;
      void *park_arg = fiber->park_arg;
      fiber->park_commit = nullptr;
      fiber->park_arg = nullptr;

      // Run the commit now that the fiber is fully parked. It registers the
      // fiber with its waker and re-checks the condition. A true return means
      // stay parked. The loop does NOT re-enqueue it -- the commit has handed
      // the fiber to its waker (a waiter list, the reactor, and so on), which
      // reschedules it later by calling `srn_fiber_ready`. A false return means
      // the condition already held, so the fiber is not really parking. Wake it
      // back up. This goes through `srn_fiber_ready`, not `srn_sched_enqueue`, so
      // every `SUSPENDED` to `READY` move runs through the one compare-and-swap
      // and no second party can move the same parked fiber onto the queue. Once
      // the
      // commit has published the fiber, the fiber may already be running on
      // another thread, so the commit must touch nothing after that and the
      // loop touches it no more.
      if (!commit(fiber, park_arg)) {
        srn_fiber_ready(fiber);
      }
    } else if (fiber->state == SRN_FIBER_DONE) {
      // Wake every fiber blocked in `srn_fiber_wait_for` on this one. They were
      // threaded through their own `link`. Each goes through `srn_fiber_ready`,
      // the one wake path, so the `SUSPENDED` to `READY` flip stays atomic. They
      // resume and read this fiber's result, which outlives the reap below
      // since only the stack is freed, not the struct.
      while (fiber->waiters != nullptr) {
        srn_fiber_t *waiter = fiber->waiters;
        // Advance before the wake reuses `link`
        fiber->waiters = waiter->link;
        srn_fiber_ready(waiter);
      }

      // Reap: drop it from the registry and release the stack. The fiber struct
      // was allocated from a context block and is reclaimed with that block,
      // not here.
      //
      // This is the recycle point for the stack-ring TODO in fiber.h: a
      // finished fiber's stack still has its guard page armed, so rather than
      // unmapping it here, this is where it would be returned to the per-thread
      // ring for the next fiber.
      registry_remove(sched, fiber);

      // TODO(lxsameer): Instead of freeing the stack, return it to the ring
      // pool
      srn_fiber_stack_free(fiber->stack);
    }
    // else READY: the fiber yielded and srn_fiber_yield already re-enqueued it.
    worker->current = nullptr;
  }

  current_worker = nullptr;
}

void srn_sched_run(srn_scheduler_t *sched) {
  PANIC_IF_NULL(sched);

  // One worker on the calling thread (1:N). Going M:N, each worker thread
  // builds its own worker and calls worker_run -- the scheduler stays singular.
  srn_worker_t worker = {.sched = sched, .current = nullptr};
  // Represent this thread as the worker loop fiber. The first switch away fills
  // in its saved context. Under the sanitizer the first fiber's on_entry
  // records its stack bounds.
  srn_fiber_init_thread(&worker.loop);
  worker_run(&worker);
}

// -----------------------------------------------------------------------------
// Fiber-facing operations
// -----------------------------------------------------------------------------
// yield  = enqueue(self) + switch to the loop
// suspend = switch to the loop, which then runs the commit to publish the
//           parked fiber to its waker
// ready  = enqueue(a named fiber), without switching

void srn_fiber_yield(void) {
  srn_worker_t *worker = current_worker;
  PANIC_IF_NULL(worker);

  // The fiber is not left RUNNING across the switch: srn_sched_enqueue flips
  // its state to READY and puts it on the tail of the ready queue, then we hand
  // control to the worker loop, which runs the next ready fiber.
  srn_fiber_t *self = worker->current;
  srn_sched_enqueue(worker->sched, self);
  srn_fiber_switch(self, &worker->loop);
}

// A suspended fiber is on no scheduler queue, and the scheduler does not track
// what it waits on -- whoever wakes it does. The `commit` callback runs on the
// loop side once the fiber is parked: it hands the fiber's pointer to the event
// source it blocks on (a peer fiber, a lock's waiter list, the IO reactor's fd
// table), so that party can call srn_fiber_ready when the awaited event occurs.
// Running commit only after the park completes is what makes the hand-off race
// free: a waker can never observe a half-parked fiber. If commit registers the
// fiber nowhere, it is genuinely lost -- a deadlock, like a thread blocking on
// a condition nobody signals.
void srn_fiber_suspend(srn_fiber_park_fn commit, void *arg) {
  srn_worker_t *worker = current_worker;
  PANIC_IF_NULL(worker);
  PANIC_IF_NULL(commit);
  srn_fiber_t *self = worker->current;
  PANIC_IF_NULL(self);

  // The fiber carries its own commit. The worker loop runs it after we switch
  // out -- the one safe point to publish a fully parked fiber to its waker. The
  // loop also stamps the `SUSPENDED` state once the switch completes, so the
  // `state` never marks a fiber that is still parking. This call leaves the
  // `state` as `RUNNING` and lets the switch carry the fiber off the CPU.
  self->park_commit = commit;
  self->park_arg = arg;
  srn_fiber_switch(self, &worker->loop);
}

void srn_fiber_ready(srn_fiber_t *fiber) {
  PANIC_IF_NULL(fiber);

  // Wake a parked fiber. Flip `SUSPENDED` to `READY` in one atomic step, so that
  // when several wakers race for the same fiber -- an IO completion and a
  // timeout firing on it, say -- exactly one wins the flip and appends it while
  // the rest see it is no longer `SUSPENDED` and do nothing. A fiber that is not
  // parked (already `READY`, `RUNNING`, or `DONE`) is likewise left untouched.
  // The scheduler does not check the awaited condition. A fiber woken early
  // resumes, re-checks, and parks again.
  //
  // The scheduler is resolved from the fiber, not the calling thread, so a
  // waker that is not itself a worker (the IO reactor, a peer worker thread)
  // can wake it.
  srn_scheduler_t *sched = srn_fiber_get_scheduler_m(fiber);
  srn_fiber_state_t expected = SRN_FIBER_SUSPENDED;
  if (atomic_compare_exchange_strong(&fiber->state, &expected, SRN_FIBER_READY)) {
    sched_push(sched, fiber);
  }
}

srn_fiber_t *srn_fiber_current(void) {
  return current_worker != nullptr ? current_worker->current : nullptr;
}

srn_fiber_t *srn_fiber_worker_loop(void) {
  PANIC_IF_NULL(current_worker);
  return &current_worker->loop;
}

// Add the calling fiber to the target's waiter list and stay parked, unless the
// target has already finished, in which case decline to park so the caller
// resumes at once.
static bool wait_for_park(srn_fiber_t *self, void *arg) {
  srn_fiber_t *target = arg;

  if (target->state == SRN_FIBER_DONE) {
    // Refuse to be parked
    return false;
  }

  self->link = target->waiters;
  target->waiters = self;
  return true;
}

srn_value_t *srn_fiber_wait_for(srn_fiber_t *target) {
  PANIC_IF_NULL(target);
  PANIC_IF(target == srn_fiber_current(), "srn_fiber_wait_for: a fiber cannot wait for itself");

  // Park until the target finishes (wait_for_park registers us on its waiter
  // list). The target's DONE handling in the worker loop wakes us. The result
  // is read from the struct, which survives the target's reap.
  srn_fiber_suspend(wait_for_park, target);
  return target->result;
}
