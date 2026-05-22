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

#pragma once

#include <serene/rt/core.h>
#include <serene/rt/keywords.h>
#include <serene/rt/maps.h>
#include <serene/rt/namespaces.h>
#include <serene/rt/pairs.h>
#include <serene/rt/seqs.h>
#include <serene/rt/sets.h>
#include <serene/rt/strings.h>
#include <serene/rt/symbols.h>

#include "base.h"
#include "chaos/reader.h"

#include <string.h>

#define READER_TESTS(X)                                                      \
  X("reader::nil_true_false", test_reader_nil_true_false),                   \
      X("reader::integers", test_reader_integers),                           \
      X("reader::doubles", test_reader_doubles),                             \
      X("reader::strings", test_reader_strings),                             \
      X("reader::string_escapes", test_reader_string_escapes),               \
      X("reader::symbols", test_reader_symbols),                             \
      X("reader::keywords", test_reader_keywords),                           \
      X("reader::list_empty", test_reader_list_empty),                       \
      X("reader::list_items", test_reader_list_items),                       \
      X("reader::list_nested", test_reader_list_nested),                     \
      X("reader::vector_empty", test_reader_vector_empty),                   \
      X("reader::vector_items", test_reader_vector_items),                   \
      X("reader::map_empty", test_reader_map_empty),                         \
      X("reader::map_items", test_reader_map_items),                         \
      X("reader::set_empty", test_reader_set_empty),                         \
      X("reader::set_items", test_reader_set_items),                         \
      X("reader::comments_skipped", test_reader_comments_skipped),           \
      X("reader::commas_are_ws", test_reader_commas_are_ws),                 \
      X("reader::eof", test_reader_eof),                                     \
      X("reader::multi_form", test_reader_multi_form),                       \
      X("reader::err_unterminated_string",                                   \
        test_reader_err_unterminated_string),                                \
      X("reader::err_unterminated_list", test_reader_err_unterminated_list), \
      X("reader::err_map_odd_count", test_reader_err_map_odd_count),         \
      X("reader::err_unexpected_close", test_reader_err_unexpected_close)

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

#define MAKE_READER_ENV(ctx_var, ns_var, r_var, src_str)                       \
  srn_value_t *ns_var##_name =                                                 \
      srn_string_make(ctx_var, &absurd_metadata, "tests.reader");              \
  srn_value_t *ns_var##_v =                                                    \
      srn_namespace_make(ctx_var, &absurd_metadata, AS_STRING(ns_var##_name)); \
  TEST_ASSERT(IS_A(ns_var##_v, VNamespace));                                   \
  srn_namespace_t *ns_var = AS_NS(ns_var##_v);                                 \
  chaos_reader_t r_var;                                                        \
  const char *r_var##_src = (src_str);                                         \
  chaos_reader_init(&r_var, ctx_var, ns_var, 0, r_var##_src,                   \
                    strlen(r_var##_src))

static srn_value_t *read_one(chaos_reader_t *r) {
  srn_value_t *v = chaos_read(r);
  TEST_ASSERT(r->status == CHAOS_READ_OK);
  TEST_ASSERT(v != nullptr);
  return v;
}

// ---------------------------------------------------------------------------
// Atoms
// ---------------------------------------------------------------------------

static void test_reader_nil_true_false() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "nil true false");

  srn_value_t *v1 = read_one(&r);
  TEST_CHECK(IS_NIL(v1));

  srn_value_t *v2 = read_one(&r);
  TEST_CHECK(IS_TRUE(v2));

  srn_value_t *v3 = read_one(&r);
  TEST_CHECK(IS_FALSE(v3));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_integers() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "0 42 -7 +13 9223372036854775807");

  srn_value_t *v;
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VI64) && AS_I64(v) == 0);
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VI64) && AS_I64(v) == 42);
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VI64) && AS_I64(v) == -7);
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VI64) && AS_I64(v) == 13);
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VI64) && AS_I64(v) == INT64_MAX);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_doubles() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "1.5 -0.25 1e3 2.5e-2");

  srn_value_t *v;
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VF64) && AS_F64(v) == 1.5);
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VF64) && AS_F64(v) == -0.25);
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VF64) && AS_F64(v) == 1000.0);
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VF64) && AS_F64(v) == 0.025);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_strings() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "\"hello\" \"\"");

  srn_value_t *v1 = read_one(&r);
  TEST_CHECK(IS_A(v1, VString));
  TEST_CHECK(AS_STRING(v1)->len == 5);
  TEST_CHECK(memcmp(AS_STRING(v1)->buffer, "hello", 5) == 0);

  srn_value_t *v2 = read_one(&r);
  TEST_CHECK(IS_A(v2, VString));
  TEST_CHECK(AS_STRING(v2)->len == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_string_escapes() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "\"a\\nb\\tc\\\"d\\\\e\"");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VString));
  TEST_CHECK(AS_STRING(v)->len == 9);
  TEST_CHECK(memcmp(AS_STRING(v)->buffer, "a\nb\tc\"d\\e", 9) == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_symbols() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "foo bar foo foo/bar");

  srn_value_t *foo1 = read_one(&r);
  TEST_CHECK(IS_A(foo1, VSymbol));
  TEST_CHECK(
      srn_string_eq(AS_SYMBOL(foo1)->name,
                    AS_STRING(srn_string_make(ctx, &absurd_metadata, "foo"))));

  srn_value_t *bar = read_one(&r);
  TEST_CHECK(IS_A(bar, VSymbol));
  TEST_CHECK(AS_SYMBOL(bar) != AS_SYMBOL(foo1));

  // Same name in same ns must intern to the same pointer.
  srn_value_t *foo2 = read_one(&r);
  TEST_CHECK(AS_SYMBOL(foo2) == AS_SYMBOL(foo1));

  // Namespaced symbol stays as a single interned symbol named "foo/bar".
  srn_value_t *qual = read_one(&r);
  TEST_CHECK(IS_A(qual, VSymbol));
  TEST_CHECK(AS_SYMBOL(qual)->name->len == 7);
  TEST_CHECK(memcmp(AS_SYMBOL(qual)->name->buffer, "foo/bar", 7) == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_keywords() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, ":foo :foo/bar :foo");

  srn_value_t *k1 = read_one(&r);
  TEST_CHECK(IS_A(k1, VKeyword));
  TEST_CHECK(AS_KEYWORD(k1)->name->len == 3);
  TEST_CHECK(memcmp(AS_KEYWORD(k1)->name->buffer, "foo", 3) == 0);

  // Slash is part of the name; no namespace component.
  srn_value_t *k2 = read_one(&r);
  TEST_CHECK(IS_A(k2, VKeyword));
  TEST_CHECK(AS_KEYWORD(k2)->name->len == 7);
  TEST_CHECK(memcmp(AS_KEYWORD(k2)->name->buffer, "foo/bar", 7) == 0);

  // Interning: re-reading :foo returns the same payload pointer.
  srn_value_t *k1b = read_one(&r);
  TEST_CHECK(AS_KEYWORD(k1b) == AS_KEYWORD(k1));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Lists
// ---------------------------------------------------------------------------

static void test_reader_list_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "()");

  srn_value_t *v = read_one(&r);
  // Empty list reads as nil (nil-terminated chain with zero elements).
  TEST_CHECK(IS_NIL(v));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_list_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "(1 2 3)");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VList));

  srn_pair_t *p = AS_PAIR(v);
  TEST_CHECK(IS_A(p->car, VI64) && AS_I64(p->car) == 1);
  TEST_CHECK(IS_A(p->cdr, VList));

  p = AS_PAIR(p->cdr);
  TEST_CHECK(IS_A(p->car, VI64) && AS_I64(p->car) == 2);
  TEST_CHECK(IS_A(p->cdr, VList));

  p = AS_PAIR(p->cdr);
  TEST_CHECK(IS_A(p->car, VI64) && AS_I64(p->car) == 3);
  TEST_CHECK(IS_NIL(p->cdr));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_list_nested() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "(a (b c) d)");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VList));

  srn_pair_t *outer = AS_PAIR(v);
  TEST_CHECK(IS_A(outer->car, VSymbol));

  srn_pair_t *second = AS_PAIR(outer->cdr);
  TEST_CHECK(IS_A(second->car, VList));

  srn_pair_t *inner = AS_PAIR(second->car);
  TEST_CHECK(IS_A(inner->car, VSymbol));
  TEST_CHECK(AS_SYMBOL(inner->car)->name->len == 1);
  TEST_CHECK(AS_SYMBOL(inner->car)->name->buffer[0] == 'b');

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Vector / Map / Set
// ---------------------------------------------------------------------------

static void test_reader_vector_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "[]");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VSeq));
  TEST_CHECK(AS_SEQ(v)->inner.len == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_vector_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "[10 20 30]");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VSeq));
  TEST_CHECK(AS_SEQ(v)->inner.len == 3);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_map_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "{}");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VMap));
  TEST_CHECK(AS_MAP(v)->inner.len == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_map_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "{:a 1 :b 2}");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VMap));
  TEST_CHECK(AS_MAP(v)->inner.len == 2);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_set_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "#{}");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VSet));
  TEST_CHECK(AS_SET(v)->inner.len == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_set_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "#{1 2 3}");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VSet));
  TEST_CHECK(AS_SET(v)->inner.len == 3);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Whitespace / comments
// ---------------------------------------------------------------------------

static void test_reader_comments_skipped() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r,
                  "; first comment\n"
                  "42 ; trailing comment\n"
                  "; another\n"
                  "true");

  srn_value_t *v1 = read_one(&r);
  TEST_CHECK(IS_A(v1, VI64) && AS_I64(v1) == 42);

  srn_value_t *v2 = read_one(&r);
  TEST_CHECK(IS_TRUE(v2));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_commas_are_ws() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "(1, 2, 3)");

  srn_value_t *v = read_one(&r);
  TEST_CHECK(IS_A(v, VList));
  srn_pair_t *p = AS_PAIR(v);
  TEST_CHECK(AS_I64(p->car) == 1);
  p = AS_PAIR(p->cdr);
  TEST_CHECK(AS_I64(p->car) == 2);
  p = AS_PAIR(p->cdr);
  TEST_CHECK(AS_I64(p->car) == 3);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Multi-form / EOF
// ---------------------------------------------------------------------------

static void test_reader_eof() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "   ; only a comment\n   ");

  srn_value_t *v = chaos_read(&r);
  TEST_CHECK(v == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_EOF);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_multi_form() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "1 :two \"three\"");

  srn_value_t *v;
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VI64) && AS_I64(v) == 1);
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VKeyword));
  v = read_one(&r);
  TEST_CHECK(IS_A(v, VString));

  v = chaos_read(&r);
  TEST_CHECK(v == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_EOF);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Errors
// ---------------------------------------------------------------------------

static void test_reader_err_unterminated_string() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "\"oops");

  srn_value_t *v = chaos_read(&r);
  TEST_CHECK(v == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_ERROR);
  TEST_CHECK(r.error_msg != nullptr);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_unterminated_list() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "(1 2 3");

  srn_value_t *v = chaos_read(&r);
  TEST_CHECK(v == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_ERROR);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_map_odd_count() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, "{:a 1 :b}");

  srn_value_t *v = chaos_read(&r);
  TEST_CHECK(v == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_ERROR);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_unexpected_close() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER_ENV(ctx, ns, r, ")");

  srn_value_t *v = chaos_read(&r);
  TEST_CHECK(v == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_ERROR);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}
