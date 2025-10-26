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

// This is an implementation of bit - partitioned, persistent, immutable
// sequence For more information, have a look at `Ideal hash trees` paper.
//
// TL;DR:
//  - Every struct is immutable (from user perspective).
//  - Nodes are persistent and immutable.
//  - Nodes are heap allocated
//  - Roots can be stack allocated
//  - We create a new root for any change
//  - Root nodes contain a tail buffer that will be converted to a leaf node
//  when they are full

#include <stddef.h>
#include <stdint.h>

#include "serene/rt/errors.h"

typedef struct srn_context_t srn_context_t;

// -----------------------------------------------------------------------------
// Tunables
// -----------------------------------------------------------------------------
// branching factor (power of two)
#define SEQ_BR 32u

// log2(SEQ_BR)
#define SEQ_SHIFT 5u
#define SEQ_MASK  (SEQ_BR - 1u)

// logical length. While techically this implementation will support up to
// 2^85 elements in each seq, but we will limit it down to
// (2^64-1)(UINT64_MAX)(on 64bit machines) in order to keep the `seq_t` as
// small as possible. 12 is the magic number that we use to limit the depth
// to. 32^11 = 1,152,921,504,606,846,976 elements
#define SEQ_MAX_DEPTH 11

// We use generic pointers to refer to internal nodes, leaf nodes and even
// elements. It makes the calculation cruical to determining what type of
// data we are looking at, in each node. `seq_elem_t` will be pointing to
// actual user data when the node is a leaf node (depth == 0) and it will be
// pointing to the next node in the trie if the node is an inner node (depth
// != 0).
typedef void *seq_elem_t;

typedef struct seq_lookup_result_t {
  ERROR_HEADER
  seq_elem_t data;
} seq_lookup_result_t;

// -----------------------------------------------------------------------------
// Node
// -----------------------------------------------------------------------------
// We have two type of node that both are implemented using the same data
// structure. Inner nodes that point to other inner nodes or leaf nodes, and
// leaf nodes which points to actual elements of the sequence.
//
// The main factor in determining the nature of the node is the depth of the
// trie. Depth zero, means a leaf node and an inner node otherwise.
typedef struct seq_node_t {
  // We allocate `children` to be a buffer of SEQ_BR number of pointers
  seq_elem_t *children;
} seq_node_t;

// -----------------------------------------------------------------------------
// Seq
// -----------------------------------------------------------------------------
typedef struct seq_t {
  ERROR_HEADER
  // logical length. While techically this implementation will support up to
  // 2^85 elements in each seq, but we will limit it down to
  // (2^64-1)(UINT64_MAX)(on 64bit machines) in order to keep the `seq_t` as
  // small as possible
  size_t len;
  // 0..SEQ_BR
  uint16_t tail_len;
  // tree depth in levels (0 == leaf level)
  uint8_t depth;
  // NULL means “all data is in tail”
  seq_node_t *root;
  // small tail array for fast push/pop. We allocate this in heap with SEQ_BR
  // size and move it later to the inner Nodes.
  seq_elem_t *tail;
} seq_t;

// -----------------------------------------------------------------------------
// Public API
// -----------------------------------------------------------------------------
[[nodiscard]] [[gnu::nonnull(1)]] seq_t seq_empty(const srn_context_t *ctx);
[[nodiscard]] [[gnu::nonnull(1, 2)]] seq_t
seq_push(const srn_context_t *ctx, const seq_t *seq, seq_elem_t x);

[[nodiscard]] [[gnu::nonnull(1, 2)]] seq_lookup_result_t
seq_get(const srn_context_t *ctx, const seq_t *seq, size_t n);
