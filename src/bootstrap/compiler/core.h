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

#ifndef SRN_COMPILER_CORE_H
#define SRN_COMPILER_CORE_H

#include "compiler/config.h"
#include <stdatomic.h>

#include <uv.h>

// TODO: replace this dummy impl with a binary tree like structure
// for unique IDs like how GHC does it. Or even Unison lang maybe
typedef unsigned int srn_id_t;

typedef struct compiler {
  // Main evenloop that we use for concurrency. It runs inside
  // the interpreter to let the compiler take care of concurrency.
  uv_loop_t *loop;
  compiler_config_t *config;
  atomic_uint id_counter;
} compiler_t;

void compiler_init(compiler_t *compiler [[gnu::nonnull]]);

void compiler_shutdown(compiler_t *compiler [[gnu::nonnull]]);

static inline void panic(compiler_t *compiler, const char *msg, const char *file, int line);

srn_id_t compiler_get_fresh_id(compiler_t *compiler);

#define PANIC(c, msg) panic(c, msg, __FILE__, __LINE__)

#endif
