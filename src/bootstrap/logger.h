/* Serene programming language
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

#include <stdio.h>
#include <uchar.h>

#include "compiler/state.h"

// TODO: Implement a proper logger

void lsc_log(const State *state, const LogLevel level, const char8_t *msg) {
  if (state->log_level <= level) {
    printf("%s\n", msg);
  }
}

void lsc_debug(const State *state, const char8_t *msg) { lsc_log(state, DEBUG, msg); }
void lsc_info(const State *state, const char8_t *msg) { lsc_log(state, INFO, msg); }
void lsc_warn(const State *state, const char8_t *msg) {
  if (state->log_level <= WARN) {
    fprintf(stderr, "%s\n", msg);
  }
}
