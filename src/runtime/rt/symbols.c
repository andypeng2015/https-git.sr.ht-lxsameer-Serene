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

#include "serene/rt/symbols.h"

#include "serene/rt/context.h"
#include "serene/rt/engine.h"
#include "serene/rt/strings.h"
#include "serene/utils.h"

srn_value_t srn_symbol_make(srn_context_t *ctx, srn_metadata_t *metadata,
                            srn_namespace_t *ns, srn_string_t *name) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(ns);
  PANIC_IF_NULL(name);

  srn_symbol_t *sym = ALLOC(ctx, srn_symbol_t);
  sym->name         = srn_string_copy(ctx, name);

  sym->ns = ns;
  sym->id = srn_allocate_object_id(ctx->engine);

  srn_value_t v = {.type = VSymbol, .metadata = metadata, .as.symbol = sym};
  return v;
}
