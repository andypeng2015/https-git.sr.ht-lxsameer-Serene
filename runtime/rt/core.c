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

#include "serene/rt/core.h"

#include "serene/rt/context.h"
#include "serene/utils.h"

srn_value_t *srn_value_make(srn_context_t *ctx, srn_value_tag_t tag, srn_metadata_t *metadata,
                            void *payload) {
  PANIC_IF_NULL(ctx);

  switch (tag) {
  case VNil:
    return &nil_v;
  case VTrue:
    return &true_v;
  case VFalse:
    return &false_v;
  default:
    break;
  }

  srn_value_t *v = ALLOC(ctx, srn_value_t);
  v->type = tag;
  v->metadata = metadata;

  // At this point payload should not be null
  PANIC_IF_NULL(payload);

  switch (tag) {
  case VI64:
    v->as.i64 = *(int64_t *)payload;
    break;
  case VF64:
    v->as.f64 = *(double *)payload;
    break;
  case VList:
    v->as.pair = (srn_pair_t *)payload;
    break;
  case VSeq:
    v->as.seq = (srn_seq_t *)payload;
    break;
  case VQuote:
    PANIC("Not implemented");
  case VClosure:
    PANIC("Not implemented");
  case VNamespace:
    v->as.ns = (srn_namespace_t *)payload;
    break;
  case VString:
    v->as.string = (srn_string_t *)payload;
    break;
  case VSymbol:
    v->as.symbol = (srn_symbol_t *)payload;
    break;
  case VKeyword:
    v->as.keyword = (srn_keyword_t *)payload;
    break;
  case VMap:
    v->as.map = (srn_map_t *)payload;
    break;
  case VSet:
    v->as.set = (srn_set_t *)payload;
    break;
  case VError:
    v->as.error = (srn_error_t *)payload;
    break;
  default:
    PANIC("Should never happen");
  }
  return v;
}
