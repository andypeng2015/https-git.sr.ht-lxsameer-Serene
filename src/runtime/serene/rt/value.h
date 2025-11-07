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
#include <stdbool.h>
#include <stdint.h>

typedef uintptr_t srn_value_t;

// NOLINTBEGIN (cppcoreguidelines-*)
// When the lowest bit is 1 the rest of 63bits will considered as a number
// so 0x3 0x5 0x7 can't be used here since their lowest bit is 1
#define TAG_FIXNUM 0x1 // ..001
#define TAG_PTR    0x0 // ..000 (after masking)
#define TAG_FALSE  0x2 // ..010
#define TAG_TRUE   0x6 // ..110
#define TAG_NIL    0x4 // ..100
// NOLINTEND

// 3-bit tagging (LSBs), mask for tag bits:
#define TAG_MASK 0x7ULL

typedef char *srn_identifier_t;

typedef struct srn_location_t {
  // ID of the source buffer that is registered with the source manager
  uint16_t buffer_id;
  // Max 65535 lines
  uint16_t line;
  // Max 65535 columns
  uint16_t col;
  // Max 65535 word length
  uint16_t len;
} srn_location_t;

// Type Tag for the heap allocated objects
typedef enum srn_type_tag_e : uint32_t {
  Atom = 0,
  List,
  Seq,
  Quote,
  Closure,
} srn_type_tag_t;

typedef struct srn_header_t {
  srn_type_tag_t type;
  // Total size of the value blob
  uint32_t len;
  srn_location_t loc;
} srn_header_t;

// -----------------------------------------------------------------------------
// Predicates
// -----------------------------------------------------------------------------
static inline bool srn_is_fixnum(srn_value_t v) {
  return (v & TAG_MASK) == TAG_FIXNUM;
}
static inline bool srn_is_ptr(srn_value_t v) {
  return (v & TAG_MASK) == TAG_PTR;
}
static inline bool srn_is_false(srn_value_t v) {
  return (v & TAG_MASK) == TAG_FALSE;
}
static inline bool srn_is_true(srn_value_t v) {
  return (v & TAG_MASK) == TAG_TRUE;
}

static inline bool srn_is_bool(srn_value_t v) {
  srn_value_t tag = v & TAG_MASK;
  return (tag == TAG_TRUE || tag == TAG_FALSE) != 0;
}

static inline bool srn_is_nil(srn_value_t v) {
  return (v & TAG_MASK) == TAG_NIL;
}

// -----------------------------------------------------------------------------
// Primitive pointer based constructors
// -----------------------------------------------------------------------------
static constexpr srn_value_t srn_false = TAG_FALSE;
static constexpr srn_value_t srn_true  = TAG_TRUE;
static constexpr srn_value_t srn_nil   = TAG_NIL;

static inline srn_value_t srn_make_fixnum(int64_t x) {
  // TODO(lxsameer): Check the values at int64_t boundaries
  return ((uint64_t)x << 1) | TAG_FIXNUM;
}

static inline uint64_t srn_make_ptr(void *p) {
  // Ensure alignment (last 3 bits of pointer are 0).
  return ((uint64_t)p & ~TAG_MASK) | TAG_PTR;
}

// Optional helper for booleans
static inline uint64_t srn_to_bool(bool b) {
  return (int)b ? srn_true : srn_false;
}

static inline int64_t srn_to_number(srn_value_t v) { return ((int64_t)v) >> 1; }
