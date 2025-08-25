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

#include <stdint.h>

// Since lscz suppose to be a small interpreter, we make a lot of
// assumptions to make it simpler. This file contains all the nubs
// to tune the interpreter.

// TL;DR: Assumptions:
// 1) lscz is single threaded
// 2) lscz only targets wasm32-wasi
// 3) The only user of lscz is Serene, so we can cut some corners

#define MAX_NUMBER_OF_LOAD_PATHS 32

// This has to be multiples of 64 since wasm memory grows in 64Kb pages
#define ARENA_BLOCK_SIZE 2 * 64 * 1024

#define PERM_ALLOCATOR_NUMBER_OF_PAGES 4
#define SCRATCH_ALLOCATOR_NUMBER_OF_PAGES 2

#define LOG_LEVEL_LIST                                                                             \
  X(TRACE)                                                                                         \
  X(DEBUG)                                                                                         \
  X(INFO)                                                                                          \
  X(WARN)                                                                                          \
  X(ERR)                                                                                           \
  X(FATAL)

enum log_level : uint8_t {
#define X(name) name,
  LOG_LEVEL_LIST
#undef X
};

const char *log_level_to_string(enum log_level l) {
  switch (l) {
#define X(name)                                                                                    \
  case name:                                                                                       \
    return #name;
    LOG_LEVEL_LIST
#undef X
  default:
    return "UNKNOWN";
  }
}

typedef enum log_level log_level_t;

#define DEFAULT_LOG_LEVEL TRACE
