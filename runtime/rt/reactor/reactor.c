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

  switch (reactor->ctx->engine->config.reactor.backend) {
  case SRN_REACTOR_EPOLL:
    reactor->backend = &srn_reactor_backend_epoll;
    break;
  default:
    PANIC("IO backend is not implemented yet");
  }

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
  // Break the reactor out of its wait so it observes
  // `running == false` and exits, rather than blocking until some descriptor
  // happens to fire.
  reactor->backend->wake(reactor);
  srn_thread_join(&reactor->thread);
  reactor->backend->shutdown(reactor);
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

void srn_reactor_submit(srn_reactor_t *reactor, size_t channel,
                        const srn_reactor_io_request_t *request) {
  PANIC_IF_NULL(reactor);
  PANIC_IF_NULL(request);
  PANIC_IF(channel >= reactor->nchannels, "reactor: channel id out of range");

  // Count the op as in flight BEFORE the request becomes visible to the reactor
  // thread. If the bump came after the push, the reactor could complete the op
  // and the consumer could call srn_reactor_op_done before the bump ran --
  // underflowing the counter and breaking quiescence.
  atomic_fetch_add(&reactor->inflight, 1);

  // The SQ is single-producer: the worker that owns this channel. Spin if it is
  // momentarily full; the reactor thread is the sole consumer and will drain
  // it.
  srn_reactor_io_channel_t *ch = &reactor->channels[channel];
  while (!srn_spsc_ring_push(ch->sq, request)) {
    // SQ full; the reactor will drain it. Retry.
  }

  // Rouse the reactor so it drains the new request at once instead of waiting
  // out its idle timeout.
  reactor->backend->wake(reactor);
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
  case SRN_REACTOR_IO_READ:
  case SRN_REACTOR_IO_WRITE:
  case SRN_REACTOR_IO_ACCEPT:
  case SRN_REACTOR_IO_CONNECT:
  case SRN_REACTOR_IO_RECVFROM:
  case SRN_REACTOR_IO_SENDTO:
  case SRN_REACTOR_IO_RECVMSG:
  case SRN_REACTOR_IO_SENDMSG:
  case SRN_REACTOR_IO_POLL:
    // Descriptor ops go to the backend: it arms the fd and posts the completion
    // when it is ready. The backend reports its own failures through a
    // completion, so there is nothing to check here.
    r->backend->submit(r, channel, req);
    break;

  case SRN_REACTOR_IO_SLEEP:
    PANIC("reactor: SLEEP is not implemented yet");

  case SRN_REACTOR_IO_CANCEL:
    PANIC("reactor: CANCEL is not implemented yet");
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
    // Block until something happens. Three things wake the reactor: a kernel
    // event (descriptor readiness), a submission nudge (srn_reactor_submit
    // wakes us after queuing), and shutdown (also a nudge). There is nothing to
    // poll for, so the wait is indefinite.
    // TODO(lxsameer): once the timer subsystem lands, bound this by the next
    // timer deadline instead of -1 (timer_next_timeout / timer_fire_expired).
    r->backend->wait(r, -1);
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

  // Bring the backend up now that nchannels is known: its op pool is sized from
  // the channel count, so it cannot be initialized before activation.
  srn_error_t *err = reactor->backend->init(reactor);
  PANIC_IF(err != nullptr, err->msg);

  atomic_store_explicit(&reactor->running, true, memory_order_release);
  PANIC_IF(srn_thread_spawn(&reactor->thread, reactor_thread_main, reactor) != SRN_THREAD_OK,
           "reactor: failed to spawn the reactor thread");
}
