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

#include "serene/rt/expressions.h"

int srn_is_closure(srn_value_t v) {
  if ((v & TAG_MASK) != TAG_PTR) {
    return 0;
  }

  srn_closure_t *cl = (srn_closure_t *)(v & ~TAG_MASK);
  return cl->h.type == Closure;
}

srn_closure_t *srn_value_to_closure(srn_value_t v) {
  if (!srn_is_closure(v)) {
    return nullptr;
  }
  return (srn_closure_t *)(v & ~TAG_MASK);
}
