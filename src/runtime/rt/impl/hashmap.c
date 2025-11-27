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

#include "serene/rt/impl/hashmap.h"

#include <stdint.h>

#include "serene/rt/context.h"
#include "serene/rt/engine.h"
#include "serene/utils.h"

#include <string.h> // memcpy, memcmp

// Notes:
// - Persistent: old nodes are never mutated.
// - hmap_node_t->entries is a single mixed array. Positions are determined by
//   the ascending order of set bits in (datamap | nodemap). For a given bit:
//     * if bit ∈ datamap  -> entries[idx] is (hmap_kv_entry_t*)
//     * if bit ∈ nodemap  -> entries[idx] is (hmap_node_t*) OR a tagged
//     collision*
// - Collision lists are stored in child positions (nodemap bit set) by
// tagging
//   the pointer's LSB = 1. Normal child nodes have LSB = 0.
//
//   * Collisions are linked lists that form an associated list.
//
// Safety: pointers returned by srn_allocate are naturally aligned. We only use
// LSB tagging for child pointers (never for kv pointers). Untag before deref.

hmap_t hmap_empty(srn_context_t *ctx) {
  UNUSED(ctx);
  hmap_t map = {.maybe_error = nullptr, .len = 0, .root = nullptr};
  return map;
}
