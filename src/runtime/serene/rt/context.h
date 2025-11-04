/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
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
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct srn_jit_i srn_jit_i;
typedef struct srn_gc_i srn_gc_i;

typedef struct srn_context_t srn_context_t;
typedef uintptr_t object_id_t;

#define SRN_HASH_TYPE uint32_t
#define SRN_SEED_TYPE uint32_t

typedef SRN_HASH_TYPE srn_hash_t;
typedef SRN_SEED_TYPE srn_seed_t;

typedef struct srn_context_t {
  // An unsigned counter to allocate object ids atomically. Any object in Serene
  // must have a unique id, this id is not guaranteed to be the same on each
  // run. We use this id as the routing key on the context level to connect
  // different pieces of information related to the same object together.
  _Atomic object_id_t id_counter;

  const srn_gc_i *gc;
  srn_jit_i *engine;
  // We use the seed for hashing and the value will be generated at random
  // for each new context. There's concern about hashmap collioson DoS attacks
  // but as far as I can see other compilers are doing a similar thing with
  // a non-cryptographic hashing function. we use xxHash but others are
  // using the non-cryptographic version of SipHash with a random seed as
  // well.
  srn_seed_t seed;

} srn_context_t;

// Context LifeCycle
srn_context_t *srn_make_context(void);
[[gnu::nonnull(1)]] int srn_shutdown_context(srn_context_t *ctx);

// Memory management
[[gnu::nonnull(1)]] void *srn_allocate(const srn_context_t *ctx, size_t size);
[[gnu::nonnull(1)]] void *srn_atomic_alloc(const srn_context_t *ctx,
                                           size_t size);
[[gnu::nonnull(1, 2)]] void *srn_relloc(const srn_context_t *ctx, void *ptr,
                                        size_t size);
[[gnu::nonnull(1, 2)]] void srn_release(const srn_context_t *ctx, void *ptr);

#define ALLOC(ctx, T)     (T *)srn_allocate(ctx, sizeof(T))
#define ALLOCN(ctx, T, N) (T *)srn_allocate(ctx, sizeof(T) * (N))

// IDs

/* [[gnu::nonnull(1)]] object_id_t */
/* srn_allocate_object_id(const srn_context_t *ctx); */

// Hashing

[[gnu::nonnull(1)]]
srn_hash_t srn_hash(const srn_context_t *ctx, const void *data, size_t len);
