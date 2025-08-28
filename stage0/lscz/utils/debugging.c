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

#include "debugging.h"

#include <stdio.h>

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
  hexdump_grouped(buf, len, (size_t)64);
}
