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
#pragma once

#include "serene/rt/core.h"
#include "serene/rt/impl/hashmap.h"

typedef struct srn_context_t srn_context_t;

// A persistent, immutable map. Backed by the CHAMT in
// serene/rt/impl/hashmap.h. Keys and values are both srn_value_t*.
typedef struct srn_map_t {
  hmap_t inner;
} srn_map_t;

[[gnu::nonnull(1)]] srn_value_t *srn_map_empty(srn_context_t *ctx,
                                               srn_metadata_t *metadata);

[[gnu::nonnull(1, 3, 4, 5)]] srn_value_t *
srn_map_assoc(srn_context_t *ctx, srn_metadata_t *metadata, srn_value_t *map,
              srn_value_t *key, srn_value_t *value);
