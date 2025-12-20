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

#include "serene/rt/context.h"
#include "serene/rt/engine.h"
#include "serene/rt/impl/hashmap.h"
#include "serene/utils.h"

typedef struct srn_value_t srn_value_t;
typedef struct srn_value_t *srn_value_ref;
typedef struct srn_string_t srn_string_t;

// There's no reason behind this number, just me guessing

#define MAX_NS_NAME_LEN 4096

typedef struct srn_namespace_t {
  srn_string_t *name;
  srn_object_id_t id;
  srn_context_t *root_context;
  // A mapping symbol names to (srn_value_t with type symbol).
  // Since `hmap_t` hashes out the name, it's really a mapping from unsigned
  // 32bit integer to symbols
  hmap_t sym_table;
  srn_spinlock_t sym_table_lock;
} srn_namespace_t;

// Creates a new namespace in the give context. The given context will NOT
// be the namespace's root context
[[gnu::nonnull(1)]]
srn_value_ref srn_namespace_make(srn_context_t *ctx, srn_metadata_t *metadata,
                                 srn_string_t *name);
[[gnu::nonnull(1, 3)]]
srn_value_ref srn_namespace_intern(srn_context_t *ctx, srn_metadata_t *metadata,
                                   srn_namespace_t *ns,
                                   srn_string_t *symbol_name);
