/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This library is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this library.  If not, see <https://www.gnu.org/licenses/>.
 */

#pragma once

#include <llvm-c/LLJIT.h>

#include "serene/rt/errors.h"

typedef struct srn_engine_t srn_engine_t;
typedef struct srn_mm_t srn_mm_t;

typedef struct srn_jit_module_t {
  LLVMOrcThreadSafeModuleRef tsm;
  srn_context_t *ctx;
} srn_jit_module_t;

typedef struct srn_context_t srn_context_t;

typedef struct srn_jit_t {
  LLVMOrcLLJITRef llvm_jit;
  LLVMOrcLLJITBuilderRef builder;
} srn_jit_t;

[[gnu::nonnull(1)]] srn_jit_t *srn_jit_make(srn_mm_t *mm);

/// Creates a jit engine and sets the given `result` to it.
[[gnu::nonnull(1)]] int srn_jit_init(srn_jit_t *result);
[[gnu::nonnull(1)]] int srn_jit_shutdown(srn_jit_t *jit);

/// Add a module to the jit compiler
[[gnu::nonnull(1)]] srn_error_t *srn_jit_add_module(srn_context_t *ctx,
                                                    srn_jit_module_t *module);
