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
#include "serene/rt/pairs.h"

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/utils.h"

srn_value_t *srn_pair_make(srn_context_t *ctx, srn_metadata_t *metadata, srn_value_t *car,
                           srn_value_t *cdr) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(car);
  PANIC_IF_NULL(cdr);
  srn_pair_t *pair = ALLOC(ctx, srn_pair_t);
  pair->car = car;
  pair->cdr = cdr;
  return srn_value_make(ctx, VList, metadata, (void *)pair);
}
