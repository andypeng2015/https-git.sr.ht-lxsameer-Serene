/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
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

#include "serene/rt/abi.h"

#include <stdio.h>
#include <stdlib.h>

#include "config.h"
#include "serene/rt/closures.h"
#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/utils.h"

srn_value_ref srn_apply_c(srn_context_t *ctx, srn_value_ref fn,
                          srn_value_ref argv, uint32_t argc) {
  if (IS_A(fn, VClosure)) {
    PANIC_WITH_CTX(ctx, "apply: not a function");
  }
  srn_closure_t *cl = AS_CLOSURE(fn);
  if (cl == nullptr) {
    PANIC_WITH_CTX(ctx, "Not a closure value");
  }
  srn_fnptr_t fnptr = cl->fn;
  // Internal fn type is (srn_context_t*, srn_value_ref*, u32) -> srn_value_ref
  // using fastcc in IR, but here it's just a plain function pointer; call
  // through.
  return fnptr(ctx, argv, argc);
}

srn_value_ref srn_call_cprimitive(srn_context_t *ctx, srn_cprim_fn_t f,
                                  srn_value_ref argv, uint32_t argc) {
  return f(ctx, argv, argc);
}

srn_value_ref srn_call0(srn_context_t *ctx, srn_value_ref fun) {
  return srn_apply_c(ctx, fun, nullptr, 0);
}
srn_value_ref srn_call1(srn_context_t *ctx, srn_value_ref fun,
                        srn_value_ref a0) {
  srn_value_ref argv[1] = {a0};
  return srn_apply_c(ctx, fun, (srn_value_ref)argv, 1);
}
srn_value_ref srn_call2(srn_context_t *ctx, srn_value_ref fun, srn_value_ref a0,
                        srn_value_ref a1) {
  srn_value_ref argv[2] = {a0, a1};
  return srn_apply_c(ctx, fun, (srn_value_ref)argv, 2);
}
