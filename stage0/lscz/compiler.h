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
#include "memory/arena.h"

typedef struct CompilerConfig {
  const char *load_paths[MAX_NUMBER_OF_LOAD_PATHS];
} CompilerConfig;

/* typedef struct SourceManager { */

/* } SourceManager; */

typedef struct Compiler {
  CompilerConfig config;
  Arena *perm_allocator;
  Arena *scretch_pad;
} Compiler;

static inline Compiler *compiler_init(const CompilerConfig config) {
  LOG_TRACE("Initializing the compiler");
  Arena *perm_alloc = arena_make(PERM_ALLOCATOR_NUMBER_OF_PAGES);
  CHECK_PTR(perm_alloc);
  Compiler *compiler = arena_alloc(perm_alloc, Compiler);
  compiler->config = config;
  compiler->perm_allocator = perm_alloc;
  compiler->scretch_pad = arena_make(SCRATCH_ALLOCATOR_NUMBER_OF_PAGES);
  CHECK_PTR(compiler->scretch_pad);
  LOG_TRACE("Initialization DONE");
  return compiler;
}
