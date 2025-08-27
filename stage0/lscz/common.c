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

void lscz_log(log_level_t level, const char *file, int line, const char *fmt,
              ...) {
  if (level >= DEFAULT_LOG_LEVEL) {
    va_list args;
    va_start(args, fmt);
    printf("[%s][%s:%d] ", log_level_to_string(level), file, line);
    vprintf(fmt, args);
    printf("\n");
    va_end(args);
  }
}
