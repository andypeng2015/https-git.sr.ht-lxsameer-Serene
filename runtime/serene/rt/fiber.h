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

#include <stddef.h>
#include <stdint.h>

typedef struct srn_engine_t srn_engine_t;
typedef struct srn_context_t srn_context_t;
typedef struct srn_value_t srn_value_t;
typedef struct srn_error_t srn_error_t;
typedef struct srn_fiber_t srn_fiber_t;
typedef struct srn_scheduler_t srn_scheduler_t;

// Default usable stack size selected when srn_fiber_make receives stack_size 0.
// A fiber stack is fixed and cannot grow (see the fibers chapter), so the
// default must hold realistic call chains yet stay cheap to reserve in bulk.
// 128 KiB strikes that balance: deep enough for the runtime's C and JIT frames,
// while lazy page commit means a shallow fiber faults in only the one or two
// pages it touches and leaves the rest a virtual reservation. For scale, an OS
// thread stack (~8 MiB) is far too large to spawn fibers by the thousand, and a
// few KiB would overflow on modest nesting. Override per fiber through
// srn_fiber_make's stack_size argument.
#define SRN_FIBER_DEFAULT_STACK_SIZE (128U * 1024U)

// -----------------------------------------------------------------------------
// Saved machine context
// -----------------------------------------------------------------------------
// The saved context of a suspended fiber is a single word: its stack pointer at
// the moment it was switched away from. The callee-saved registers live on the
// fiber's own stack, pushed by srn_fiber_swap and popped when it is resumed.
typedef struct srn_fiber_ctx_t {
  void *sp;
} srn_fiber_ctx_t;

// -----------------------------------------------------------------------------
// Stack
// -----------------------------------------------------------------------------
// One stack per fiber, mapped with a guard page at the low end so an overflow
// faults deterministically instead of corrupting a neighbour.
// the layout is like:
////
// |... frames ...|... guard page ...|
// ^ start        ^ limit            ^ guard
//
// It is a bit unintuitive to see the guard pointing at the end of the the
// region, but conventionally, the guard is an OS page and since the stack
// grows downward and allocations normally grow upward, guard is actually
// the address that OS (POSIX in this example) will return to us as the starting
// point of the memory region. Or to put it in different terms, we store the
// stack frames, starting from the end of the allocated memory for the region
// and move toward the start of the allocated memory.
typedef struct srn_fiber_stack_t {
  // High end, stack pointer initialises to this address
  void *start;
  // Low end of usable region
  void *limit;
  // The protected page to detect stack overflows
  void *guard;
} srn_fiber_stack_t;

// -----------------------------------------------------------------------------
// Lifecycle
// -----------------------------------------------------------------------------
typedef enum srn_fiber_state_e : uint8_t {
  // Created, stack mapped, never resumed
  SRN_FIBER_NEW = 0,
  // On the run queue, eligible to run
  SRN_FIBER_READY,
  // Currently executing
  SRN_FIBER_RUNNING,
  // Parked off the run queue, awaits srn_fiber_ready
  SRN_FIBER_SUSPENDED,
  // Entry returned; result and error are final
  SRN_FIBER_DONE,
} srn_fiber_state_t;

// The function a fiber runs. Allocations made through `ctx` land in the
// context's block.
// TODO(lxsameer): The shape is generic until code generation produces
// fibers, at which point it adopts the Serene ABI.
typedef srn_value_t *(*srn_fiber_entry_t)(srn_context_t *ctx, void *arg);

struct srn_fiber_t {
  // Saved stack pointer (see srn_fiber_ctx_t)
  srn_fiber_ctx_t fiber_ctx;
  srn_fiber_stack_t stack;
  srn_fiber_state_t state;
  srn_context_t *ctx;
  srn_fiber_entry_t entry;
  void *arg;
  // Set when state reaches SRN_FIBER_DONE
  srn_value_t *result;
  // Set on SRN_FIBER_DONE if the fiber errored
  srn_error_t *error;
  // AddressSanitizer bookkeeping across switches
  void *fake_stack;
  // Intrusive link threading this fiber onto one of the scheduler's
  // singly-linked lists (the ready run queue, or a wait queue) without a
  // separate node allocation: the next pointer lives in the fiber itself. A
  // fiber belongs to at most one such list at a time, so one link suffices.
  srn_fiber_t *link;
  // For debugging purposes
  const char *name;
};

// -----------------------------------------------------------------------------
// Scheduler
// -----------------------------------------------------------------------------
[[nodiscard]] [[gnu::nonnull(1)]] srn_scheduler_t *
srn_sched_make(srn_engine_t *engine);

[[gnu::nonnull(1)]] void srn_sched_run(srn_scheduler_t *sched);

// -----------------------------------------------------------------------------
// Fibers
// -----------------------------------------------------------------------------
// Create a fiber that will run entry(ctx, arg). The fiber
// allocates into its block and never releases it. A `stack_size` of 0 selects
// SRN_FIBER_DEFAULT_STACK_SIZE.
[[nodiscard]] [[gnu::nonnull(1, 2, 3)]] srn_fiber_t *
srn_fiber_make(srn_context_t *ctx, srn_scheduler_t *sched,
               srn_fiber_entry_t entry, void *arg, size_t stack_size);

// Yield cooperatively: re-enqueue the running fiber and run the next ready one.
[[gnu::nonnull(1)]] void srn_fiber_yield(srn_scheduler_t *sched);

// Park the running fiber off the run queue until a party calls srn_fiber_ready.
[[gnu::nonnull(1)]] void srn_fiber_suspend(srn_scheduler_t *sched);

// Mark a suspended fiber runnable again. This is the seam an IO reactor,
// timer, or peer fiber uses to wake a fiber when the event it awaited occurs.
[[gnu::nonnull(1)]] void srn_fiber_ready(srn_fiber_t *fiber);

// Suspend the caller until `fiber` finishes, then return its result.
[[gnu::nonnull(1, 2)]] srn_value_t *srn_fiber_join(srn_scheduler_t *sched,
                                                   srn_fiber_t *fiber);

// The fiber currently running on this thread (the bootstrap fiber if none).
srn_fiber_t *srn_fiber_current(void);

// -----------------------------------------------------------------------------
// Context switch (rt/fiber/switch_*.S, with a POSIX ucontext fallback)
// -----------------------------------------------------------------------------
// Save the current execution context into `from`, restore `to`, and resume on
// `to`'s stack. Returns, on `from`'s stack, when a fiber later switches back
// into `from`.
[[gnu::nonnull(1, 2)]] void srn_fiber_swap(srn_fiber_ctx_t *from,
                                           srn_fiber_ctx_t *to);

// Initialise a fresh fiber context so the first srn_fiber_swap into it begins
// executing fn(arg) on `stack`.
//
// `fn` is the fiber's entry: a `void (*)(void *)` that runs on the new stack
// and receives `arg`. It must NEVER return -- there is no frame beneath it, so
// a return traps in the trampoline. Instead it transfers control away with
// srn_fiber_switch (to yield) or srn_fiber_switch_final (when finished), and as
// its first action it calls srn_fiber_on_entry(). Typical shape:
//
//   static void worker(void *arg) {
//     srn_fiber_on_entry(&scheduler);        // hand the switch to the
//     sanitizer
//     ... do the fiber's work using arg ...
//     srn_fiber_switch_final(&scheduler);    // finished; never returns
//   }
[[gnu::nonnull(1, 3)]] void srn_fiber_ctx_make(srn_fiber_ctx_t *fiber_ctx,
                                               srn_fiber_stack_t stack,
                                               void (*fn)(void *), void *arg);

// Switch from `from` to `to`, both live fibers, telling AddressSanitizer about
// the stack change. `from` resumes where it left off when something later
// switches back into it.
[[gnu::nonnull(1, 2)]] void srn_fiber_switch(srn_fiber_t *from,
                                             srn_fiber_t *to);

// Like srn_fiber_switch, but for a fiber that has finished and must not be
// resumed: control transfers to `to` and never comes back. The fiber's entry
// function therefore ends at this call -- any code after it is unreachable,
// which is why this is [[noreturn]]. Nothing is freed here; the spent fiber's
// stack is left frozen and reclaimed later by its owner (the scheduler reaps a
// finished fiber and frees its stack via srn_fiber_stack_free).
[[noreturn]] [[gnu::nonnull(1)]] void srn_fiber_switch_final(srn_fiber_t *to);

// Call as the first action inside a fresh fiber's entry. `from` is the fiber
// that started this one (the scheduler, or the bootstrap thread fiber). It
// completes the switch for AddressSanitizer and, since `from`'s stack bounds
// only become discoverable here, records them into `from` so a later switch
// back is tracked. `from` may be null. A no-op when the sanitizer is not in
// use.
void srn_fiber_on_entry(srn_fiber_t *from);

// Represent the calling OS thread as the running fiber ("#0"), so the scheduler
// or a test can switch away from it and back. The thread's stack bounds are not
// queried here (there is no portable way); under the sanitizer they are
// recorded by the first fiber's srn_fiber_on_entry. The saved context is
// written by the first switch away.
[[gnu::nonnull(1)]] void srn_fiber_init_thread(srn_fiber_t *f);

// -----------------------------------------------------------------------------
// Stack provider (rt/fiber/stack_*.c)
// -----------------------------------------------------------------------------
// Allocate a stack of at least `size` usable bytes plus a guard page, or
// SRN_FIBER_DEFAULT_STACK_SIZE when `size` is 0. Platform specific.
[[nodiscard]] srn_fiber_stack_t srn_fiber_stack_alloc(size_t size);
void srn_fiber_stack_free(srn_fiber_stack_t stack);

// -----------------------------------------------------------------------------
// Helpers
// -----------------------------------------------------------------------------
static inline size_t srn_fiber_stack_size(srn_fiber_stack_t s) {
  return (size_t)((char *)s.start - (char *)s.limit);
}
