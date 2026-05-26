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

#include <ctype.h>
#include <stdlib.h>
#include <string.h>

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/impl/seq.h"
#include "serene/utils.h"

// ---------------------------------------------------------------------------
// Cursor helpers
// ---------------------------------------------------------------------------

static inline bool at_eof(const chaos_reader_t *r) { return r->pos >= r->len; }

static inline char peek(const chaos_reader_t *r) { return at_eof(r) ? '\0' : r->src[r->pos]; }

static inline char peek_at(const chaos_reader_t *r, size_t off) {
  size_t p = r->pos + off;
  return p >= r->len ? '\0' : r->src[p];
}

static inline char advance(chaos_reader_t *r) {
  if (at_eof(r)) {
    return '\0';
  }
  char c = r->src[r->pos++];
  if (c == '\n') {
    r->line += 1;
    r->col = 1;
  } else {
    r->col += 1;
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

static void skip_ws_and_comments(chaos_reader_t *r) {
  for (;;) {
    char c = peek(r);
    if (is_ws(c)) {
      advance(r);
    } else if (c == ';') {
      while (!at_eof(r) && peek(r) != '\n') {
        advance(r);
      }
    } else {
      break;
    }
  }
}

// ---------------------------------------------------------------------------
// Allocation helpers
// ---------------------------------------------------------------------------

static srn_metadata_t *make_metadata(chaos_reader_t *r, uint16_t line, uint16_t col, uint16_t len) {
  srn_src_location_t *loc = ALLOC(r->ctx, srn_src_location_t);
  loc->buffer_id = r->buffer_id;
  loc->line = line;
  loc->col = col;
  loc->len = len;
  srn_metadata_t *md = ALLOC(r->ctx, srn_metadata_t);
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

static srn_syntax_t *set_error(chaos_reader_t *r, const char *msg) {
  r->status = CHAOS_READ_ERROR;
  size_t len = strlen(msg);
  char *copy = srn_allocate(r->ctx, len + 1, alignof(char));
  memcpy(copy, msg, len + 1);
  r->error_msg = copy;
  r->error_line = r->line;
  r->error_col = r->col;
  return nullptr;
}

// ---------------------------------------------------------------------------
// Token reader
// ---------------------------------------------------------------------------

// Consume characters into a fresh, null-terminated, context-allocated buffer
// up to the next terminator. The cursor advances past the token.
static char *read_token(chaos_reader_t *r, size_t *out_len) {
  size_t start = r->pos;
  while (!at_eof(r) && !is_terminator(peek(r))) {
    advance(r);
  }
  size_t len = r->pos - start;
  char *buf = srn_allocate(r->ctx, len + 1, alignof(char));
  memcpy(buf, r->src + start, len);
  buf[len] = '\0';
  if (out_len != nullptr) {
    *out_len = len;
  }
  return buf;
}

// ---------------------------------------------------------------------------
// Form readers
// ---------------------------------------------------------------------------

static srn_syntax_t *read_form(chaos_reader_t *r);

static srn_syntax_t *read_string(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume opening '"'

  size_t body_start = r->pos;
  while (!at_eof(r) && peek(r) != '"') {
    if (peek(r) == '\\') {
      advance(r);
      if (at_eof(r)) {
        return set_error(r, "unterminated string literal");
      }
    }
    advance(r);
  }
  if (at_eof(r)) {
    return set_error(r, "unterminated string literal");
  }

  size_t raw_len = r->pos - body_start;
  char *buf = srn_allocate(r->ctx, raw_len + 1, alignof(char));
  size_t out = 0;
  for (size_t i = 0; i < raw_len;) {
    char c = r->src[body_start + i++];
    if (c == '\\' && i < raw_len) {
      char e = r->src[body_start + i++];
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
  advance(r); // consume closing '"'

  uint16_t span = (uint16_t)(r->pos - start_pos);
  srn_syntax_t *s = syntax_make(r->ctx, SString, make_metadata(r, start_line, start_col, span));
  s->as.string = buf;
  return s;
}

static srn_syntax_t *read_keyword(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  advance(r); // consume ':'

  size_t name_len;
  char *text = read_token(r, &name_len);
  if (name_len == 0) {
    return set_error(r, "empty keyword");
  }

  uint16_t span = (uint16_t)(name_len + 1); // include leading ':'
  srn_syntax_t *s = syntax_make(r->ctx, SKeyword, make_metadata(r, start_line, start_col, span));
  s->as.keyword = text;
  return s;
}

static srn_syntax_t *read_symbol_or_atom(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  char first = peek(r);
  bool numeric_start =
      (isdigit((unsigned char)first) != 0) ||
      ((first == '+' || first == '-') && (isdigit((unsigned char)peek_at(r, 1)) != 0));

  size_t token_len;
  char *text = read_token(r, &token_len);
  if (token_len == 0) {
    return set_error(r, "expected a form");
  }
  uint16_t span = (uint16_t)token_len;
  srn_metadata_t *md = make_metadata(r, start_line, start_col, span);

  if (numeric_start) {
    srn_syntax_t *s = syntax_make(r->ctx, SNumber, md);
    s->as.number = text;
    return s;
  }

  if (strcmp(text, "nil") == 0) {
    return syntax_make(r->ctx, SNil, md);
  }
  if (strcmp(text, "true") == 0) {
    return syntax_make(r->ctx, STrue, md);
  }
  if (strcmp(text, "false") == 0) {
    return syntax_make(r->ctx, SFalse, md);
  }

  srn_syntax_t *s = syntax_make(r->ctx, SSymbol, md);
  s->as.symbol = text;
  return s;
}

// Read forms until the matching closing delimiter is consumed, returning a
// heap-allocated seq_t* holding the child syntax nodes. Returns nullptr on
// an unterminated form or a propagated error from a child read; in that
// case the reader's status/error fields have been set by set_error or by
// the failing inner read.
static seq_t *read_until(chaos_reader_t *r, char close, const char *unterm_msg) {
  seq_t collected = seq_empty(r->ctx);
  if (collected.maybe_error != nullptr) {
    (void)set_error(r, "could not allocate empty seq");
    return nullptr;
  }

  for (;;) {
    skip_ws_and_comments(r);
    if (at_eof(r)) {
      (void)set_error(r, unterm_msg);
      return nullptr;
    }
    if (peek(r) == close) {
      advance(r);
      break;
    }
    srn_syntax_t *elem = read_form(r);
    if (elem == nullptr) {
      return nullptr;
    }
    collected = seq_push(r->ctx, &collected, (seq_elem_t)elem);
    if (collected.maybe_error != nullptr) {
      (void)set_error(r, "seq push failed");
      return nullptr;
    }
  }

  seq_t *head = ALLOC(r->ctx, seq_t);
  *head = collected;
  return head;
}

static srn_syntax_t *read_list(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume '('

  seq_t *body = read_until(r, ')', "unterminated list");
  if (body == nullptr) {
    return nullptr;
  }

  uint16_t span = (uint16_t)(r->pos - start_pos);
  srn_syntax_t *s = syntax_make(r->ctx, SList, make_metadata(r, start_line, start_col, span));
  s->as.list = body;
  return s;
}

static srn_syntax_t *read_vector(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume '['

  seq_t *body = read_until(r, ']', "unterminated vector");
  if (body == nullptr) {
    return nullptr;
  }

  uint16_t span = (uint16_t)(r->pos - start_pos);
  srn_syntax_t *s = syntax_make(r->ctx, SSeq, make_metadata(r, start_line, start_col, span));
  s->as.seq = body;
  return s;
}

static srn_syntax_t *read_map(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume '{'

  seq_t *body = read_until(r, '}', "unterminated map");
  if (body == nullptr) {
    return nullptr;
  }
  if (body->len % 2 != 0) {
    return set_error(r, "map literal must have an even number of forms");
  }

  uint16_t span = (uint16_t)(r->pos - start_pos);
  srn_syntax_t *s = syntax_make(r->ctx, SMap, make_metadata(r, start_line, start_col, span));
  s->as.map = body;
  return s;
}

static srn_syntax_t *read_quote(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume '\''

  srn_syntax_t *q = read_form(r);
  if (q == nullptr) {
    if (r->status == CHAOS_READ_EOF) {
      return set_error(r, "unexpected EOF after '");
    }
    return nullptr;
  }

  uint16_t span = (uint16_t)(r->pos - start_pos);
  srn_syntax_t *s = syntax_make(r->ctx, SQuote, make_metadata(r, start_line, start_col, span));
  s->as.quote = q;
  return s;
}

static srn_syntax_t *read_form(chaos_reader_t *r) {
  skip_ws_and_comments(r);
  if (at_eof(r)) {
    r->status = CHAOS_READ_EOF;
    return nullptr;
  }
  char c = peek(r);
  switch (c) {
  case '(':
    return read_list(r);
  case ')':
    return set_error(r, "unexpected ')'");
  case '[':
    return read_vector(r);
  case ']':
    return set_error(r, "unexpected ']'");
  case '{':
    return read_map(r);
  case '}':
    return set_error(r, "unexpected '}'");
  case '"':
    return read_string(r);
  case ':':
    return read_keyword(r);
  case '\'':
    return read_quote(r);
  default:
    return read_symbol_or_atom(r);
  }
}

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------

void chaos_reader_init(chaos_reader_t *r, srn_context_t *ctx, uint16_t buffer_id, const char *src,
                       size_t len) {
  r->src = src;
  r->len = len;
  r->pos = 0;
  r->line = 1;
  r->col = 1;
  r->buffer_id = buffer_id;
  r->ctx = ctx;
  r->status = CHAOS_READ_OK;
  r->error_msg = nullptr;
  r->error_line = 0;
  r->error_col = 0;
}

srn_syntax_t *chaos_read(chaos_reader_t *r) {
  PANIC_IF_NULL(r);
  r->status = CHAOS_READ_OK;
  r->error_msg = nullptr;
  return read_form(r);
}
