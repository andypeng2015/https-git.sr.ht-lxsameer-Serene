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

#include "common.h"
#include "config.h"
#include "memory/arena.h"

#include <criterion/criterion.h>

static inline void check_area_state(Arena *target, Arena *next, size_t used,
                                    size_t cap) {
  cr_expect(target->next == next);
  cr_expect(target->used == used, "Used field is not correct: %d != %d",
            (int)target->used, 4);
  cr_expect(target->cap == cap);
}

Test(memory_arena, arena_lifecycle) {
  Arena *a = arena_make(2);

  check_area_state(a, nullptr, sizeof(Arena *) + (sizeof(size_t) * 2),
                   (size_t)ARENA_BLOCK_SIZE * 2);

  arena_destroy(a);
  check_area_state(a, nullptr, 0, 0);
}

Test(memory_arena, allocation) {
  Arena *a  = arena_make(1);
  void *ptr = allocate(a, 20, 0);

  check_area_state(a, nullptr, sizeof(Arena *) + (sizeof(size_t) * 2),
                   (size_t)ARENA_BLOCK_SIZE * 2);

  UNUSED(ptr);
}
