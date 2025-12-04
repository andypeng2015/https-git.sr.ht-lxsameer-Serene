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

#include "serene/utils.h"

#include <stdio.h>
#include <stdlib.h>

#include "config.h"

// TODO(lxsameer): unwind the stack
void srn_panic(const char *msg, const char *file, size_t line, const char *fn) {
  (void)fprintf(stderr, "PANIC: %s %s:%zu (%s)\n", msg, file, line, fn);
  (void)fflush(nullptr);
#if SERENE_DEBUG
  __builtin_debugtrap();
  __builtin_unreachable();
#else
  abort();
#endif
}
