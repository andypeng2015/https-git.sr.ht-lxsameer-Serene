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
#include "serene/rt/reactor.h"

#include "backend.h"
#include "internal.h"
#include "serene/rt/engine.h"
#include "serene/rt/impl/spsc_ring.h"
#include "serene/rt/mm/interface.h"
#include "serene/utils.h"

// A magnitude of 8 corresponds to 256 slot on the ring
// -----------------------------------------------------------------------------
// Lifecycle
// -----------------------------------------------------------------------------
srn_reactor_t *srn_reactor_init(srn_engine_t *engine) {
  PANIC_IF_NULL(engine);

  srn_reactor_t *reactor =
      srn_mm_immortal_allocate_aligned(engine->mm, sizeof(srn_reactor_t), alignof(srn_reactor_t));
  PANIC_IF_NULL(reactor);

  // This will allocate a root context which will have its own block of memory
  reactor->ctx = srn_context_make(engine);
  PANIC_IF_NULL(reactor->ctx);

  reactor->backend = nullptr;
  reactor->backend_state = nullptr;
  reactor->channels = nullptr;
  reactor->nchannels = 0;
  reactor->notify = nullptr;

  atomic_init(&reactor->running, false);
  atomic_init(&reactor->inflight, 0);

  return reactor;
}

void srn_reactor_shutdown(srn_reactor_t *reactor) {
  // Never activated, or already shut down. Nothing to release.
  RETURN_IF_NULL(reactor)
  if (!atomic_load_explicit(&reactor->running, memory_order_acquire)) {
    return;
  }

  atomic_store_explicit(&reactor->running, false, memory_order_release);
  srn_thread_join(&reactor->thread);

  // reactor->backend->shutdown(reactor);
}

// -----------------------------------------------------------------------------
// Completions
// -----------------------------------------------------------------------------
void srn_reactor_post_completion(srn_reactor_t *reactor, size_t channel,
                                 srn_reactor_io_completion_t completion) {
  srn_reactor_io_channel_t *ch = &reactor->channels[channel];
  while (!srn_spsc_ring_push(ch->cq, &completion)) {
    // The completion queue is full because its consumer has not drained it. It
    // is the sole consumer and will reap; spin until a slot frees.
  }

  // The in-flight count is dropped by the consumer through srn_reactor_op_done,
  // not here. A fiber's waiter must be readied before the op counts as gone, or
  // quiescence could fire in the gap between posting and readying.
  if (reactor->notify != nullptr) {
    reactor->notify(reactor->ctx->engine->scheduler, channel);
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

size_t srn_reactor_reap(srn_reactor_t *reactor, size_t channel, srn_reactor_io_completion_t *out,
                        size_t max) {
  PANIC_IF_NULL(reactor);
  PANIC_IF_NULL(out);
  PANIC_IF(channel >= reactor->nchannels, "reactor: channel id out of range");

  srn_reactor_io_channel_t *ch = &reactor->channels[channel];
  size_t n = 0;

  while (n < max && (int)srn_spsc_ring_pop(ch->cq, &out[n])) {
    n++;
  }

  return n;
}

bool srn_reactor_channel_has_completions(srn_reactor_t *reactor, size_t channel) {
  PANIC_IF_NULL(reactor);
  PANIC_IF(channel >= reactor->nchannels, "reactor: channel id out of range");
  return (!srn_spsc_ring_empty(reactor->channels[channel].cq)) != 0;
}

// -----------------------------------------------------------------------------
// The reactor thread
// -----------------------------------------------------------------------------
static void process_request(srn_reactor_t *r, size_t channel, const srn_reactor_io_request_t *req) {
  switch (req->op) {
  case SRN_REACTOR_IO_NOP:
    srn_reactor_post_completion(
        r, channel, (srn_reactor_io_completion_t){.fiber_data = req->fiber_data, .result = 0});
    break;
  default:
    PANIC("Not implemented yet");
  }
}

static void drain_submissions(srn_reactor_t *r) {
  srn_reactor_io_request_t req;
  // TODO(lxsameer): Should we make this configurable via a policy or something?
  // For example, pop from each channel once vs pop all the SQEs per channel
  for (size_t c = 0; c < r->nchannels; c++) {
    while (srn_spsc_ring_pop(r->channels[c].sq, &req)) {
      process_request(r, c, &req);
    }
  }
}

static void reactor_thread_main(void *arg) {
  srn_reactor_t *r = (srn_reactor_t *)arg;
  while (atomic_load_explicit(&r->running, memory_order_acquire)) {
    drain_submissions(r);
    /* int64_t timeout = timer_next_timeout(r); */
    /* r->backend->wait(r, timeout); */
    /* timer_fire_expired(r); */
  }
}

void srn_reactor_activate(srn_reactor_t *reactor, size_t nchannels, srn_reactor_notify_fn notify) {

  PANIC_IF_NULL(reactor);
  PANIC_IF(nchannels == 0, "reactor: at least one channel is required");

  reactor->notify = notify;
  reactor->nchannels = nchannels;

  // The ring size is a runtime knob; both rings of every channel use it.
  const size_t ring_mag = reactor->ctx->engine->config.reactor.ring_magnitude;

  reactor->channels = ALLOCN(reactor->ctx, srn_reactor_io_channel_t, nchannels);
  PANIC_IF_NULL(reactor->channels);

  for (size_t c = 0; c < nchannels; c++) {
    // Setup the SQ of the channel
    reactor->channels[c].sq =
        srn_spsc_ring_make(reactor->ctx, ring_mag, sizeof(srn_reactor_io_request_t));
    PANIC_IF_NULL(reactor->channels[c].sq);
    PANIC_IF(HAS_ERROR(*reactor->channels[c].sq), reactor->channels[c].sq->maybe_error->msg);

    // Setup the CQ of the channel
    reactor->channels[c].cq =
        srn_spsc_ring_make(reactor->ctx, ring_mag, sizeof(srn_reactor_io_completion_t));
    PANIC_IF_NULL(reactor->channels[c].cq);
    PANIC_IF(HAS_ERROR(*reactor->channels[c].cq), reactor->channels[c].cq->maybe_error->msg);
  }

  // Selecting the backend.
  // TODO(lxsameer): On platfroms that we support multiple backends like linux
  // we should expose the choice to user via a CLI arg
  /* #if defined(__linux__) */
  /*   PANIC_IF(!srn_reactor_backend_epoll.init(reactor), */
  /*            "reactor: the epoll backend failed to initialise"); */
  /*   reactor->backend = &srn_reactor_backend_epoll; */
  /* #else */
  /*   PANIC("reactor: no backend is available for this platform"); */
  /* #endif */

  atomic_store_explicit(&reactor->running, true, memory_order_release);
  PANIC_IF(srn_thread_spawn(&reactor->thread, reactor_thread_main, reactor) != SRN_THREAD_OK,
           "reactor: failed to spawn the reactor thread");
}
