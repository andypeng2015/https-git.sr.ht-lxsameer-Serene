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
 */

// Chaos reader: a Clojure-syntax reader that turns a byte buffer into runtime
// srn_value_t* trees. Handles nil/true/false, integers, doubles, strings,
// symbols (including namespaced foo/bar), keywords (:foo, :ns/foo), lists
// (...), vectors [...], maps {k v k v}, sets #{...}, and `;` line comments.
// Commas are whitespace.

#pragma once

#include <stddef.h>
#include <stdint.h>

#include "serene/rt/core.h"

typedef struct srn_context_t srn_context_t;
typedef struct srn_namespace_t srn_namespace_t;

typedef enum chaos_read_status_t {
  CHAOS_READ_OK = 0,
  CHAOS_READ_EOF,
  CHAOS_READ_ERROR,
} chaos_read_status_t;

typedef struct chaos_reader_t {
  // Input buffer (not owned).
  const char *src;
  size_t len;
  size_t pos;

  // 1-based line / column at `pos`.
  uint16_t line;
  uint16_t col;
  // Source-manager buffer id, stamped into emitted metadata.
  uint16_t buffer_id;

  // Allocation context and namespace used to intern symbols.
  srn_context_t *ctx;
  srn_namespace_t *ns;

  // Result of the most recent chaos_read call.
  chaos_read_status_t status;
  // Set after CHAOS_READ_ERROR. Allocated in ctx.
  const char *error_msg;
  uint16_t error_line;
  uint16_t error_col;
} chaos_reader_t;

[[gnu::nonnull(1, 2, 3, 5)]] void
chaos_reader_init(chaos_reader_t *r, srn_context_t *ctx, srn_namespace_t *ns,
                  uint16_t buffer_id, const char *src, size_t len);

// Read one form. Returns nullptr at EOF or on parse error; the caller
// disambiguates via r->status.
[[gnu::nonnull(1)]] srn_value_t *chaos_read(chaos_reader_t *r);
