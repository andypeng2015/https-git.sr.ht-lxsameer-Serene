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
#pragma once

#include "serene/rt/core.h"
#include "serene/rt/engine.h"

typedef struct srn_string_t srn_string_t;
typedef struct srn_namespace_t srn_namespace_t;

// TODO(lxsameer): Create the internalizing process as follows:
// 1. Each namespace should have a hash table to store a mapping of
//    hash -> symbol ptr
// 2. When creating a new symbol, look in that table, if the symbol
//    is already there, reuse it. Otherwise create it
typedef struct srn_symbol_t {
  srn_string_t *name;
  srn_namespace_t *ns;

  srn_object_id_t id;

} srn_symbol_t;

// Create a new symbol. IT DOES NOT INTERNALIZE THE SYMBOL.
[[gnu::nonnull(1, 3, 4)]]
srn_value_ref srn_symbol_make(srn_context_t *ctx, srn_metadata_t *metadata,
                              srn_namespace_t *ns, srn_string_t *name);
