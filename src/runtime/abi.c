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

#include "serene/rt/abi.h"

#include <stdio.h>
#include <stdlib.h>

#include "config.h"
#include "serene/rt/expressions.h"

void srn_panic(srn_context_t *ctx, const char *msg) {
  UNUSED(ctx);
  fprintf(stderr, "%s\n", msg);
  abort();
}

srn_value_t srn_apply_c(srn_context_t *ctx, srn_value_t fn, srn_value_t *argv,
                        uint32_t argc) {
  if (!srn_is_closure(fn)) {
    srn_panic(ctx, "apply: not a function");
  }
  srn_closure_t *cl = srn_value_to_closure(fn);
  if (cl == nullptr) {
    srn_panic(ctx, "Not a closure value");
  }
  srn_function_t code = cl->codeptr;
  // Internal fn type is (srn_context_t*, srn_value_t*, u32) -> srn_value_t
  // using fastcc in IR, but here it's just a plain function pointer; call
  // through.
  return code(ctx, argv, argc);
}

srn_value_t srn_call_cprimitive(srn_context_t *ctx, srn_cprim_fn_t f,
                                srn_value_t *argv, uint32_t argc) {
  return f(ctx, argv, argc);
}

srn_value_t srn_call0(srn_context_t *ctx, srn_value_t fun) {
  return srn_apply_c(ctx, fun, nullptr, 0);
}
srn_value_t srn_call1(srn_context_t *ctx, srn_value_t fun, srn_value_t a0) {
  srn_value_t argv[1] = {a0};
  return srn_apply_c(ctx, fun, argv, 1);
}
srn_value_t srn_call2(srn_context_t *ctx, srn_value_t fun, srn_value_t a0,
                      srn_value_t a1) {
  srn_value_t argv[2] = {a0, a1};
  return srn_apply_c(ctx, fun, argv, 2);
}
