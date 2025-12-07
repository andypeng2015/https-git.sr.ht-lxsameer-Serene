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
#include <stddef.h>
#include <stdint.h>

typedef struct srn_context_t srn_context_t;

// Main representation of Serene Values
typedef uintptr_t srn_value_t;

// -----------------------------------------------------------------------------
// Internal ABI
// In C we can't mark fastcc portably; we treat codeptrs as plain fn ptrs.
// LLVM IR will set calling convention = fastcc on definitions & calls.
// -----------------------------------------------------------------------------
typedef srn_value_t (*srn_fnptr_t)(srn_context_t *ctx, srn_value_t *argv,
                                   uint32_t argc);

// -----------------------------------------------------------------------------
// Pointer Tags
// -----------------------------------------------------------------------------
// Since the memory manager allocates memory with 16 bytes alignment,
// We can use 4bits for pointer tagging. We use the lowest 4 bits as the primary
// tag on a word. Some tags are just indication to look at the secondary tag
// which is the next for bits in the word. We start from the least significant
// bit. When the lowest bit is 1 the rest of 63bits will considered as a number.
// Thus, we can't use 1 on the lowest position for anything else which cuts our
// possible combinations in half. That's why we have secondary tags.
#define TAG_FIXNUM  0b1U
#define TAG_PTR     0b0000U
#define TAG_SND     0b0010U // We need the second tag
#define TAG_CLOSURE 0b0100U
#define TAG_PAIR    0b0110U
#define TAG_LIST    0b1000U
#define TAG_SEQ     0b1010U
// 0b1100U
// 0b1110U
// Tags with secondary tags included

// For Booleans we're looking at 9bits. Primary tag(4), secondary tag(4), and a
// value bit (9th)

#define TAG_BOOL 0b00000010U
// First 8 bit matches TAG_BOOL and 9th bit is 0
#define TAG_FALSE 0b000000010U
// First 8 bit matches TAG_BOOL and 9th bit is 1
#define TAG_TRUE      0b100010010U
#define TAG_TRUE_MASK 0x100U

#define TAG_NIL  0b00100010U
#define TAG_CHAR 0b00110010U

// 4-bit tagging (LSBs), mask for tag bits:
#define TAG_PRIM_MASK  0xFU
#define TAG_SNDRY_MASK 0xFFU

typedef char *srn_identifier_t;

typedef struct srn_src_location_t {
  // ID of the source buffer that is registered with the source manager
  uint16_t buffer_id;
  // Max 65535 lines
  uint16_t line;
  // Max 65535 columns
  uint16_t col;
  // Max 65535 word length
  uint16_t len;
} srn_src_location_t;

// Type Tag for the heap allocated values
typedef enum srn_type_tag_e : uint32_t {
  Atom = 0,
  List,
  Seq,
  Quote,
  Closure,
} srn_type_tag_t;

typedef struct srn_value_header_t {
  srn_type_tag_t type;
  // Total size of the value blob including the payload
  uint32_t size;
  srn_src_location_t loc;
} srn_header_t;

// -----------------------------------------------------------------------------
// Predicates
// -----------------------------------------------------------------------------
static inline bool srn_is_fixnum(srn_value_t v) {
  return (v & TAG_PRIM_MASK) == TAG_FIXNUM;
}
static inline bool srn_is_ptr(srn_value_t v) {
  return (v & TAG_PRIM_MASK) == TAG_PTR;
}

static inline bool srn_is_bool(srn_value_t v) {
  return ((v & TAG_SNDRY_MASK) == TAG_BOOL);
}

static inline bool srn_is_false(srn_value_t v) {
  return (((v & TAG_SNDRY_MASK) == TAG_BOOL) && !(v & TAG_TRUE_MASK)) != 0;
}
static inline bool srn_is_true(srn_value_t v) {
  return (((v & TAG_SNDRY_MASK) == TAG_BOOL) && (v & TAG_TRUE_MASK)) != 0;
}

static inline bool srn_is_nil(srn_value_t v) {
  return ((v & TAG_SNDRY_MASK) == TAG_NIL);
}

// -----------------------------------------------------------------------------
// Primitive pointer based constructors
// -----------------------------------------------------------------------------
static srn_value_t srn_false = TAG_FALSE;
static srn_value_t srn_true  = TAG_TRUE;
static srn_value_t srn_nil   = TAG_NIL;

// Remove the TAG from the given value `v` and returns the result as a void
// pointer.
static inline void *srn_value_remove_tag(srn_value_t v) {
  // NOLINTBEGIN(performance-no-int-to-ptr)
  return (void *)(v & (~TAG_PRIM_MASK));
  // NOLINTEND(performance-no-int-to-ptr)
}

static inline srn_value_t srn_make_fixnum(int64_t x) {
  // TODO(lxsameer): Check the values at int64_t boundaries
  return ((uint64_t)x << 1U) | TAG_FIXNUM;
}

static inline uint64_t srn_make_ptr(void *p) {
  return ((uint64_t)p & ~TAG_PRIM_MASK) | TAG_PTR;
}

static inline uint64_t srn_to_bool(bool b) {
  return (int)b ? srn_true : srn_false;
}

static inline int64_t srn_to_int64(srn_value_t v) {
  uint64_t payload = v >> 1ULL;
  if (payload & (1ULL << 62U)) {     // sign bit of 63-bit int
    payload |= ~((1ULL << 63U) - 1); // extend sign
  }
  return (int64_t)payload;
}
