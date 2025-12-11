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

#include <assert.h>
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

// -----------------------------------------------------------------------------
// Collisions
// -----------------------------------------------------------------------------
// A simple alist to manage collision nodes
typedef struct hmap_collision_t {
  struct hmap_collision_t *next;
  hmap_kv_entry_t *kv;
} hmap_collision_t;

// Return true if the pointer's LSB is 1 indicating a collision.
static inline bool is_collision_node(void *p) {
  return ((uintptr_t)p & 1U) != 0;
}

static inline void *untag_ptr(void *ptr) {
  // NOLINTBEGIN(performance-no-int-to-ptr)
  return (void *)(((uintptr_t)(ptr)) & ~1U);
  // NOLINTEND(performance-no-int-to-ptr)
}

static inline void *tag_ptr(void *ptr) {
  // NOLINTBEGIN(performance-no-int-to-ptr)
  return (void *)(((uintptr_t)(ptr)) & 1U);
  // NOLINTEND(performance-no-int-to-ptr)
}

// -----------------------------------------------------------------------------
// helpers
// -----------------------------------------------------------------------------

// Compare key `a` with key `b`
static inline bool hmap_key_equal(const hmap_key_t *a, const hmap_key_t *b) {
  if (a == b) {
    // Same pointers are definitely the same object in memory regardless
    // of what compiler might see
    return true;
  }

  if (a == nullptr || b == nullptr || (a->len != b->len)) {
    return false;
  }

  if (a->len == 0) {
    return false;
  }

  return memcmp(a->data, b->data, a->len) == 0;
}

// Extract a `HMAP_MAK`-bit chunk from the hash at the given shift.
static inline uint32_t hmap_hash_fragment(hmap_hash_t hash, uint8_t shift) {
  return (hash >> shift) & HMAP_MASK;
}

// Bit position corresponding to this fragment.
static inline hmap_bitmap_t hmap_bitpos(hmap_hash_t hash, uint8_t shift) {
  return (hmap_bitmap_t)1U << hmap_hash_fragment(hash, shift);
}

static inline size_t hmap_popcount(hmap_bitmap_t bm) {
  return srn_popcnt32(bm);
}

// Number of entries (data + node) in a node regardless of a data pointer
// or a node pointer
static inline size_t hmap_number_of_entries(const hmap_node_t *node) {
  return hmap_popcount(node->datamap | node->nodemap);
}

// Index in the packed `entries` array for a given bitpos (either datamap or
// nodemap).
static inline size_t hmap_entry_index(const hmap_node_t *node,
                                      hmap_bitmap_t bitpos) {
  // Basically we're trying to count the set bits befor `before`
  // and use it as the index in the packed entries
  hmap_bitmap_t before = (node->datamap | node->nodemap) & (bitpos - 1U);
  return hmap_popcount(before);
}

// Is this bitpos occupied by a data (kv) entry?
static inline bool hmap_has_data_at(const hmap_node_t *node,
                                    hmap_bitmap_t bitpos) {
  return (node->datamap & bitpos) != 0U;
}

// Is this bitpos occupied by a child node?
static inline bool hmap_has_node_at(const hmap_node_t *node,
                                    hmap_bitmap_t bitpos) {
  return (node->nodemap & bitpos) != 0U;
}

// Is the given bitpos set at all
/* static inline bool hmap_has_bitpos_at(const hmap_node_t *node, */
/*                                       hmap_bitmap_t bitpos) { */
/*   return ((node->datamap | node->nodemap) & bitpos) != 0U; */
/* } */

// Fetch the kv pointer at a given bitpos; we must ensure datamap has this bit.
/* static inline hmap_kv_entry_t *hmap_get_kv_at(const hmap_node_t *node, */
/*                                               hmap_bitmap_t bitpos) { */
/*   size_t idx = hmap_entry_index(node, bitpos); */
/*   return (hmap_kv_entry_t *)node->entries[idx]; */
/* } */

// Fetch the child node pointer at a given bitpos; we must ensure nodemap has
// this bit.
/* static inline hmap_node_t *hmap_get_child_at(const hmap_node_t *node, */
/*                                              hmap_bitmap_t bitpos) { */
/*   size_t idx = hmap_entry_index(node, bitpos); */
/*   return (hmap_node_t *)node->entries[idx]; */
/* } */

// Abstract away the kv entry allocation.
static inline hmap_kv_entry_t *hmap_new_kv_entry(srn_context_t *ctx,
                                                 hmap_hash_t hash,
                                                 hmap_key_t *k, void *v) {
  hmap_kv_entry_t *kv = ALLOC(ctx, hmap_kv_entry_t);
  kv->hash            = hash;
  kv->k               = k;
  kv->v               = v;
  return kv;
}

static inline hmap_node_t *create_empty_node(srn_context_t *ctx) {
  assert(ctx != nullptr);
  hmap_node_t *n = ALLOC(ctx, hmap_node_t);
  n->nodemap     = 0;
  n->datamap     = 0;
  n->entries     = nullptr;
  return n;
}

static hmap_node_t *hmap_singleton_node(srn_context_t *ctx, hmap_hash_t hash,
                                        uint32_t shift, hmap_kv_entry_t *kv) {
  hmap_node_t *node = ALLOC(ctx, hmap_node_t);
  hmap_bitmap_t bit = hmap_bitpos(hash, shift);

  node->datamap = bit;
  node->nodemap = 0U;
  node->entries = ALLOCN(ctx, hmap_data_t, 1);
  // No need to tag since LSB will be 0 anyway
  node->entries[0] = kv;
  return node;
}

// Copy entries array into a new one, returning pointer.
static hmap_data_t *hmap_copy_entries(srn_context_t *ctx, hmap_data_t *entries,
                                      size_t count) {
  if (count == 0) {
    return nullptr;
  }
  hmap_data_t *new_entries = ALLOCN(ctx, hmap_data_t, count);
  for (size_t i = 0; i < count; ++i) {
    new_entries[i] = entries[i];
  }
  return new_entries;
}
// Merge two distinct kv entries into a sub-trie. `kv1` and `kv2` assumed to
// share either the full hash or a prefix
static hmap_node_t *hmap_merge_two_kv(srn_context_t *ctx, hmap_kv_entry_t *kv1,
                                      hmap_kv_entry_t *kv2, uint32_t shift) {

  if (shift >= HMAP_HASH_SIZE) {
    // We've exhausted the hash bits and still collide, we should
    // create an explicit collision node. Tag the pointer to indicate the
    // collision and insert it in the datamap.
    hmap_node_t *node = create_empty_node(ctx);

    hmap_collision_t *c1 = ALLOC(ctx, hmap_collision_t);
    c1->next             = nullptr;
    c1->kv               = kv1;

    hmap_collision_t *c2 = ALLOC(ctx, hmap_collision_t);
    c2->next             = c1;
    c2->kv               = kv2;

    hmap_bitmap_t bit = hmap_bitpos(kv1->hash, shift);
    node->datamap     = bit;
    node->entries     = ALLOC(ctx, hmap_data_t);

    // Tag the pointer to indicate a collision node and dnsert the collision
    // node in the entries.
    size_t idx         = hmap_entry_index(node, bit);
    node->entries[idx] = tag_ptr(c2);
    return node;
  }

  hmap_bitmap_t bit1 = hmap_bitpos(kv1->hash, shift);
  hmap_bitmap_t bit2 = hmap_bitpos(kv2->hash, shift);

  if (bit1 != bit2) {
    // They diverge at this level; we can store both as data entries in one
    // node.
    hmap_node_t *node = create_empty_node(ctx);
    node->nodemap     = 0;
    node->datamap     = bit1 | bit2;

    size_t count  = 2;
    node->entries = ALLOCN(ctx, hmap_data_t, count);

    // Determine ordering by bit value.
    size_t idx1 = (bit1 < bit2) ? 0 : 1;
    size_t idx2 = 1 - idx1;

    node->entries[idx1] = kv1;
    node->entries[idx2] = kv2;

    return node;
  }

  // Same fragment at this level; we need a deeper node.
  hmap_node_t *child = hmap_merge_two_kv(ctx, kv1, kv2, shift + HMAP_SHIFT);

  hmap_node_t *node = create_empty_node(ctx);
  node->datamap     = 0;
  node->nodemap     = bit1;
  // Only one entry
  node->entries    = ALLOC(ctx, hmap_data_t);
  node->entries[0] = child;
  return node;
}

// Recursively insert a new node containing the `k` and `v`.
// `out_addad` is a output parameter. If set to true by the function. I
// indicates that there is a new node made by the function. Otherwise
// the returning node is the old node.
static hmap_node_t *hmap_insert_node(srn_context_t *ctx,
                                     const hmap_node_t *node, hmap_hash_t hash,
                                     hmap_key_t *k, void *v, uint32_t shift,
                                     bool *out_added) {

  hmap_bitmap_t bit = hmap_bitpos(hash, shift);
  bool has_data     = hmap_has_data_at(node, bit);
  bool has_child    = hmap_has_node_at(node, bit);

  // Without the new entry
  size_t count = hmap_number_of_entries(node);

  //= Case A
  if (!has_data && !has_child) {
    // Neither data nor node. Insert a new kv entry here.
    hmap_kv_entry_t *new_kv = hmap_new_kv_entry(ctx, hash, k, v);

    hmap_node_t *new_node = create_empty_node(ctx);
    new_node->datamap     = node->datamap | bit;
    new_node->nodemap     = node->nodemap;

    new_node->entries = ALLOCN(ctx, hmap_data_t, count + 1);

    size_t insert_idx = hmap_entry_index(new_node, bit);

    // Copy old entries (pointer copy), inserting the new kv at insert_idx.
    size_t src = 0;

    for (size_t dst = 0; dst <= count; ++dst) {
      if (dst == insert_idx) {
        new_node->entries[dst] = new_kv;
      } else {
        new_node->entries[dst] = node->entries[src++];
      }
    }

    *out_added = true;
    return new_node;
  }

  //= Case B
  if (has_data) {
    // There is a data (kv) at this position.
    size_t idx = hmap_entry_index(node, bit);
    void *ptr  = node->entries[idx];

    if (is_collision_node(ptr)) {
      // The pointer is taggend. So we have a collision node at hand. we need
      // to insert the new entry in the collision node.
      hmap_collision_t *head     = (hmap_collision_t *)untag_ptr(ptr);
      hmap_collision_t *new_head = ALLOC(ctx, hmap_collision_t);
      hmap_kv_entry_t *new_kv    = hmap_new_kv_entry(ctx, hash, k, v);
      new_head->next             = head;
      new_head->kv               = new_kv;

      hmap_node_t *new_node = create_empty_node(ctx);
      new_node->datamap     = node->datamap;
      new_node->nodemap     = node->nodemap;
      new_node->entries     = hmap_copy_entries(ctx, node->entries, count);

      // Put back the new collision node
      new_node->entries[idx] = tag_ptr(new_head);
    }

    hmap_kv_entry_t *existing_kv = (hmap_kv_entry_t *)untag_ptr(ptr);

    // Key already exists?
    if (existing_kv->hash == hash && (int)hmap_key_equal(existing_kv->k, k)) {
      // We need to replace the entry with the new value in the new node
      hmap_kv_entry_t *new_kv = hmap_new_kv_entry(ctx, hash, k, v);

      hmap_node_t *new_node  = create_empty_node(ctx);
      new_node->datamap      = node->datamap;
      new_node->nodemap      = node->nodemap;
      new_node->entries      = hmap_copy_entries(ctx, node->entries, count);
      new_node->entries[idx] = new_kv;

      // The key existed, we just replaced it
      *out_added = false;
      return new_node;
    }

    // Collision on this position for the current node. Not a full-fledge
    // collision though. We have to create a new node and move both entries
    // to the new node.
    hmap_kv_entry_t *new_kv = hmap_new_kv_entry(ctx, hash, k, v);

    hmap_node_t *sub_node =
        hmap_merge_two_kv(ctx, existing_kv, new_kv, shift + HMAP_SHIFT);

    // Now build a new node where this bit in datamap is moved into nodemap.
    hmap_node_t *new_node = ALLOC(ctx, hmap_node_t);

    hmap_bitmap_t new_datamap = node->datamap & ~bit;
    hmap_bitmap_t new_nodemap = node->nodemap | bit;

    new_node->datamap = new_datamap;
    new_node->nodemap = new_nodemap;

    // We replace one data entry with one node, so count unchanged.
    new_node->entries = ALLOCN(ctx, hmap_data_t, count);

    for (size_t i = 0; i < count; ++i) {
      new_node->entries[i] = node->entries[i];
    }

    new_node->entries[idx] = sub_node;

    *out_added = true;
    return new_node;
  }

  //= Case C
  // There is a child node, so we have to keep chasing and creating new nodes
  // as we move further down
  size_t idx               = hmap_entry_index(node, bit);
  const hmap_node_t *child = (const hmap_node_t *)node->entries[idx];

  bool child_added       = false;
  hmap_node_t *new_child = hmap_insert_node(ctx, child, hash, k, v,
                                            shift + HMAP_SHIFT, &child_added);

  // If nothing changed below, we can just reuse this node
  if (!child_added) {
    *out_added = false;
    // Just reusing the old node as nothing happened
    return (hmap_node_t *)node;
  }

  // Otherwise allocate a new node with updated child pointer.
  hmap_node_t *new_node  = create_empty_node(ctx);
  new_node->datamap      = node->datamap;
  new_node->nodemap      = node->nodemap;
  new_node->entries      = hmap_copy_entries(ctx, node->entries, count);
  new_node->entries[idx] = new_child;

  *out_added = true;
  return new_node;
}

// -----------------------------------------------------------------------------
// Public API
// -----------------------------------------------------------------------------

hmap_t hmap_empty(srn_context_t *ctx) {
  UNUSED(ctx);
  hmap_t map = {.maybe_error = nullptr, .len = 0, .root = nullptr};
  return map;
}

hmap_t hmap_insert(srn_context_t *ctx, const hmap_t *hmap, hmap_key_t *k,
                   void *v) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(hmap);

  hmap_hash_t hash = srn_hash(ctx->engine, k->data, k->len);
  hmap_t new_map   = *hmap;

  if (hmap->root == nullptr) {
    // First insertion: just create a singleton node.
    hmap_kv_entry_t *kv = hmap_new_kv_entry(ctx, hash, k, v);
    hmap_node_t *root   = hmap_singleton_node(ctx, hash, 0, kv);

    new_map.root = root;
    new_map.len  = hmap->len + 1;
    return new_map;
  }

  // Create the intermediate nodes recursively
  bool added = false;
  hmap_node_t *new_root =
      hmap_insert_node(ctx, hmap->root, hash, k, v, 0, &added);

  new_map.root = new_root;
  if (added) {
    new_map.len = hmap->len + 1;
  } else {
    new_map.len = hmap->len;
  }
  return new_map;
}
