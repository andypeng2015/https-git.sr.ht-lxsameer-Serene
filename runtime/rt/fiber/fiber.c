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

#include "serene/rt/fiber.h"

#include "serene/rt/context.h"
#include "serene/utils.h"

#include <string.h>

#if defined(__x86_64__)
#include "serene/rt/fiber/arch/stack_x86_64.h"
#else
#error "No stack definition for your CPU arch"
#endif

// -----------------------------------------------------------------------------
// ASan compatibility layer
// -----------------------------------------------------------------------------
// Detect AddressSanitizer: clang exposes __has_feature, while gcc and newer
// clang also define __SANITIZE_ADDRESS__.
#if defined(__SANITIZE_ADDRESS__)
#define SRN_ASAN 1
#elif defined(__has_feature)
#if __has_feature(address_sanitizer)
#define SRN_ASAN 1
#endif
#endif
#ifndef SRN_ASAN
#define SRN_ASAN 0
#endif

#if SRN_ASAN
// Declared directly rather than via <sanitizer/common_interface_defs.h> to
// avoid a hard dependency on the sanitizer headers. These tell ASan when
// execution moves between stacks, so it does not mistake a fiber switch for
// corruption.
// NOLINTBEGIN(bugprone-*, cert-dcl*)
extern void __sanitizer_start_switch_fiber(void **fake_save, const void *bottom, size_t size);
extern void __sanitizer_finish_switch_fiber(void *fake_save, const void **bottom_old,
                                            size_t *size_old);
// NOLINTEND(bugprone-*, cert-dcl*)
#endif

// -----------------------------------------------------------------------------
// Fiber management
// -----------------------------------------------------------------------------

// Compiled without AddressSanitizer instrumentation: in stack-use-after-return
// mode ASan would place `from`/`to` on a fake stack that
// __sanitizer_start_switch_fiber releases before srn_fiber_swap reads them.
[[gnu::no_sanitize_address]] void srn_fiber_switch(srn_fiber_t *from, srn_fiber_t *to) {
#if SRN_ASAN
  const size_t size = srn_fiber_stack_size(to->stack);
  __sanitizer_start_switch_fiber(&from->fake_stack, to->stack.limit, size);
#endif
  srn_fiber_swap(&from->fiber_ctx, &to->fiber_ctx);
#if SRN_ASAN
  __sanitizer_finish_switch_fiber(from->fake_stack, nullptr, nullptr);
#endif
}

[[gnu::no_sanitize_address]] void srn_fiber_switch_final(srn_fiber_t *to) {
#if SRN_ASAN
  // A nullptr fake-stack tells ASan the current fiber is finished and will not
  // resume, so it can discard the bookkeeping rather than leak it.
  const size_t size = srn_fiber_stack_size(to->stack);
  __sanitizer_start_switch_fiber(nullptr, to->stack.limit, size);
#endif
  // srn_fiber_swap always writes the outgoing sp somewhere. This fiber is done,
  // so discard it. Control loads `to` and never comes back.
  srn_fiber_ctx_t discard;
  srn_fiber_swap(&discard, &to->fiber_ctx);
  SHOULD_NOT_HAPPEN;
}

[[gnu::no_sanitize_address]] void srn_fiber_on_entry(srn_fiber_t *from) {
#if SRN_ASAN
  // A nullptr fake-stack: a fresh fiber has no previously saved bookkeeping.
  // The out-params report the stack this fiber was started from -- this is the
  // one chance to learn `from`'s bounds (there is no portable way to query a
  // thread's own stack), and a later switch back to `from` needs them, so
  // record them. They flow through the sanitizer rather than libc.
  const void *bottom = nullptr;
  size_t size = 0;
  __sanitizer_finish_switch_fiber(nullptr, &bottom, &size);
  if (from != nullptr) {
    // ASan reports the came-from stack as (bottom, size). The struct keeps the
    // low and high boundaries, so limit = bottom and start = bottom + size.
    from->stack.limit = (void *)bottom;
    from->stack.start = (char *)bottom + size;
  }
#else
  UNUSED(from);
#endif
}

void srn_fiber_init_thread(srn_fiber_t *f) {
  // Represent the calling thread as the running fiber. Its stack bounds are not
  // queried here (there is no portable way). Under the sanitizer the first
  // fiber's srn_fiber_on_entry records them. The saved context (fiber_ctx)
  // stays empty, and the first switch away from the thread fills it.
  memset(f, 0, sizeof(*f));
  f->state = SRN_FIBER_RUNNING;
  f->name = "thread";
}

static void srn_fiber_launcher(void *fiber_ptr) {
  PANIC_IF_NULL(fiber_ptr);

  srn_fiber_t *fiber = (srn_fiber_t *)fiber_ptr;
  // The resumer is the worker loop that switched us in: on_entry records its
  // stack bounds, and switch_final hands control back to it when the entry
  // returns.
  srn_fiber_on_entry(srn_fiber_worker_loop());
  // The worker loop already set the state to RUNNING before switching in, for
  // both the first run and every resume, so it is not set again here.
  srn_value_t *v = fiber->entry(fiber->ctx, fiber->arg);
  PANIC_IF_NULL(v);
  fiber->result = v;
  fiber->state = SRN_FIBER_DONE;
  srn_fiber_switch_final(srn_fiber_worker_loop());
}

srn_fiber_t *srn_fiber_make(srn_context_t *ctx, srn_scheduler_t *sched, srn_fiber_entry_t entry,
                            void *arg, size_t stack_size) {

  srn_fiber_t *f = ALLOC(ctx, srn_fiber_t);
  memset((void *)f, 0, sizeof(srn_fiber_t));

  // TODO(lxsameer): Make the fiber stack configurable via cli arg or something.
  // This is the acquire side of the stack-ring TODO in fiber.h: a pooled stack
  // would be pulled from the per-thread ring here, falling back to a fresh
  // mapping only on a miss.
  f->stack = srn_fiber_stack_alloc(stack_size);
  f->ctx = ctx;
  f->state = SRN_FIBER_NEW;
  f->entry = entry;
  f->arg = arg;
  srn_fiber_ctx_make(&f->fiber_ctx, f->stack, &srn_fiber_launcher, (void *)f);

  // Register before enqueuing: the scheduler must know about the fiber for its
  // whole life, independent of which queue (if any) it currently sits on. The
  // registry is how a SUSPENDED fiber, off every run queue, stays reachable for
  // cleanup and cancellation.
  srn_sched_register(sched, f);

  // TODO(lxsameer): revisit whether make should auto-enqueue (spawn semantics)
  // or stay NEW and require an explicit srn_fiber_ready to start. For now
  // make == spawn: the fiber is runnable the moment it is created.
  srn_sched_enqueue(sched, f);
  return f;
}
