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
#include "serene/rt/sets.h"

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/engine.h"
#include "serene/rt/errors.h"
#include "serene/rt/impl/hashmap.h"
#include "serene/rt/protocols.h"
#include "serene/utils.h"

srn_value_t *srn_set_empty(srn_context_t *ctx, srn_metadata_t *metadata) {
  PANIC_IF_NULL(ctx);
  srn_set_t *s = ALLOC(ctx, srn_set_t);
  s->inner = hmap_empty(ctx);
  return srn_value_make(ctx, VSet, metadata, (void *)s);
}

srn_value_t *srn_set_conj(srn_context_t *ctx, srn_metadata_t *metadata, srn_value_t *set,
                          srn_value_t *value) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(set);
  PANIC_IF_NULL(value);
  if (!IS_A(set, VSet)) {
    return srn_errors_make_error(ctx, metadata, ABSURD, "expected a set");
  }

  // Same hash-as-key model as maps.
  srn_hash_t *h = ALLOC(ctx, srn_hash_t);
  *h = srn_value_hash(ctx, value);
  hmap_key_t *k = hmap_make_key(ctx, h, sizeof(*h));

  srn_set_t *old = AS_SET(set);
  srn_set_t *neu = ALLOC(ctx, srn_set_t);
  // The element itself is stored as the hmap value so iteration / membership
  // lookups can return the user-visible element back.
  neu->inner = hmap_insert(ctx, &old->inner, k, (void *)value);
  return srn_value_make(ctx, VSet, metadata, (void *)neu);
}
