/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This library is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this library.  If not, see <https://www.gnu.org/licenses/>.
 */
#pragma once

#include "serene/rt/core.h"

typedef struct srn_context_t srn_context_t;
typedef struct srn_string_t srn_string_t;

/// A keyword: just a name. Unlike Clojure, slashes are part of the name, so
/// :foo/bar is a single keyword named "foo/bar" with no namespace component.
/// Keywords are interned engine-wide; two srn_keyword_make calls with the same
/// name return the same srn_value_t*.
typedef struct srn_keyword_t {
  srn_string_t *name;
} srn_keyword_t;

[[gnu::nonnull(1, 3)]] srn_value_t *srn_keyword_make(srn_context_t *ctx,
                                                     srn_metadata_t *metadata,
                                                     const char *name);
