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

static inline void *arena_malloc(size_t n) {
  void *p = malloc(n);
  CHECK_PTR_MSG(p, "Couldn't allocate memory for the Arena. Probably OOM.");
  return p;
}

typedef struct Arena {
  struct Arena *next;
  size_t used, cap;
  unsigned char data[];
} Arena;

static inline Arena *arena_make() {
  Arena *b = (Arena *)arena_malloc(sizeof(Arena) + ARENA_BLOCK_SIZE);
  b->next = nullptr;
  b->used = 0;
  b->cap = ARENA_BLOCK_SIZE;

  return b;
}

static inline void arena_destroy(Arena *A) {
  for (ArenaBlock *b = A->head; b;) {
    ArenaBlock *n = b->next;
    free(b);
    b = n;
  }
  A->head = nullptr;
}

static inline void arena_clear(Arena *A) {
  if (!A->head) {
    return;
  }
  ArenaBlock *keep = A->head;
  for (ArenaBlock *b = keep->next; b;) {
    ArenaBlock *n = b->next;
    free(b);
    b = n;
  }
  keep->next = nullptr;
  keep->used = 0;
}

static inline void arena_push_block(Arena *A, size_t need) {
  size_t cap = ARENA_BLOCK_SIZE;
  size_t min = need + alignof(max_align_t);
  if (min > cap) {
    size_t blocks = (min + ARENA_BLOCK_SIZE - 1) / ARENA_BLOCK_SIZE;
    cap = blocks * ARENA_BLOCK_SIZE;
  }
  ArenaBlock *b = (ArenaBlock *)arena_malloc(sizeof(ArenaBlock) + cap);
  b->next = A->head;
  b->used = 0;
  b->cap = cap;
  A->head = b;
}

static inline void *arena_alloc_align(Arena *A, size_t n, size_t align) {
  if (align < alignof(max_align_t)) {
    align = alignof(max_align_t);
  }

  if (!A->head) {
    arena_push_block(A, n + align);
  }

  for (;;) {
    ArenaBlock *b = A->head;
    uintptr_t base = (uintptr_t)b->data + b->used;
    uintptr_t aligned = (base + (align - 1)) & ~(uintptr_t)(align - 1);
    size_t padding = (size_t)(aligned - base);
    if (aligned + n <= (uintptr_t)b->data + b->cap) {
      b->used += padding + n;
      return (void *)aligned;
    }
    arena_push_block(A, n + align);
  }
}
#define arena_alloc(A, T) ((T *)arena_alloc_align((A), sizeof(T), alignof(T)))
#define arena_alloc_n(A, T, N) ((T *)arena_alloc_align((A), (sizeof(T) * (N)), alignof(T)))

static inline char *arena_strdup(Arena *A, const char *s) {
  size_t len = strlen(s);
  char *p = arena_alloc_n(A, char, len + 1);
  memcpy(p, s, len + 1);
  return p;
}
