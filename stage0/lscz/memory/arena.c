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

#include "arena.h"

size_t arena_header_size() {
  // We have 3 fields, pointer to next, used, cap all the same size
  return sizeof(size_t) * 3;
}

Arena *arena_make(size_t size_factor) {
  // Since we're targeting wasm and wasi's memory grows in chunks of 64kb
  // We allocate pages that are multiples of 64kb
  LOG_TRACE("Creating an arena with size factor of: %u", size_factor);
  Arena *b = (Arena *)malloc((size_t)ARENA_BLOCK_SIZE * size_factor);
  b->next  = nullptr;
  // Size of the Arena header before data
  b->used = sizeof(void *) + (sizeof(size_t) * 2);
  // Size of allocation - used
  b->cap = ((size_t)ARENA_BLOCK_SIZE * size_factor) - b->used;
  return b;
}

// Destro an arena with its pages
void arena_destroy(Arena *a) {
  if (a == nullptr) {
    LOG_DEBUG("The given arena pointer is NULL");
    return;
  }

  LOG_TRACE("Destroying an arena");
  Arena *b = a->next;
  do {
    if (b == nullptr) {
      break;
    }
    Arena *n = b->next;
    free(b);
    b = n;
  } while (1);
}

// This is a private function, that allocates memory in the given arena.
// The arena must already have been checked for capacity
void *arena_safe_to_allocate(Arena *a, size_t need, bool zero) {
  UNUSED(zero);
  CHECK_PTR(a);
  LOG_TRACE("Allocating %u bytes on arena %#x", need, a);
  LOG_TRACE("Arena: %#x, used: %u, cap: %u", a, a->used, a->cap);
  size_t align      = sizeof(max_align_t);
  void *beginning   = a->data + (a->used - arena_header_size());
  uintptr_t base    = (uintptr_t)a->data + a->used;
  uintptr_t aligned = (base + (align - 1)) & ~(uintptr_t)(align - 1);
  size_t padding    = (size_t)(aligned - base);

  LOG_TRACE("Align: %u, Base: %u, Aligned: %u, Padding: %u", align, base,
            aligned, padding);
  assert(aligned + need <= (uintptr_t)a->data + a->cap);

  // adjust the state
  a->used += padding + need;
  a->cap -= padding + need;

  return beginning;
}

[[gnu::malloc]] void *allocate(Arena *a, size_t need, bool zero) {
  CHECK_PTR(a);
  LOG_TRACE("Try allocating %u bytes on %#x arena", need, a);
  size_t actual = need + alignof(max_align_t);

  if (actual < a->cap) {
    return arena_safe_to_allocate(a, need, zero);
  }
  // TODO: If we ever needed to grow the Arena, we need to implement it
  // here. For now just return 0
  //
  // size_t blocks = (min + ARENA_BLOCK_SIZE - 1) / ARENA_BLOCK_SIZE;
  // cap = blocks * ARENA_BLOCK_SIZE;
  LOG_WARN("Not enough space at arena %#x", a);
  return nullptr;
}
