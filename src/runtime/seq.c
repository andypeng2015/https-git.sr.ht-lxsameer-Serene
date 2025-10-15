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

#include "serene/rt/seq.h"

#include <stdint.h>

#include "serene/rt/context.h"
#include "serene/rt/utils.h"

// Find the array index of the given `index`, considering the given `depth`.
// depth can be thought of, as which 5 bits of the index are we looking at.
// (SEQ_SHIFT is 5).
static inline uint16_t seq_depth_index(const uint8_t depth,
                                       const uint64_t index) {
  return (uint16_t)((index >> (uint8_t)(depth * SEQ_SHIFT)) & SEQ_MASK);
}

static inline seq_elem_t *seq_create_page(const srn_context_t *ctx) {
  seq_elem_t *p = (seq_elem_t *)srn_allocate(ctx, sizeof(seq_elem_t) * SEQ_BR);
  PANIC_IF_NULL((void *)p);
  for (size_t i = 0; i < SEQ_BR; i++) {
    p[i] = nullptr;
  }
  return p;
}

static inline seq_node_t *seq_new_node(const srn_context_t *ctx) {
  seq_node_t *n = ALLOC(ctx, seq_node_t);
  PANIC_IF_NULL(n);
  n->children = seq_create_page(ctx);
  return n;
}

static seq_node_t *seq_new_path(const srn_context_t *ctx, uint8_t depth,
                                seq_node_t *leaf) {
  if (depth == 0) {
    return leaf;
  }

  seq_node_t *n  = seq_new_node(ctx);
  n->children[0] = seq_new_path(ctx, depth - 1, leaf);
  return n;
}

static inline uint64_t seq_capacity_for_depth(uint8_t depth) {
  return (uint64_t)1 << (SEQ_SHIFT * (depth + 1)); // 2^(5*(d+1))
}

static inline seq_node_t *seq_next_child(const srn_context_t *ctx,
                                         seq_node_t *n, uint16_t index) {
  if (n->children[index] == nullptr) {
    n->children[index] = seq_new_node(ctx);
  }
  return n->children[index];
}

seq_t seq_empty(const srn_context_t *ctx) {
  PANIC_IF_NULL(ctx);
  seq_t seq;
  seq.len         = 0;
  seq.tail_len    = 0;
  seq.tail        = seq_create_page(ctx);
  seq.maybe_error = nullptr;
  seq.root        = nullptr;
  seq.depth       = 0;
  return seq;
}

seq_t seq_push(const srn_context_t *ctx, const seq_t *seq, seq_elem_t x) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(seq);
  if (seq->len >= SIZE_MAX) {
    seq_t failed_seq;
    failed_seq.maybe_error =
        ERR(ctx, SEQ_LIMIT_REACHED, "Can't fit more elements in this sequence");
    failed_seq.tail_len = 0;
    failed_seq.len      = 0;
    return failed_seq;
  }

  if (seq->tail_len < SEQ_BR) {
    // Tail buffer has enough space
    seq_t new_seq       = *seq;
    new_seq.maybe_error = nullptr;
    new_seq.tail_len++;
    new_seq.len++;
    new_seq.tail[new_seq.tail_len - 1] = x;
    return new_seq;
  }

  if (seq->root == nullptr) {
    // Tail is full and we need to change the root which was previously null
    // so we just have to create an inner node, assign the tail to it's first
    // child and point root to it.
    // This happens only once, at index (SEQ_BR + 1)
    seq_node_t *new_node  = seq_new_node(ctx);
    new_node->children[0] = *seq->tail;

    seq_t new_seq       = *seq;
    new_seq.maybe_error = nullptr;
    new_seq.tail_len    = 1;
    new_seq.len++;
    new_seq.tail                       = seq_create_page(ctx);
    new_seq.tail[new_seq.tail_len - 1] = x;
    new_seq.root                       = new_node;
    new_seq.depth                      = 1;
    return new_seq;
  }

  // Root is not Null, so we have inner children and we need to find the slot
  // which we need to move the tail into

  // The capacity at the current depth including the capacity of the tail buffer
  uint64_t capacity_at_level = seq_capacity_for_depth(seq->depth) + SEQ_BR;

  if (seq->len != capacity_at_level) {
    // We should be able to find an empty slot to move the tail to
    seq_t new_seq       = *seq;
    new_seq.maybe_error = nullptr;

    seq_node_t *n = new_seq.root;
    for (uint8_t d = new_seq.depth; d >= 0; d--) {
      uint16_t index = seq_depth_index(d, seq->len);
      if (d == 0) {
        PANIC_IF(n->children != nullptr, "This should never happen");
        n->children[index] = *seq->tail;
        seq_t new_seq      = *seq;
        new_seq.tail_len   = 1;
        new_seq.len++;
        new_seq.tail                       = seq_create_page(ctx);
        new_seq.tail[new_seq.tail_len - 1] = x;
        return new_seq;
      }

      n = seq_next_child(ctx, n, index);
    }

    PANIC("This should never happen");
  }
  // We have to create a new layer
  seq_t new_seq        = *seq;
  seq_node_t *new_root = seq_new_node(ctx);

  // The node that will contain the current tail
  seq_node_t *leaf  = seq_new_node(ctx);
  leaf->children[0] = *seq->tail;

  new_root->children[0] = new_seq.root;
  // Move the tail into the new leaf
  new_root->children[1] = seq_new_path(ctx, new_seq.depth, leaf);

  new_seq.root = new_root;
  new_seq.depth++;
  new_seq.tail_len = 1;
  new_seq.len++;
  new_seq.tail = seq_create_page(ctx);

  return new_seq;
}
