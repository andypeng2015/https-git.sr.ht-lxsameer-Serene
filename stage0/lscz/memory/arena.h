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
#pragma once

#include "common.h"
#include "config.h"

#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct Arena {
  // Pointer to the next possible page
  struct Arena *next;
  size_t used, cap;
  unsigned char data[];
} Arena;

/** Create a new arena returning a pointer to it's head
 * Each arena may have multiple pages.
 *
 * @param size_factor is a number that dictates how big the arena should be.
 * The arena size will be calculated like:
 * (size_factor * ARENA_BLOCK_SIZE)
 */
static inline Arena *arena_make(size_t size_factor) {
  // Since we're targeting wasm and wasi's memory grows in chunks of 64kb
  // We allocate pages that are multiples of 64kb
  Arena *b = (Arena *)malloc(ARENA_BLOCK_SIZE);
  b->next = nullptr;
  b->used = sizeof(Arena);
  b->cap = ARENA_BLOCK_SIZE * size_factor;

  return b;
}

// Destro an arena with its pages
static inline void arena_destroy(Arena *a) {
  if (a == nullptr) {
    return;
  }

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
static inline void *arena_safe_to_allocate(Arena *a, size_t need) {
  CHECK_PTR(a);
  size_t align = sizeof(max_align_t);
  uintptr_t base = (uintptr_t)a->data + a->used;
  uintptr_t aligned = (base + (align - 1)) & ~(uintptr_t)(align - 1);
  size_t padding = (size_t)(aligned - base);

  assert(aligned + need <= (uintptr_t)a->data + a->cap);
  a->used += padding + need;
  return (void *)aligned;
}

[[gnu::malloc]] static inline void *allocate(Arena *a, size_t need) {
  CHECK_PTR(a);

  size_t actual = need + alignof(max_align_t);

  if (actual < a->cap) {
    return arena_safe_to_allocate(a, need);
  }
  // TODO: If we ever needed to grow the Arena, we need to implement it
  // here. For now just return 0
  //
  // size_t blocks = (min + ARENA_BLOCK_SIZE - 1) / ARENA_BLOCK_SIZE;
  // cap = blocks * ARENA_BLOCK_SIZE;
  return 0;
}

#define arena_alloc(A, T) ((T *)arena_alloc_align((A), sizeof(T), alignof(T)))
#define arena_alloc_n(A, T, N) ((T *)arena_alloc_align((A), (sizeof(T) * (N)), alignof(T)))

/* static inline char *arena_strdup(Arena *A, const char *s) { */
/*   size_t len = strlen(s); */
/*   char *p = arena_alloc_n(A, char, len + 1); */
/*   memcpy(p, s, len + 1); */
/*   return p; */
/* } */
