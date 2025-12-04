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

#include <llvm-c/Core.h>
#include <llvm-c/Error.h>
#include <llvm-c/LLJIT.h>
#include <llvm-c/Support.h>
#include <llvm-c/Target.h>

#include <stdio.h>

#include <serene/rt/engine.h>

#include "serene/rt/mm/interface.h"

int handleError(LLVMErrorRef Err) {
  char *ErrMsg = LLVMGetErrorMessage(Err);
  UNUSED(fprintf(stderr, "Error: %s\n", ErrMsg));
  LLVMDisposeErrorMessage(ErrMsg);
  return 1;
}

int main() {
  srn_mm_t *mm = srn_mm_init();
  PANIC_IF_NULL(mm);
  srn_engine_t *engine = srn_engine_make(mm);
  PANIC_IF_NULL(engine);

  srn_engine_shutdown(engine);
  srn_mm_shutdown(mm);
  return 0;
}
