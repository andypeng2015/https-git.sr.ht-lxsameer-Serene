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

#include <assert.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// NOTE: If you're changing this struct, make sure to adjust the size of
// the header in `arena_header_size` function
typedef struct Arena {
  // Pointer to the next possible page
  struct Arena *next;

  // Used counts from the beginning of the arena, so frome (Arena *)
  size_t used;

  // Cap counts the remaining size which would be:
  // Allocation size - used (including the header size) - possible padding
  size_t cap;

  unsigned char data[];
} Arena;

typedef struct Snapshot {
  Arena *next;
  size_t used, cap;
} Snapshot;

// returns the header size of Arena (instead of embedding a header struct)
// this is just simpler
size_t arena_header_size(void);

/** Create a new arena returning a pointer to it's head
 * Each arena may have multiple pages.
 *
 * @param size_factor is a number that dictates how big the arena should be.
 * The arena size will be calculated like:
 * (size_factor * ARENA_BLOCK_SIZE)
 */
Arena *arena_make(size_t size_factor);

// Destro an arena with its pages
void arena_destroy(Arena *a);

// TODO: Write another version to set the alignment instead of using `max_align_t`
[[gnu::malloc]] void *allocate(Arena *a, size_t need, bool zero);

static inline Snapshot arena_snapshot(Arena *a) {
  Snapshot s = {.next = a->next, .used = a->used, .cap = a->cap};
  LOG_TRACE("Snapshot: Arena: %#x, Used: %d, Cap: %d", s.next, s.used, s.cap);
  return s;
}

static inline void arena_rollback(Arena *a, Snapshot s) {
  LOG_TRACE("Rollback: Arena: %#x, Used: %d, Cap: %d", s.next, s.used, s.cap);
  a->next = s.next;
  a->used = s.used;
  a->cap = s.cap;
}

#define arena_alloc(A, T) ((T *)allocate((A), sizeof(T), 0))
#define arena_calloc(A, T) ((T *)allocate((A), sizeof(T), 1))

#define arena_alloc_n(A, T, N) ((T *)allocate((A), (sizeof(T) * (N)), 0))
#define arena_calloc_n(A, T, N) ((T *)allocate((A), (sizeof(T) * (N)), 1))

/* static inline char *arena_strdup(Arena *A, const char *s) { */
/*   size_t len = strlen(s); */
/*   char *p = arena_alloc_n(A, char, len + 1); */
/*   memcpy(p, s, len + 1); */
/*   return p; */
/* } */
