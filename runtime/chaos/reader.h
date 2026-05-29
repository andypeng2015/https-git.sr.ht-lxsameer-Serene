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

// Chaos reader. Parses a byte buffer into srn_syntax_t trees.
//
// Two public entry points: chaos_read drives the buffer associated
// with a namespace (loading it from disk if necessary), while
// chaos_read_string appends a fresh chunk to that buffer and parses
// the chunk in isolation. Both return every form they parsed, not one
// at a time.
//
// A chaos_reader_t is the internal cursor primitive. It is exposed in
// this header so other code can drive the per form machinery directly,
// but normal callers should reach for chaos_read or chaos_read_string.

#pragma once

#include <stddef.h>
#include <stdint.h>

#include "serene/rt/core.h"

typedef struct srn_context_t srn_context_t;
typedef struct srn_src_buffer_t srn_src_buffer_t;

typedef enum chaos_read_status_t {
  // All forms in scope were parsed successfully.
  CHAOS_READ_OK = 0,
  // No more forms in the buffer. The cursor sits at the buffer's end.
  CHAOS_READ_EOF,
  // A form began but the input ended before it finished. For
  // chaos_read_string the chunk is incomplete; for chaos_read the
  // whole file is.
  CHAOS_READ_INCOMPLETE,
  // The bytes encode a syntactically invalid form, or a referenced
  // namespace could not be found, or the buffer could not be loaded.
  CHAOS_READ_ERROR,
} chaos_read_status_t;

typedef struct chaos_read_err_t {
  // Diagnostic message for ERROR and INCOMPLETE. Points at a static
  // string literal owned by the reader. Callers do not free it.
  const char *error_msg;
  uint16_t error_line;
  uint16_t error_col;
} chaos_read_err_t;

typedef struct chaos_read_result_t {
  // Array of parsed forms, allocated through the context. May hold
  // partial results when `status` is INCOMPLETE or ERROR: forms parsed
  // before the failure are included.
  srn_syntax_t **nodes;
  size_t count;
  chaos_read_status_t status;
  chaos_read_err_t *err;
} chaos_read_result_t;

// Parse every form in the source buffer associated with the namespace
// named `ns_name`. The buffer must already be loaded for the
// namespace; the namespace to filename mapping that would let this
// function load on demand is not in place yet.
[[gnu::nonnull(1, 2)]] chaos_read_result_t *chaos_read(srn_context_t *ctx,
                                                       const char *ns_name);

// Append `src` to the buffer associated with the namespace named
// `ns_name` (creating an empty buffer if the namespace has none yet)
// and parse the appended bytes. Earlier buffer content is not
// reparsed; this is the REPL entry point.
[[gnu::nonnull(1, 2, 3)]] chaos_read_result_t *
chaos_read_string(srn_context_t *ctx, const char *ns_name, const char *src);
