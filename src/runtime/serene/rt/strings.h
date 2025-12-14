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

#include <stddef.h>
#include <stdint.h>

// TODO(lxsameer): Implement the WTF8 support based on Rust's implementation

typedef struct srn_string_t {
  // The buffer that holds the WTF8 sequence.
  uint8_t *buffer;
  // Size of the buffer
  size_t size;
  // length of the WTF-8 sequence in bytes
  size_t len;
} srn_string_t;
