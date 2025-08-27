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

#include "config.h"
#include "memory/arena.h"

#include <criterion/criterion.h>

#define TWO_BLOCKS  (unsigned int)(ARENA_BLOCK_SIZE * 2)
#define HEADER_SIZE (unsigned int)(sizeof(void *) + (sizeof(size_t) * 2))

void hexdump_grouped(const void *buf, size_t len, size_t group_size) {
  const unsigned char *p = buf;

  // Header: size markers
  printf("Offset    ");
  for (size_t i = 0; i < 16; i++) {
    if (i % group_size == 0) {
      printf("|");
    }
    printf("%2zu ", i);
  }
  printf("  ASCII\n");

  // Data rows
  for (size_t i = 0; i < len; i += 16) {
    printf("%08zx  ", i); // offset
    for (size_t j = 0; j < 16; j++) {
      if ((i + j) < len) {
        if (j % group_size == 0) {
          printf("|");
        }
        printf("%02X ", p[i + j]);
      } else {
        if (j % group_size == 0) {
          printf("|");
        }
        printf("  ");
      }
    }
    printf("  ");
    for (size_t j = 0; j < 16 && (i + j) < len; j++) {
      unsigned char c = p[i + j];
      printf("%c", (c >= 32 && c <= 126) ? c : '.');
    }
    printf("\n");
  }
}

void hexdump(const void *buf, size_t len) {
  const unsigned char *p = buf;
  for (size_t i = 0; i < len; i += 16) {
    printf("%08zx  ", i); // offset
    for (size_t j = 0; j < 16; j++) {
      if (i + j < len) {
        printf("%02X ", p[i + j]);
      } else {
        printf("   ");
      }
    }
    printf(" ");
    for (size_t j = 0; j < 16 && i + j < len; j++) {
      unsigned char c = p[i + j];
      printf("%c", (c >= 32 && c <= 126) ? c : '.');
    }
    printf("\n");
  }
}

Test(memory_arena, arena_lifecycle) {
  Arena *a = arena_make(2);

  cr_expect(a->next == nullptr);

  cr_expect(a->used == HEADER_SIZE, "Used field is not correct: %u != %u",
            (unsigned int)a->used, HEADER_SIZE);

  cr_expect(a->cap == (size_t)TWO_BLOCKS - HEADER_SIZE,
            "Cap field is not correct: %u != %u", (unsigned int)a->cap,
            (unsigned int)(TWO_BLOCKS - HEADER_SIZE));

  arena_destroy(a);
}

Test(memory_arena, allocation) {
  Arena *a  = arena_make(2);
  char *ptr = (char *)allocate(a, sizeof(char) * 18, 0);

  memcpy(ptr, "1234567890aeoishnt", (size_t)18);

  printf(">> %s\n", ptr);
  cr_expect(a->next == nullptr);

  auto expected_used = HEADER_SIZE + 18;
  cr_expect(a->used == expected_used, "Used field is not correct: %u != %u",
            (int)a->used, expected_used);

  auto expected_cap = (size_t)TWO_BLOCKS - HEADER_SIZE - 18;
  cr_expect(a->cap == expected_cap, "Cap field is not correct: %u != %u",
            (unsigned int)a->cap, (unsigned int)expected_cap);

  char *buf = (char *)calloc(100, 1);
  memcpy(buf, a, 100);
  cr_expect(memcmp((void *)&buf[HEADER_SIZE], ptr, 18) == 0,
            "Expected %s, got %s", ptr, buf);

  char *anotherptr = (char *)allocate(a, sizeof(char) * 40, 0);
  memcpy(anotherptr, "1234567890123456789012345678901234567890", (size_t)40);
  printf(">> %s\n", anotherptr);

  free(buf);
  buf = (char *)calloc(400, 1);
  memcpy(buf, a, 400);

  // 18 is from the previous allocation
  cr_expect(memcmp((void *)&buf[HEADER_SIZE + 18], anotherptr, 40) == 0,
            "Expected %s, got %s", anotherptr, buf);

  hexdump_grouped((void *)buf, 400, 8);
  free(buf);
}
