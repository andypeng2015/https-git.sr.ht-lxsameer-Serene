/*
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

#include "utils/hamt.h"

#include "common.h"
#include "memory/arena.h"

#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef unsigned char byte;
typedef ptrdiff_t size;
typedef uintptr_t uptr;
typedef uint64_t uint64;

// TODO: Replace the FNV-1a hash below with xxHash
uint64_t hamt_hash(const void *data, size_t len) {
  const unsigned char *p = (const unsigned char *)data;
  uint64_t h             = UINT64_C(0xcbf29ce484222325); // offset basis
  const uint64_t prime   = UINT64_C(0x00000100000001B3); // FNV prime

  for (size_t i = 0; i < len; ++i) {
    h ^= (uint64_t)p[i];
    h *= prime;
  }
  return h;
}

bool equals(HamtObject a, HamtObject b) {
  return a.len == b.len && !memcmp(a.data, b.data, a.len);
}

/* HamtObject *_hamt_insert(_Atomic(HamtNode *) *node, HamtObject *key, Arena
 * *a) { */
/*   CHECK_PTR(node); */
/*   CHECK_PTR(key); */
/*   CHECK_PTR(a); */

/*   uint64_t h = hamt_hash(key); */
/*   for (;;) { */
/*     // Load current node atomically */
/*     HamtMap *n = atomic_load_explicit(map, memory_order_acquire); */

/*     // Case A: Empty slot */
/*     if (!n) { */
/*       LOG_TRACE("Hamt: Landed on an empty slot") */

/*       // Snapshot arena state for rollback */
/*       Snapshot sn        = arena_snapshot(a); */
/*       HamtNode *new_node = arena_alloc(a, HamtNode); */

/*       if (!new_node) { */
/*         LOG_WARN("Arena %#x is out of space", a); */
/*         return nullptr; */
/*       } */

/*       // Initialize new node */
/*       new_node->key   = key; */
/*       new_node->value = value; */

/*       // TODO: We need to take care of this in the arena level */
/*       for (int i = 0; i < 4; ++i) { */
/*         // Zero out the children */
/*         atomic_store_explicit(&new_node->children[i], nullptr, */
/*                               memory_order_relaxed); */
/*       } */

/*       // Publish node atomically (install it if map is still empty) */
/*       HamtMap *expected = NULL; */
/*       if (atomic_compare_exchange_weak_explicit(map, &expected, new_node, */
/*                                                 memory_order_release, */
/*                                                 memory_order_acquire)) { */
/*         // Node inserted */
/*         return &new_node->value; */
/*       } */

/*       // Faild, the node exists probably a conflict or another thread beat us
 * to */
/*       // it */
/*       arena_rollback(a, sn); */
/*       // retry with the winner’s node */
/*       continue; */
/*     } */

/*     // Case B: Key matches this node */
/*     if (equals(n->key, key)) { */
/*       return &n->value; */
/*     } */

/*     // Case C: Descend into correct child */
/*     // bottom 2 bits */
/*     unsigned idx = (unsigned)(h & 3u); */
/*     // shift hash for next level */
/*     h >>= 2; */
/*     // move to child pointer slot */
/*     map = &n->child[idx]; */
/*   } */
/* } */
