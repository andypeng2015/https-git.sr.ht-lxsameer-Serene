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
#include "serene/utils.h"

#include <string.h> // memcpy, memcmp

// Notes:
// - Persistent: old nodes are never mutated.
// - hmap_node_t->entries is a single mixed array. Positions are determined by
//   the ascending order of set bits in (datamap | nodemap). For a given bit:
//     * if bit ∈ datamap  -> entries[idx] is (hmap_kv_entry_t*)
//     * if bit ∈ nodemap  -> entries[idx] is (hmap_node_t*) OR a tagged
//     collision*
// - Collision buckets are stored in child positions (nodemap bit set) by
// tagging
//   the pointer's LSB = 1. Normal child nodes have LSB = 0.
//
//   * Collision bucket layout:
//       struct hmap_collision_t {
//         hmap_hash_t full_hash;
//         size_t len;
//         hmap_kv_entry_t **items;
//       };
//
// Safety: pointers returned by srn_allocate are naturally aligned. We only use
// LSB tagging for child pointers (never for kv pointers). Untag before deref.

hmap_t hmap_empty(srn_context_t *ctx) {
  PANIC_IF_NULL(ctx);
  hmap_t map = {.maybe_error = nullptr, .len = 0, .root = nullptr};
  return map;
}

// -----------------------------------------------------------------------------
// Small bit helpers
// -----------------------------------------------------------------------------
static inline uint32_t popcnt32(uint32_t x) {
#if defined(__clang__) || defined(__GNUC__)
  return (uint32_t)__builtin_popcount(x);
#else
  x = x - ((x >> 1) & 0x55555555u);
  x = (x & 0x33333333u) + ((x >> 2) & 0x33333333u);
  return (((x + (x >> 4)) & 0x0F0F0F0Fu) * 0x01010101u) >> 24;
#endif
}

static inline hmap_bitmap_t bitpos(uint32_t frag) {
  return (hmap_bitmap_t)(1U << frag);
}

static inline uint32_t hash_fragment(hmap_hash_t h, uint32_t shift) {
  return (uint32_t)((h >> shift) & HMAP_MASK);
}

// In our mixed array, index = number of set bits in (datamap|nodemap) prior to
// `bit`. We use this to find the index of the key in question in the `entries`.
static inline uint32_t mixed_index(hmap_bitmap_t data_map,
                                   hmap_bitmap_t node_map, hmap_bitmap_t bit) {
  hmap_bitmap_t mask  = (hmap_bitmap_t)(bit - 1U);
  hmap_bitmap_t prior = (data_map | node_map) & mask;
  return popcnt32((uint32_t)prior);
}

static inline uint32_t count_node_total(hmap_bitmap_t data_map,
                                        hmap_bitmap_t node_map) {
  return popcnt32((uint32_t)(data_map | node_map));
}

// -----------------------------------------------------------------------------
// Pointer tagging for collision buckets
// -----------------------------------------------------------------------------
#define HMAP_PTR_TAG_MASK 1U

static inline bool is_tagged_collision(const void *p) {
  return ((uintptr_t)p & HMAP_PTR_TAG_MASK) != 0;
}
static inline void *tag_collision_ptr(void *p) {
  return (void *)((uintptr_t)p | (uintptr_t)HMAP_PTR_TAG_MASK);
}
static inline void *untag_collision_ptr(const void *p) {
  return (void *)(((uintptr_t)p) & ~HMAP_PTR_TAG_MASK);
}

// -----------------------------------------------------------------------------
// Collision bucket type
// -----------------------------------------------------------------------------
typedef struct hmap_collision_t {
  hmap_hash_t full_hash;
  size_t len;
  hmap_kv_entry_t **items; // array of pointers to kv entries
} hmap_collision_t;

static inline hmap_collision_t *collision_new(const srn_context_t *ctx,
                                              hmap_hash_t full_hash,
                                              hmap_kv_entry_t **items,
                                              size_t len) {
  hmap_collision_t *c = ALLOC(ctx, hmap_collision_t);
  PANIC_IF_NULL(c);
  c->full_hash = full_hash;
  c->len       = len;
  c->items     = len ? ALLOCN(ctx, hmap_kv_entry_t *, len) : nullptr;
  if (len && items) {
    memcpy(c->items, items, len * sizeof(hmap_kv_entry_t *));
  }
  return c;
}

static inline hmap_collision_t *
collision_clone_append(const srn_context_t *ctx, const hmap_collision_t *c,
                       hmap_kv_entry_t *kv) {
  hmap_collision_t *n = collision_new(ctx, c->full_hash, nullptr, c->len + 1);
  if (c->len)
    memcpy(n->items, c->items, c->len * sizeof(hmap_kv_entry_t *));
  n->items[c->len] = kv;
  return n;
}

static inline hmap_collision_t *
collision_clone_replace_val(const srn_context_t *ctx, const hmap_collision_t *c,
                            size_t idx, void *new_val) {
  hmap_collision_t *n = collision_new(ctx, c->full_hash, c->items, c->len);
  n->items[idx]       = ALLOC(ctx, hmap_kv_entry_t);
  PANIC_IF_NULL(n->items[idx]);
  // copy key/hash, replace value
  n->items[idx]->hash = c->items[idx]->hash;
  n->items[idx]->k    = c->items[idx]->k;
  n->items[idx]->v    = new_val;
  return n;
}

static inline hmap_node_t *node_new(const srn_context_t *ctx,
                                    hmap_bitmap_t data_map,
                                    hmap_bitmap_t node_map,
                                    uint32_t total_slots) {
  hmap_node_t *n = ALLOC(ctx, hmap_node_t);
  PANIC_IF_NULL(n);
  n->datamap = data_map;
  n->nodemap = node_map;
  n->entries = total_slots ? ALLOCN(ctx, hmap_data_t, total_slots) : nullptr;
  return n;
}

static inline hmap_node_t *node_clone(const srn_context_t *ctx,
                                      const hmap_node_t *src) {
  uint32_t total = count_node_total(src->datamap, src->nodemap);
  hmap_node_t *n = node_new(ctx, src->datamap, src->nodemap, total);
  if (total) {
    memcpy(n->entries, src->entries, total * sizeof(hmap_data_t));
  }
  return n;
}

// Insert brand-new entry into a previously empty bit: we must repack the mixed
// array.
static hmap_node_t *node_insert_new_entry(const srn_context_t *ctx,
                                          const hmap_node_t *src,
                                          hmap_bitmap_t bit,
                                          hmap_kv_entry_t *kvp) {
  hmap_bitmap_t new_data = src->datamap | bit;
  hmap_bitmap_t new_node = src->nodemap;
  uint32_t new_total     = count_node_total(new_data, new_node);
  hmap_node_t *n         = node_new(ctx, new_data, new_node, new_total);

  // Walk bits in ascending order; when we reach 'bit' (newly set), place new
  // kv. Otherwise copy from old in bit order.
  uint32_t di              = 0; // destination index
  uint32_t si              = 0; // source index over old mixed array
  hmap_bitmap_t merged_old = (src->datamap | src->nodemap);
  for (uint32_t lane = 0; lane < HMAP_BR; ++lane) {
    hmap_bitmap_t lane_bit = bitpos(lane);
    bool old_set           = (merged_old & lane_bit) != 0;
    bool new_set           = ((new_data | new_node) & lane_bit) != 0;
    if (!new_set) {
      continue;
    }
    if (lane_bit == bit && !old_set) {
      n->entries[di++] = (hmap_data_t)kvp;
    } else {
      // copy existing
      n->entries[di++] = src->entries[si++];
    }
  }
  PANIC_IF(di != new_total, "di != new_total");
  return n;
}

// Replace pointer at a current mixed index (maps unchanged).
static inline hmap_node_t *node_replace_at(const srn_context_t *ctx,
                                           const hmap_node_t *src, uint32_t idx,
                                           hmap_data_t new_ptr) {
  hmap_node_t *n  = node_clone(ctx, src);
  n->entries[idx] = new_ptr;
  return n;
}

// Convert an entry-bit into a child-bit at the same bit (union size unchanged).
static hmap_node_t *node_entry_to_child(const srn_context_t *ctx,
                                        const hmap_node_t *src,
                                        hmap_bitmap_t bit,
                                        hmap_data_t child_ptr) {
  // maps: remove from datamap, add to nodemap
  hmap_bitmap_t new_data = (hmap_bitmap_t)(src->datamap & ~bit);
  hmap_bitmap_t new_node = (hmap_bitmap_t)(src->nodemap | bit);
  // total slots unchanged (bit stays present in union)
  uint32_t idx    = mixed_index(src->datamap, src->nodemap, bit);
  hmap_node_t *n  = node_clone(ctx, src);
  n->datamap      = new_data;
  n->nodemap      = new_node;
  n->entries[idx] = child_ptr;
  return n;
}

static inline bool keys_equal(const hmap_key_t *a, const hmap_key_t *b) {
  if (a == b) {
    return true;
  }
  if (!a || !b) {
    return false;
  }
  if (a->len != b->len) {
    return false;
  }
  if (a->len == 0) {
    return true;
  }
  return memcmp(a->data, b->data, a->len) == 0;
}

static inline hmap_kv_entry_t *
kv_new(const srn_context_t *ctx, hmap_hash_t hash, hmap_key_t *k, void *v) {
  hmap_kv_entry_t *e = ALLOC(ctx, hmap_kv_entry_t);
  PANIC_IF_NULL(e);
  e->hash = hash;
  e->k    = k;
  e->v    = v;
  return e;
}

static inline hmap_kv_entry_t *kv_replace_val(const srn_context_t *ctx,
                                              const hmap_kv_entry_t *old,
                                              void *new_val) {
  hmap_kv_entry_t *e = ALLOC(ctx, hmap_kv_entry_t);
  PANIC_IF_NULL(e);
  e->hash = old->hash;
  e->k    = old->k;
  e->v    = new_val;
  return e;
}

typedef struct child_build_t {
  void *ptr; // either (hmap_node_t*) or (hmap_collision_t*) (untagged)
  bool is_collision;
} child_build_t;

// Build subtree starting at 'shift' for two distinct kv entries (hashes ha,
// hb).
static child_build_t merge_two_entries(const srn_context_t *ctx,
                                       hmap_kv_entry_t *a, hmap_hash_t ha,
                                       hmap_kv_entry_t *b, hmap_hash_t hb,
                                       uint32_t shift) {
  if (ha == hb) {
    // Full-hash collision: create a collision bucket with both.
    hmap_kv_entry_t *items2[2] = {a, b};
    hmap_collision_t *c        = collision_new(ctx, ha, items2, 2);
    (void)c;
    return (child_build_t){.ptr = c, .is_collision = true};
  }

  uint32_t fa = hash_fragment(ha, shift);
  uint32_t fb = hash_fragment(hb, shift);

  if (fa != fb) {
    // Make a bitmap node with two entries in different lanes.
    hmap_bitmap_t data_map = (hmap_bitmap_t)(bitpos(fa) | bitpos(fb));
    uint32_t total         = 2;
    hmap_node_t *n         = node_new(ctx, data_map, 0, total);
    if (fa < fb) {
      n->entries[0] = (hmap_data_t)a;
      n->entries[1] = (hmap_data_t)b;
    } else {
      n->entries[0] = (hmap_data_t)b;
      n->entries[1] = (hmap_data_t)a;
    }
    return (child_build_t){.ptr = n, .is_collision = false};
  }

  // Same lane at this level: create child under this bit and merge deeper.
  child_build_t sub = merge_two_entries(ctx, a, ha, b, hb, shift + HMAP_SHIFT);
  hmap_node_t *parent = node_new(ctx, 0, bitpos(fa), 1);
  parent->entries[0]  = sub.is_collision
                            ? (hmap_data_t)tag_collision_ptr(sub.ptr)
                            : (hmap_data_t)sub.ptr;
  return (child_build_t){.ptr = parent, .is_collision = false};
}

typedef struct insert_result_t {
  hmap_node_t *node; // new node pointer (may equal old if unchanged)
  bool added;        // true if size should increase
  bool replaced;     // true if an existing key's value replaced
} insert_result_t;

static insert_result_t insert_rec(const srn_context_t *ctx,
                                  const hmap_node_t *node,
                                  hmap_kv_entry_t *new_kv, uint32_t shift) {
  if (!node) {
    // Create a node with a single entry at this lane.
    uint32_t frag     = hash_fragment(new_kv->hash, shift);
    hmap_bitmap_t bit = bitpos(frag);
    hmap_node_t *n    = node_new(ctx, bit, 0, 1);
    n->entries[0]     = (hmap_data_t)new_kv;
    return (insert_result_t){.node = n, .added = true, .replaced = false};
  }

  const hmap_node_t *N = node;
  uint32_t frag        = hash_fragment(new_kv->hash, shift);
  hmap_bitmap_t bit    = bitpos(frag);

  bool has_entry = (N->datamap & bit) != 0;
  bool has_child = (N->nodemap & bit) != 0;

  if (has_entry) {
    uint32_t idx        = mixed_index(N->datamap, N->nodemap, bit);
    hmap_kv_entry_t *ex = (hmap_kv_entry_t *)N->entries[idx];

    if (ex->hash == new_kv->hash && keys_equal(ex->k, new_kv->k)) {
      // Replace value (no size change).
      hmap_kv_entry_t *rep = kv_replace_val(ctx, ex, new_kv->v);
      hmap_node_t *nn      = node_replace_at(ctx, N, idx, (hmap_data_t)rep);
      return (insert_result_t){.node = nn, .added = false, .replaced = true};
    }

    // Different key currently occupying the entry lane -> need to "merge":
    child_build_t child   = merge_two_entries(ctx, ex, ex->hash, new_kv,
                                              new_kv->hash, shift + HMAP_SHIFT);
    hmap_data_t child_ptr = child.is_collision
                                ? (hmap_data_t)tag_collision_ptr(child.ptr)
                                : (hmap_data_t)child.ptr;
    hmap_node_t *nn       = node_entry_to_child(ctx, N, bit, child_ptr);
    return (insert_result_t){.node = nn, .added = true, .replaced = false};
  }

  if (has_child) {
    uint32_t idx = mixed_index(N->datamap, N->nodemap, bit);
    void *raw    = (void *)N->entries[idx];

    if (is_tagged_collision(raw)) {
      // Collision bucket at this lane
      hmap_collision_t *c = (hmap_collision_t *)untag_collision_ptr(raw);
      if (c->full_hash != new_kv->hash) {
        // Lift the bucket + new_kv into a normal subtree starting at this
        // shift. Start with a subtree built from one item and new_kv:
        child_build_t sub =
            merge_two_entries(ctx, c->items[0], c->full_hash, new_kv,
                              new_kv->hash, shift + HMAP_SHIFT);
        hmap_node_t *subnode =
            sub.is_collision
                ? node_new(
                      ctx, 0,
                      bitpos(hash_fragment(c->full_hash, shift + HMAP_SHIFT)),
                      1) /* shouldn't be collision here, but guard */
                : (hmap_node_t *)sub.ptr;

        // Insert remaining items into subnode:
        for (size_t i = 1; i < c->len; ++i) {
          insert_result_t ir =
              insert_rec(ctx, subnode, c->items[i], shift + HMAP_SHIFT);
          subnode = ir.node;
        }

        // Replace the child slot with (untagged) subnode
        hmap_node_t *nn = node_replace_at(ctx, N, idx, (hmap_data_t)subnode);
        return (insert_result_t){.node = nn, .added = true, .replaced = false};
      } else {
        // Same full hash -> linear scan for key equality
        for (size_t i = 0; i < c->len; ++i) {
          if (keys_equal(c->items[i]->k, new_kv->k)) {
            // replace value in-place (clone bucket)
            hmap_collision_t *nc =
                collision_clone_replace_val(ctx, c, i, new_kv->v);
            hmap_node_t *nn = node_replace_at(
                ctx, N, idx, (hmap_data_t)tag_collision_ptr(nc));
            return (insert_result_t){
                .node = nn, .added = false, .replaced = true};
          }
        }
        // append new kv to the bucket
        hmap_collision_t *nc = collision_clone_append(ctx, c, new_kv);
        hmap_node_t *nn =
            node_replace_at(ctx, N, idx, (hmap_data_t)tag_collision_ptr(nc));
        return (insert_result_t){.node = nn, .added = true, .replaced = false};
      }
    } else {
      // Normal child
      hmap_node_t *child = (hmap_node_t *)raw;
      insert_result_t ir = insert_rec(ctx, child, new_kv, shift + HMAP_SHIFT);
      if (!ir.added && !ir.replaced) {
        // No structural change (shouldn't happen in this immutable design), but
        // handle anyway
        return (insert_result_t){
            .node = (hmap_node_t *)N, .added = false, .replaced = false};
      }
      hmap_node_t *nn = node_replace_at(ctx, N, idx, (hmap_data_t)ir.node);
      return (insert_result_t){
          .node = nn, .added = ir.added, .replaced = ir.replaced};
    }
  }

  // Neither entry nor child at this bit -> insert a fresh entry here.
  hmap_node_t *nn = node_insert_new_entry(ctx, N, bit, new_kv);
  return (insert_result_t){.node = nn, .added = true, .replaced = false};
}

hmap_t hmap_insert(srn_context_t *ctx, const hmap_t *hmap, hmap_key_t *k,
                   void *v) {
  hmap_t out      = *hmap;
  out.maybe_error = nullptr;

  // Hash key (even if len=0, srn_hash should handle it)
  hmap_hash_t h =
      (hmap_hash_t)srn_hash(ctx, k ? k->data : nullptr, k ? k->len : 0);

  // Prebuild new kv (immutable style: we may replace value later; unused gets
  // shared)
  hmap_kv_entry_t *newkv = kv_new(ctx, h, k, v);

  insert_result_t ir = insert_rec(ctx, hmap->root, newkv, 0);
  out.root           = ir.node;
  if (ir.added) {
    out.len = hmap->len + 1;
  } else if (ir.replaced) {
    out.len = hmap->len;
  } else if (!hmap->root) {
    // Should not happen: insert into empty must add
    out.len = hmap->len;
  }

  return out;
}
