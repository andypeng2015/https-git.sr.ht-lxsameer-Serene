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

/** @file
 A single-producer, single-consumer ring of fixed-size elements.

 One side pushes, the other pops, with no lock between them. The producer owns
 `tail` and the consumer owns `head`; both are monotonic counters, so the live
 slot for an index is `index & mask` and the capacity is a power of two. The
 acquire/release pairing makes it correct on weakly ordered processors, not only
 x86: a push releases the written element through `tail`, which the consumer
 reads with acquire; a pop releases the freed slot through `head`, which the
 producer reads with acquire.

 Each channel uses two of these: a submission ring (worker pushes, reactor pops)
 and a completion ring (reactor pushes, worker pops). The buffer is owned by the
 caller; the ring only indexes it.
*/

#pragma once

#include <stdatomic.h>
#include <stdbool.h>
#include <stddef.h>

#include <string.h>

typedef struct srn_io_ring_t {
  /// Consumer index. Only the consumer advances it.
  _Atomic size_t head;
  /// Producer index. Only the producer advances it.
  _Atomic size_t tail;
  size_t cap;
  size_t mask;
  size_t elem_size;
  /// `cap * elem_size` bytes, owned by the caller.
  unsigned char *buf;
} srn_io_ring_t;

/// Set up a ring over `buf`. `cap` must be a power of two, and `buf` must hold
/// at least `cap * elem_size` bytes.
static inline void srn_io_ring_init(srn_io_ring_t *r, unsigned char *buf,
                                    size_t cap, size_t elem_size) {
  atomic_init(&r->head, 0);
  atomic_init(&r->tail, 0);
  r->cap       = cap;
  r->mask      = cap - 1;
  r->elem_size = elem_size;
  r->buf       = buf;
}

/// Producer side. Copy `*elem` into the ring. Returns false when the ring is
/// full, leaving it unchanged.
static inline bool srn_io_ring_push(srn_io_ring_t *r, const void *elem) {
  const size_t t = atomic_load_explicit(&r->tail, memory_order_relaxed);
  const size_t h = atomic_load_explicit(&r->head, memory_order_acquire);
  if (t - h >= r->cap) {
    return false;
  }
  memcpy(r->buf + (t & r->mask) * r->elem_size, elem, r->elem_size);
  atomic_store_explicit(&r->tail, t + 1, memory_order_release);
  return true;
}

/// Consumer side. Copy one element into `*out`. Returns false when the ring is
/// empty, leaving `*out` untouched.
static inline bool srn_io_ring_pop(srn_io_ring_t *r, void *out) {
  const size_t h = atomic_load_explicit(&r->head, memory_order_relaxed);
  const size_t t = atomic_load_explicit(&r->tail, memory_order_acquire);
  if (h == t) {
    return false;
  }
  memcpy(out, r->buf + (h & r->mask) * r->elem_size, r->elem_size);
  atomic_store_explicit(&r->head, h + 1, memory_order_release);
  return true;
}

/// Whether the ring currently holds no elements. For the consumer this is
/// exact; for any other observer it is a hint.
static inline bool srn_io_ring_empty(const srn_io_ring_t *r) {
  return atomic_load_explicit(&r->head, memory_order_acquire) ==
         atomic_load_explicit(&r->tail, memory_order_acquire);
}
