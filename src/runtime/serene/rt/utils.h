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

void srn_panic(const char *msg, const char *file, size_t line, const char *fn);

#define PANIC(msg) srn_panic(msg, __FILE__, __LINE__, __func__)

#define PANIC_IF(cond, msg) \
  do {                      \
    if (cond) {             \
      PANIC(msg);           \
    }                       \
  } while (0)

#define PANIC_IF_NULL(ptr) PANIC_IF((ptr) == nullptr, "Null pointer")
