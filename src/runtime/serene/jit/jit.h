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

#include <llvm-c/LLJIT.h>

typedef struct srn_context_t srn_context_t;

// Why a vtable? it makes it easier to swap some of the bits an pieces
typedef struct srn_jit_i {
  LLVMOrcLLJITRef engine;

  // This function should set the `engine` from above
  int (*init)(struct srn_jit_i *jit);
  int (*shutdown)(struct srn_jit_i *jit);
} srn_jit_i;

srn_jit_i *srn_make_engine(srn_context_t *ctx);
