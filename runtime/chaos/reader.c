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

#include <stdlib.h>

#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/keywords.h"
#include "serene/rt/maps.h"
#include "serene/rt/namespaces.h"
#include "serene/rt/pairs.h"
#include "serene/rt/seqs.h"
#include "serene/rt/sets.h"
#include "serene/rt/strings.h"
#include "serene/rt/symbols.h"
#include "serene/utils.h"

#include <ctype.h>
#include <errno.h>
#include <string.h>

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
         c == '}' || c == '"' || c == ';';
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

static srn_value_t *set_error(chaos_reader_t *r, const char *msg) {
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
// Metadata helpers
//
// We allocate the metadata + src_location once at the start of a form. For
// compound forms (lists, vectors, maps, sets) the same metadata pointer is
// threaded through every intermediate value, and we patch `loc->len` after
// the closing delimiter is consumed so the final span is correct.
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
// Number parsing
// ---------------------------------------------------------------------------

static srn_value_t *parse_number(chaos_reader_t *r, const char *text, srn_metadata_t *md) {
  bool is_float = false;
  for (size_t i = 0; text[i] != '\0'; i++) {
    if (text[i] == '.' || text[i] == 'e' || text[i] == 'E') {
      is_float = true;
      break;
    }
  }

  char *end;
  errno = 0;
  if (is_float) {
    double d = strtod(text, &end);
    if (*end != '\0' || errno != 0) {
      return nullptr;
    }
    return srn_value_make(r->ctx, VF64, md, &d);
  }

  long long n = strtoll(text, &end, 10);
  if (*end != '\0' || errno != 0) {
    return nullptr;
  }
  int64_t v = (int64_t)n;
  return srn_value_make(r->ctx, VI64, md, &v);
}

// ---------------------------------------------------------------------------
// Form readers (forward decl)
// ---------------------------------------------------------------------------

static srn_value_t *read_form(chaos_reader_t *r);

// ---------------------------------------------------------------------------
// String
// ---------------------------------------------------------------------------

static srn_value_t *read_string(chaos_reader_t *r) {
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
  // Decoded length is at most raw_len; allocate the upper bound.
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
  srn_metadata_t *md = make_metadata(r, start_line, start_col, span);
  return srn_string_make(r->ctx, md, buf);
}

// ---------------------------------------------------------------------------
// Keyword
// ---------------------------------------------------------------------------

static srn_value_t *read_keyword(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  advance(r); // consume ':'

  size_t name_len;
  char *text = read_token(r, &name_len);
  if (name_len == 0) {
    return set_error(r, "empty keyword");
  }

  // Slashes are part of the keyword's name; we don't split on them.
  uint16_t span = (uint16_t)(name_len + 1); // include the leading ':'
  srn_metadata_t *md = make_metadata(r, start_line, start_col, span);
  return srn_keyword_make(r->ctx, md, text);
}

// ---------------------------------------------------------------------------
// Symbol or atom (nil / true / false / number / symbol)
// ---------------------------------------------------------------------------

static srn_value_t *read_symbol_or_atom(chaos_reader_t *r) {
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
    srn_value_t *num = parse_number(r, text, md);
    if (num == nullptr) {
      return set_error(r, "invalid number literal");
    }
    return num;
  }

  if (strcmp(text, "nil") == 0) {
    return &nil_v;
  }
  if (strcmp(text, "true") == 0) {
    return &true_v;
  }
  if (strcmp(text, "false") == 0) {
    return &false_v;
  }

  // Namespaced symbols (foo/bar) stay as a single interned symbol named
  // "foo/bar" in the reader's current namespace. Splitting + ns resolution is
  // an eval concern.
  srn_value_t *name_v = srn_string_make(r->ctx, md, text);
  if (IS_A(name_v, VError)) {
    return name_v;
  }
  return srn_symbol_intern(r->ctx, md, r->ns, AS_STRING(name_v));
}

// ---------------------------------------------------------------------------
// List  (a b c)  →  nil-terminated cons chain
// ---------------------------------------------------------------------------

static srn_value_t *read_list(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume '('

  srn_metadata_t *md = make_metadata(r, start_line, start_col, 0);

  size_t cap = 8;
  size_t count = 0;
  srn_value_t **items = srn_allocate(r->ctx, cap * sizeof(srn_value_t *), alignof(srn_value_t *));

  for (;;) {
    skip_ws_and_comments(r);
    if (at_eof(r)) {
      return set_error(r, "unterminated list");
    }
    if (peek(r) == ')') {
      advance(r);
      break;
    }
    srn_value_t *elem = read_form(r);
    if (elem == nullptr) {
      return nullptr;
    }
    if (count == cap) {
      size_t new_cap = cap * 2;
      srn_value_t **bigger =
          srn_allocate(r->ctx, new_cap * sizeof(srn_value_t *), alignof(srn_value_t *));
      memcpy(bigger, items, count * sizeof(srn_value_t *));
      items = bigger;
      cap = new_cap;
    }
    items[count++] = elem;
  }

  // Fold right-to-left into a nil-terminated cons chain.
  srn_value_t *acc = &nil_v;
  for (size_t i = count; i-- > 0;) {
    acc = srn_pair_make(r->ctx, md, items[i], acc);
  }

  md->loc->len = (uint16_t)(r->pos - start_pos);
  return acc;
}

// ---------------------------------------------------------------------------
// Vector  [a b c]  →  srn_seq
// ---------------------------------------------------------------------------

static srn_value_t *read_vector(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume '['

  srn_metadata_t *md = make_metadata(r, start_line, start_col, 0);
  srn_value_t *vec = srn_seq_empty(r->ctx, md);
  if (IS_A(vec, VError)) {
    return vec;
  }

  for (;;) {
    skip_ws_and_comments(r);
    if (at_eof(r)) {
      return set_error(r, "unterminated vector");
    }
    if (peek(r) == ']') {
      advance(r);
      break;
    }
    srn_value_t *elem = read_form(r);
    if (elem == nullptr) {
      return nullptr;
    }
    vec = srn_seq_conj(r->ctx, md, vec, elem);
    if (IS_A(vec, VError)) {
      return vec;
    }
  }

  md->loc->len = (uint16_t)(r->pos - start_pos);
  return vec;
}

// ---------------------------------------------------------------------------
// Map  {k v k v}  →  srn_map
// ---------------------------------------------------------------------------

static srn_value_t *read_map(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume '{'

  srn_metadata_t *md = make_metadata(r, start_line, start_col, 0);
  srn_value_t *m = srn_map_empty(r->ctx, md);

  for (;;) {
    skip_ws_and_comments(r);
    if (at_eof(r)) {
      return set_error(r, "unterminated map");
    }
    if (peek(r) == '}') {
      advance(r);
      break;
    }

    srn_value_t *key = read_form(r);
    if (key == nullptr) {
      return nullptr;
    }

    skip_ws_and_comments(r);
    if (at_eof(r) || peek(r) == '}') {
      return set_error(r, "map literal must have an even number of forms");
    }

    srn_value_t *value = read_form(r);
    if (value == nullptr) {
      return nullptr;
    }

    m = srn_map_assoc(r->ctx, md, m, key, value);
    if (IS_A(m, VError)) {
      return m;
    }
  }

  md->loc->len = (uint16_t)(r->pos - start_pos);
  return m;
}

// ---------------------------------------------------------------------------
// Set  #{a b c}  →  srn_set
//
// Called from the '#' dispatch; the '#' has already been consumed and the
// caller passes the position of the '#' so the span starts there.
// ---------------------------------------------------------------------------

static srn_value_t *read_set_body(chaos_reader_t *r, uint16_t start_line, uint16_t start_col,
                                  size_t start_pos) {
  advance(r); // consume '{'

  srn_metadata_t *md = make_metadata(r, start_line, start_col, 0);
  srn_value_t *set = srn_set_empty(r->ctx, md);

  for (;;) {
    skip_ws_and_comments(r);
    if (at_eof(r)) {
      return set_error(r, "unterminated set");
    }
    if (peek(r) == '}') {
      advance(r);
      break;
    }
    srn_value_t *elem = read_form(r);
    if (elem == nullptr) {
      return nullptr;
    }
    set = srn_set_conj(r->ctx, md, set, elem);
    if (IS_A(set, VError)) {
      return set;
    }
  }

  md->loc->len = (uint16_t)(r->pos - start_pos);
  return set;
}

static srn_value_t *read_dispatch(chaos_reader_t *r) {
  uint16_t start_line = r->line;
  uint16_t start_col = r->col;
  size_t start_pos = r->pos;
  advance(r); // consume '#'
  if (at_eof(r)) {
    return set_error(r, "unexpected EOF after '#'");
  }
  if (peek(r) == '{') {
    return read_set_body(r, start_line, start_col, start_pos);
  }
  return set_error(r, "unsupported dispatch macro");
}

// ---------------------------------------------------------------------------
// Top-level dispatch
// ---------------------------------------------------------------------------

static srn_value_t *read_form(chaos_reader_t *r) {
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
  case '#':
    return read_dispatch(r);
  default:
    return read_symbol_or_atom(r);
  }
}

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------

void chaos_reader_init(chaos_reader_t *r, srn_context_t *ctx, srn_namespace_t *ns,
                       uint16_t buffer_id, const char *src, size_t len) {
  r->src = src;
  r->len = len;
  r->pos = 0;
  r->line = 1;
  r->col = 1;
  r->buffer_id = buffer_id;
  r->ctx = ctx;
  r->ns = ns;
  r->status = CHAOS_READ_OK;
  r->error_msg = nullptr;
  r->error_line = 0;
  r->error_col = 0;
}

srn_value_t *chaos_read(chaos_reader_t *r) {
  PANIC_IF_NULL(r);
  r->status = CHAOS_READ_OK;
  r->error_msg = nullptr;
  return read_form(r);
}
