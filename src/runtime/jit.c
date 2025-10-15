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

#include "serene/jit/jit.h"

#include <llvm-c/Core.h>
#include <llvm-c/Error.h>
#include <llvm-c/LLJIT.h>
#include <llvm-c/Support.h>
#include <llvm-c/Target.h>

#include <stdio.h>

#include "serene/gc/gc.h"
#include "serene/rt/context.h"
#include "serene/rt/utils.h"

static inline int handle_error(LLVMErrorRef err) {

  // TODO: Use the runtime diagnostic system here.
  char *err_msg = LLVMGetErrorMessage(err);
  fprintf(stderr, "Error: %s\n", err_msg);
  LLVMDisposeErrorMessage(err_msg);
  return 1;
}

int srn_init_jit(srn_jit_t *jit) {
  PANIC_IF_NULL(jit);

  int result = 0;
  // TODO: Check for the target platform and setup the codegen
  // and printer accordingly. Only applies to when we want to
  // link the jit library into the target binary.

  // Initialize native target codegen and asm printer.
  LLVMInitializeNativeTarget();
  LLVMInitializeNativeAsmPrinter();

  // Create the JIT instance.
  LLVMOrcLLJITRef engine = nullptr;
  {
    LLVMErrorRef err = nullptr;
    err              = LLVMOrcCreateLLJIT(&engine, nullptr);
    if (err) {
      result = handle_error(err);
      LLVMShutdown();
      return result;
    }
  }
  jit->engine = engine;
  return 0;
}

int srn_shutdown_jit(srn_jit_t *jit) {
  LLVMErrorRef err = LLVMOrcDisposeLLJIT(jit->engine);
  if (err) {
    return handle_error(err);
  }
  return 0;
}

srn_jit_t *srn_make_engine(srn_context_t *ctx) {
  srn_jit_t *jit = (srn_jit_t *)ctx->gc->alloc(sizeof(srn_jit_t));
  jit->init      = &srn_init_jit;
  jit->shutdown  = &srn_shutdown_jit;
  return jit;
}
