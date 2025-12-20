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

#include "serene/rt/protocols.h"

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/strings.h"
#include "serene/utils.h"

#include <string.h>

static inline srn_value_ref equality_to_value(bool cond) {
  return (int)cond ? &true_v : &false_v;
}

srn_value_ref srn_value_eq(srn_context_t *ctx, const srn_value_ref a,
                           const srn_value_ref b) {
  PANIC_IF_NULL(ctx);
  if (a == nullptr || b == nullptr || (a->type != b->type)) {
    return &false_v;
  }

  switch (a->type) {
  case VSymbol:
    // Pointer equality
    return equality_to_value(VALUE_AS_SYMBOL(a) == VALUE_AS_SYMBOL(b));
  case VString:
    srn_string_t *str_a = VALUE_AS_STRING(a);
    srn_string_t *str_b = VALUE_AS_STRING(b);

    return equality_to_value(srn_string_eq(str_a, str_b));
  case VError:
    // Pointer equality
    return equality_to_value(VALUE_AS_ERROR(a) == VALUE_AS_ERROR(b));
  default:
    return &false_v;
  }
}
