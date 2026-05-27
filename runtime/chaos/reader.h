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

// Chaos reader. Parses a Clojure shaped byte buffer into an srn_syntax_t
// tree. The reader is stateless across calls. Source bytes and the
// persistent cursor (position, line, column) live on the srn_src_buffer_t
// supplied by the source manager. Successive chaos_read calls advance
// that cursor and naturally pick up bytes appended to the buffer between
// calls, which is what makes REPL accumulation work.
//
// Recognized forms: nil, true, false, integers, doubles (emitted as raw
// text inside SNumber), strings, symbols (including names containing
// `/`), keywords, lists `(...)`, vectors `[...]`, maps `{k v ...}`, and
// quote `'x`. Commas are whitespace. `;` starts a line comment.

#pragma once

#include <stddef.h>
#include <stdint.h>

#include "serene/rt/core.h"

typedef struct srn_context_t srn_context_t;
typedef struct srn_src_buffer_t srn_src_buffer_t;

typedef enum chaos_read_status_t {
  // A complete form was read into `node`.
  CHAOS_READ_OK = 0,
  // No more forms in the buffer. The cursor sits at the buffer's end.
  CHAOS_READ_EOF,
  // A form began but the buffer ended before it finished. The cursor
  // is rewound to where the form started so a subsequent chaos_read
  // (after the buffer is appended to) restarts from the same point.
  CHAOS_READ_INCOMPLETE,
  // The bytes encode a syntactically invalid form. The cursor is left
  // at the failure site.
  CHAOS_READ_ERROR,
} chaos_read_status_t;

typedef struct chaos_read_result_t {
  // The parsed form. Non null only when `status == CHAOS_READ_OK`.
  srn_syntax_t *node;

  chaos_read_status_t status;

  // Diagnostic message for CHAOS_READ_ERROR and CHAOS_READ_INCOMPLETE.
  // Points at a static string literal owned by the reader. Callers do
  // not free it.
  const char *error_msg;
  uint16_t error_line;
  uint16_t error_col;
} chaos_read_result_t;

// Read a single form from `buf`, starting at its persistent cursor.
// Allocates the syntax tree and per node metadata through `ctx`.
[[gnu::nonnull(1, 2)]] chaos_read_result_t
chaos_read(srn_context_t *ctx, srn_src_buffer_t *buf);
