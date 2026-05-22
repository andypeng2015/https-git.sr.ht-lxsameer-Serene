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
#include "serene/rt/maps.h"

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/engine.h"
#include "serene/rt/errors.h"
#include "serene/rt/impl/hashmap.h"
#include "serene/rt/pairs.h"
#include "serene/rt/protocols.h"
#include "serene/utils.h"

srn_value_t *srn_map_empty(srn_context_t *ctx, srn_metadata_t *metadata) {
  PANIC_IF_NULL(ctx);
  srn_map_t *m = ALLOC(ctx, srn_map_t);
  m->inner = hmap_empty(ctx);
  return srn_value_make(ctx, VMap, metadata, (void *)m);
}

srn_value_t *srn_map_assoc(srn_context_t *ctx, srn_metadata_t *metadata, srn_value_t *map,
                           srn_value_t *key, srn_value_t *value) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(map);
  PANIC_IF_NULL(key);
  PANIC_IF_NULL(value);
  if (!IS_A(map, VMap)) {
    return srn_errors_make_error(ctx, metadata, ABSURD, "expected a map");
  }

  // The hmap key is the value's xxhash32. Hash collisions silently merge two
  // distinct keys; acceptable for now (move to xxhash64 if collisions bite).
  srn_hash_t *h = ALLOC(ctx, srn_hash_t);
  *h = srn_value_hash(ctx, key);
  hmap_key_t *k = hmap_make_key(ctx, h, sizeof(*h));

  // Store the original (key, value) pair so iteration / lookup can recover
  // the user-visible key.
  srn_value_t *entry = srn_pair_make(ctx, metadata, key, value);

  srn_map_t *old = AS_MAP(map);
  srn_map_t *neu = ALLOC(ctx, srn_map_t);
  neu->inner = hmap_insert(ctx, &old->inner, k, (void *)entry);
  return srn_value_make(ctx, VMap, metadata, (void *)neu);
}
