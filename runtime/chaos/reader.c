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

#include "chaos/reader.h"

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/engine.h"
#include "serene/rt/errors.h"
#include "serene/rt/impl/seq.h"
#include "serene/rt/namespaces.h"
#include "serene/rt/src_manager.h"
#include "serene/utils.h"

#include <ctype.h>
#include <string.h>

// ---------------------------------------------------------------------------
// Reader state
//
// parse_state_t bundles the per call scratch space: a pointer to the
// reader being driven (which owns the cursor), the allocation context,
// and the status / error slots the parser writes to as it goes.
// ---------------------------------------------------------------------------

typedef struct chaos_reader_t {
  srn_context_t *ctx;
  srn_src_buffer_t *buf;
  size_t cursor;
  uint16_t line;
  uint16_t col;

} chaos_reader_t;

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

static chaos_reader_t *chaos_reader_init(srn_context_t *ctx, const char *ns_name) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(ns_name);

  hmap_key_t k = {.data = (void *)ns_name, .len = strnlen(ns_name, (size_t)MAX_NS_NAME_LEN)};
  srn_namespace_t *ns = (srn_namespace_t *)hmap_lookup(ctx, &ctx->engine->namespaces, &k, nullptr);

  if (ns == nullptr) {
    return nullptr;
  }

  chaos_reader_t *r = ALLOC(ctx, chaos_reader_t);
  r->ctx = ctx;
  r->buf = buf;
  r->cursor = 0;
  r->line = 1;
  r->col = 1;
}

static inline bool at_eof(const parse_state_t *p) {
  return p->reader->cursor >= p->reader->buf->len;
}

static inline char peek(const parse_state_t *p) {
  return at_eof(p) ? '\0' : (char)p->reader->buf->bytes[p->reader->cursor];
}

static inline char peek_at(const parse_state_t *p, size_t off) {
  size_t pos = p->reader->cursor + off;
  return pos >= p->reader->buf->len ? '\0' : (char)p->reader->buf->bytes[pos];
}

static inline char advance(parse_state_t *p) {
  if (at_eof(p)) {
    return '\0';
  }
  char c = (char)p->reader->buf->bytes[p->reader->cursor++];
  if (c == '\n') {
    p->reader->line += 1;
    p->reader->col = 1;
  } else {
    p->reader->col += 1;
  }
  return c;
}

static inline bool is_ws(char c) {
  // Clojure treats commas as whitespace.
  return c == ' ' || c == '\t' || c == '\r' || c == '\n' || c == ',';
}

static inline bool is_terminator(char c) {
  return c == '\0' || is_ws(c) || c == '(' || c == ')' || c == '[' || c == ']' || c == '{' ||
         c == '}' || c == '"' || c == ';' || c == '\'';
}

static void skip_ws_and_comments(parse_state_t *p) {
  for (;;) {
    char c = peek(p);
    if (is_ws(c)) {
      advance(p);
    } else if (c == ';') {
      while (!at_eof(p) && peek(p) != '\n') {
        advance(p);
      }
    } else {
      break;
    }
  }
}

// ---------------------------------------------------------------------------
// Status helpers
// ---------------------------------------------------------------------------

// Mark `p` as a hard parse error and return null so callers propagate.
static srn_syntax_t *set_error(parse_state_t *p, const char *msg) {
  p->status = CHAOS_READ_ERROR;
  p->error_msg = msg;
  p->error_line = p->reader->line;
  p->error_col = p->reader->col;
  return nullptr;
}

// Mark `p` as a partial read. The reader's cursor is left wherever
// the parser stopped; nothing reuses it after an INCOMPLETE return,
// so there is no rewind.
static srn_syntax_t *set_incomplete(parse_state_t *p, const char *msg) {
  p->status = CHAOS_READ_INCOMPLETE;
  p->error_msg = msg;
  p->error_line = p->reader->line;
  p->error_col = p->reader->col;
  return nullptr;
}

// ---------------------------------------------------------------------------
// Allocation helpers
// ---------------------------------------------------------------------------

static srn_metadata_t *make_metadata(parse_state_t *p, uint16_t line, uint16_t col, uint16_t len) {
  srn_src_location_t *loc = ALLOC(p->ctx, srn_src_location_t);
  loc->buffer_id = 0;
  loc->line = line;
  loc->col = col;
  loc->len = len;
  srn_metadata_t *md = ALLOC(p->ctx, srn_metadata_t);
  md->loc = loc;
  md->raw_expr = nullptr;
  return md;
}

static srn_syntax_t *syntax_make(srn_context_t *ctx, srn_syntax_tag_t tag, srn_metadata_t *md) {
  srn_syntax_t *s = ALLOC(ctx, srn_syntax_t);
  s->type = tag;
  s->metadata = md;
  return s;
}

// Copy a slice of the source bytes into a fresh, null terminated buffer
// allocated in `p->ctx`.
static char *copy_slice(parse_state_t *p, size_t start, size_t len) {
  char *buf = srn_allocate(p->ctx, len + 1, alignof(char));
  if (len > 0) {
    memcpy(buf, p->reader->buf->bytes + start, len);
  }
  buf[len] = '\0';
  return buf;
}

// Collect characters into a fresh, null terminated string up to the
// next terminator. Advances the cursor past the token.
static char *read_token(parse_state_t *p, size_t *out_len) {
  size_t start = p->reader->cursor;
  while (!at_eof(p) && !is_terminator(peek(p))) {
    advance(p);
  }
  size_t len = p->reader->cursor - start;
  if (out_len != nullptr) {
    *out_len = len;
  }
  return copy_slice(p, start, len);
}

// ---------------------------------------------------------------------------
// Form readers
// ---------------------------------------------------------------------------

static srn_syntax_t *read_form(parse_state_t *p);

static srn_syntax_t *read_string(parse_state_t *p) {
  uint16_t start_line = p->reader->line;
  uint16_t start_col = p->reader->col;
  size_t start_pos = p->reader->cursor;
  advance(p); // consume opening '"'

  size_t body_start = p->reader->cursor;
  while (!at_eof(p) && peek(p) != '"') {
    if (peek(p) == '\\') {
      advance(p);
      if (at_eof(p)) {
        return set_incomplete(p, "unterminated string literal");
      }
    }
    advance(p);
  }
  if (at_eof(p)) {
    return set_incomplete(p, "unterminated string literal");
  }

  size_t raw_len = p->reader->cursor - body_start;
  char *buf = srn_allocate(p->ctx, raw_len + 1, alignof(char));
  size_t out = 0;
  for (size_t i = 0; i < raw_len;) {
    char c = (char)p->reader->buf->bytes[body_start + i++];
    if (c == '\\' && i < raw_len) {
      char e = (char)p->reader->buf->bytes[body_start + i++];
      switch (e) {
      case 'n':
        buf[out++] = '\n';
        break;
      case 't':
        buf[out++] = '\t';
        break;
      case 'r':
        buf[out++] = '\r';
        break;
      case '\\':
        buf[out++] = '\\';
        break;
      case '"':
        buf[out++] = '"';
        break;
      case '0':
        buf[out++] = '\0';
        break;
      default:
        buf[out++] = e;
        break;
      }
    } else {
      buf[out++] = c;
    }
  }
  buf[out] = '\0';
  advance(p); // consume closing '"'

  uint16_t span = (uint16_t)(p->reader->cursor - start_pos);
  srn_syntax_t *s = syntax_make(p->ctx, SString, make_metadata(p, start_line, start_col, span));
  s->as.string = buf;
  return s;
}

static srn_syntax_t *read_keyword(parse_state_t *p) {
  uint16_t start_line = p->reader->line;
  uint16_t start_col = p->reader->col;
  advance(p); // consume ':'

  size_t name_len;
  char *text = read_token(p, &name_len);
  if (name_len == 0) {
    if (at_eof(p)) {
      return set_incomplete(p, "expected keyword name after ':'");
    }
    return set_error(p, "empty keyword");
  }

  uint16_t span = (uint16_t)(name_len + 1); // include leading ':'
  srn_syntax_t *s = syntax_make(p->ctx, SKeyword, make_metadata(p, start_line, start_col, span));
  s->as.keyword = text;
  return s;
}

static srn_syntax_t *read_symbol_or_atom(parse_state_t *p) {
  uint16_t start_line = p->reader->line;
  uint16_t start_col = p->reader->col;
  char first = peek(p);
  bool numeric_start =
      (isdigit((unsigned char)first) != 0) ||
      ((first == '+' || first == '-') && (isdigit((unsigned char)peek_at(p, 1)) != 0));

  size_t token_len;
  char *text = read_token(p, &token_len);
  if (token_len == 0) {
    return set_error(p, "expected a form");
  }
  uint16_t span = (uint16_t)token_len;
  srn_metadata_t *md = make_metadata(p, start_line, start_col, span);

  if (numeric_start) {
    srn_syntax_t *s = syntax_make(p->ctx, SNumber, md);
    s->as.number = text;
    return s;
  }

  if (strcmp(text, "nil") == 0) {
    return syntax_make(p->ctx, SNil, md);
  }
  if (strcmp(text, "true") == 0) {
    return syntax_make(p->ctx, STrue, md);
  }
  if (strcmp(text, "false") == 0) {
    return syntax_make(p->ctx, SFalse, md);
  }

  srn_syntax_t *s = syntax_make(p->ctx, SSymbol, md);
  s->as.symbol = text;
  return s;
}

// Read child forms until the matching closing delimiter is consumed.
// Returns a heap allocated seq_t* on success or nullptr after setting
// the parser status to INCOMPLETE (ran out of bytes) or ERROR (a child
// failed).
static seq_t *read_until(parse_state_t *p, char close, const char *unterm_msg) {
  seq_t collected = seq_empty(p->ctx);
  if (collected.maybe_error != nullptr) {
    (void)set_error(p, "failed to allocate seq");
    return nullptr;
  }

  for (;;) {
    skip_ws_and_comments(p);
    if (at_eof(p)) {
      (void)set_incomplete(p, unterm_msg);
      return nullptr;
    }
    if (peek(p) == close) {
      advance(p);
      break;
    }
    srn_syntax_t *elem = read_form(p);
    if (elem == nullptr) {
      // A child read failed. Translate an inner clean EOF into the
      // surrounding container's INCOMPLETE so the top level rewind
      // kicks in.
      if (p->status == CHAOS_READ_EOF) {
        (void)set_incomplete(p, unterm_msg);
      }
      return nullptr;
    }
    collected = seq_push(p->ctx, &collected, (seq_elem_t)elem);
    if (collected.maybe_error != nullptr) {
      (void)set_error(p, "failed to push to seq");
      return nullptr;
    }
  }

  seq_t *head = ALLOC(p->ctx, seq_t);
  *head = collected;
  return head;
}

static srn_syntax_t *read_list(parse_state_t *p) {
  uint16_t start_line = p->reader->line;
  uint16_t start_col = p->reader->col;
  size_t start_pos = p->reader->cursor;
  advance(p); // consume '('

  seq_t *body = read_until(p, ')', "unterminated list");
  if (body == nullptr) {
    return nullptr;
  }

  uint16_t span = (uint16_t)(p->reader->cursor - start_pos);
  srn_syntax_t *s = syntax_make(p->ctx, SList, make_metadata(p, start_line, start_col, span));
  s->as.list = body;
  return s;
}

static srn_syntax_t *read_vector(parse_state_t *p) {
  uint16_t start_line = p->reader->line;
  uint16_t start_col = p->reader->col;
  size_t start_pos = p->reader->cursor;
  advance(p); // consume '['

  seq_t *body = read_until(p, ']', "unterminated vector");
  if (body == nullptr) {
    return nullptr;
  }

  uint16_t span = (uint16_t)(p->reader->cursor - start_pos);
  srn_syntax_t *s = syntax_make(p->ctx, SSeq, make_metadata(p, start_line, start_col, span));
  s->as.seq = body;
  return s;
}

static srn_syntax_t *read_map(parse_state_t *p) {
  uint16_t start_line = p->reader->line;
  uint16_t start_col = p->reader->col;
  size_t start_pos = p->reader->cursor;
  advance(p); // consume '{'

  seq_t *body = read_until(p, '}', "unterminated map");
  if (body == nullptr) {
    return nullptr;
  }
  if (body->len % 2 != 0) {
    return set_error(p, "map literal must have an even number of forms");
  }

  uint16_t span = (uint16_t)(p->reader->cursor - start_pos);
  srn_syntax_t *s = syntax_make(p->ctx, SMap, make_metadata(p, start_line, start_col, span));
  s->as.map = body;
  return s;
}

static srn_syntax_t *read_quote(parse_state_t *p) {
  uint16_t start_line = p->reader->line;
  uint16_t start_col = p->reader->col;
  size_t start_pos = p->reader->cursor;
  advance(p); // consume '\''

  srn_syntax_t *q = read_form(p);
  if (q == nullptr) {
    if (p->status == CHAOS_READ_EOF) {
      return set_incomplete(p, "expected a form after '");
    }
    return nullptr;
  }

  uint16_t span = (uint16_t)(p->reader->cursor - start_pos);
  srn_syntax_t *s = syntax_make(p->ctx, SQuote, make_metadata(p, start_line, start_col, span));
  s->as.quote = q;
  return s;
}

static srn_syntax_t *read_form(parse_state_t *p) {
  skip_ws_and_comments(p);
  if (at_eof(p)) {
    p->status = CHAOS_READ_EOF;
    p->error_line = p->reader->line;
    p->error_col = p->reader->col;
    return nullptr;
  }
  char c = peek(p);
  switch (c) {
  case '(':
    return read_list(p);
  case ')':
    return set_error(p, "unexpected ')'");
  case '[':
    return read_vector(p);
  case ']':
    return set_error(p, "unexpected ']'");
  case '{':
    return read_map(p);
  case '}':
    return set_error(p, "unexpected '}'");
  case '"':
    return read_string(p);
  case ':':
    return read_keyword(p);
  case '\'':
    return read_quote(p);
  default:
    return read_symbol_or_atom(p);
  }
}

// ---------------------------------------------------------------------------
// Per form driver (internal)
// ---------------------------------------------------------------------------

typedef struct one_form_result_t {
  srn_syntax_t *node;
  chaos_read_status_t status;
  const char *error_msg;
  uint16_t error_line;
  uint16_t error_col;
} one_form_result_t;

// Read a single form from `r->buf` starting at `r->cursor`. The
// parser walks `r` directly; cursor / line / col are updated as it
// goes, regardless of outcome.
//
// Pins the buffer's storage for the duration of the read so concurrent
// srn_src_append / srn_src_reload cannot move or free `buf->bytes`.
static one_form_result_t read_one_form(srn_context_t *ctx, chaos_reader_t *r) {
  parse_state_t p = {
      .ctx = ctx,
      .reader = r,
      .status = CHAOS_READ_OK,
      .error_msg = nullptr,
      .error_line = 0,
      .error_col = 0,
  };

  srn_spinlock_lock(&r->buf->lock);
  srn_syntax_t *node = read_form(&p);
  srn_spinlock_unlock(&r->buf->lock);

  return (one_form_result_t){
      .node = node,
      .status = p.status,
      .error_msg = p.error_msg,
      .error_line = p.error_line,
      .error_col = p.error_col,
  };
}

// ---------------------------------------------------------------------------
// Multi form driver (internal)
// ---------------------------------------------------------------------------

// Run `read_one_form` in a loop until the buffer is exhausted or a
// non OK status is hit, materializing the collected forms into a
// freshly allocated array on `result`.
//
// Clean EOF after one or more successful reads is folded into
// CHAOS_READ_OK so callers see "we parsed all the forms in scope" as
// the success state. INCOMPLETE and ERROR are surfaced as is, with
// every form parsed before the failure preserved on `result->nodes`.
static void read_all_forms(srn_context_t *ctx, chaos_reader_t *reader,
                           chaos_read_result_t *result) {
  seq_t collected = seq_empty(ctx);
  chaos_read_status_t status = CHAOS_READ_OK;
  const char *error_msg = nullptr;
  uint16_t error_line = 0;
  uint16_t error_col = 0;

  for (;;) {
    one_form_result_t one = read_one_form(ctx, reader);
    if (one.status == CHAOS_READ_OK) {
      collected = seq_push(ctx, &collected, (seq_elem_t)one.node);
      continue;
    }
    if (one.status == CHAOS_READ_EOF) {
      // Reached the end with no pending form. Treat as success.
      break;
    }
    // INCOMPLETE or ERROR.
    status = one.status;
    error_msg = one.error_msg;
    error_line = one.error_line;
    error_col = one.error_col;
    break;
  }

  size_t count = collected.len;
  srn_syntax_t **nodes = nullptr;
  if (count > 0) {
    nodes = ALLOCN(ctx, srn_syntax_t *, count);
    for (size_t i = 0; i < count; i++) {
      seq_lookup_result_t lr = seq_get(ctx, &collected, i);
      nodes[i] = (srn_syntax_t *)lr.data;
    }
  }

  result->nodes = nodes;
  result->count = count;
  result->status = status;
  result->error_msg = error_msg;
  result->error_line = error_line;
  result->error_col = error_col;
}

// ---------------------------------------------------------------------------
// Public entry points
// ---------------------------------------------------------------------------

// Build a result holding only a status / message. Used for early
// returns from chaos_read / chaos_read_string before any parsing
// happens (namespace not found, buffer not loaded, etc.).
static chaos_read_result_t *make_early_error(srn_context_t *ctx, const char *msg) {
  chaos_read_result_t *r = ALLOC(ctx, chaos_read_result_t);
  r->nodes = nullptr;
  r->count = 0;
  r->status = CHAOS_READ_ERROR;
  r->error_msg = msg;
  r->error_line = 0;
  r->error_col = 0;
  return r;
}

chaos_read_result_t *chaos_read(srn_context_t *ctx, const char *ns_name) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(ns_name);

  srn_namespace_t *ns = srn_context_find_namespace(ctx, ns_name);
  if (ns == nullptr) {
    return make_early_error(ctx, "namespace not found");
  }

  // TODO: drive ns -> path lookup through the source manager so the
  // file is loaded automatically here. For now the buffer must have
  // been loaded externally.
  srn_src_buffer_t *buf = srn_src_for_ns(&ctx->engine->src_mgr, ns);
  if (buf == nullptr) {
    return make_early_error(ctx, "no source buffer loaded for namespace");
  }

  chaos_reader_t reader;
  chaos_reader_init(&reader, buf);

  chaos_read_result_t *result = ALLOC(ctx, chaos_read_result_t);
  read_all_forms(ctx, &reader, result);
  return result;
}

chaos_read_result_t *chaos_read_string(srn_context_t *ctx, const char *ns_name, const char *src) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(ns_name);
  PANIC_IF_NULL(src);

  srn_namespace_t *ns = srn_context_find_namespace(ctx, ns_name);
  if (ns == nullptr) {
    return make_early_error(ctx, "namespace not found");
  }

  srn_src_buffer_t *buf = srn_src_get_or_open_repl(&ctx->engine->src_mgr, ns);
  if (buf == nullptr) {
    return make_early_error(ctx, "could not create source buffer");
  }

  // Atomically snapshot the buffer's current length and append the
  // input, so the reader starts exactly where this chunk landed.
  size_t start = 0;
  size_t srclen = strlen(src);
  int rc = srn_src_append_at(buf, src, srclen, &start);
  if (rc != SRN_SRC_OK) {
    return make_early_error(ctx, "buffer append failed");
  }

  // Line and column are reset per call. Diagnostics on chaos_read_string
  // report positions relative to the start of `src`, not the buffer's
  // accumulated history.
  chaos_reader_t reader = {
      .buf = buf,
      .cursor = start,
      .line = 1,
      .col = 1,
  };

  chaos_read_result_t *result = ALLOC(ctx, chaos_read_result_t);
  read_all_forms(ctx, &reader, result);
  return result;
}
