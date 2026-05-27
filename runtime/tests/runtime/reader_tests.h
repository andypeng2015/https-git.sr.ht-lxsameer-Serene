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

#include <stdint.h>
#include <string.h>

#include <serene/rt/core.h>
#include <serene/rt/errors.h>
#include <serene/rt/impl/seq.h>
#include <serene/rt/src_manager.h>

#include "base.h"
#include "chaos/reader.h"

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
      X("reader::quote_atom", test_reader_quote_atom),                       \
      X("reader::quote_list", test_reader_quote_list),                       \
      X("reader::comments_skipped", test_reader_comments_skipped),           \
      X("reader::commas_are_ws", test_reader_commas_are_ws),                 \
      X("reader::eof", test_reader_eof),                                     \
      X("reader::multi_form", test_reader_multi_form),                       \
      X("reader::incomplete_list_then_complete",                             \
        test_reader_incomplete_list_then_complete),                          \
      X("reader::err_unterminated_string",                                   \
        test_reader_err_unterminated_string),                                \
      X("reader::err_unterminated_list", test_reader_err_unterminated_list), \
      X("reader::err_map_odd_count", test_reader_err_map_odd_count),         \
      X("reader::err_unexpected_close", test_reader_err_unexpected_close)

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

// The source manager only uses the namespace pointer for identity, the
// reader never dereferences it. Tests pass a sentinel value.
#define READER_TEST_NS ((srn_namespace_t *)(uintptr_t)0xABCDu)

#define MAKE_READER(ctx_var, mgr_var, buf_var, src_str)                    \
  srn_src_manager_t mgr_var;                                               \
  srn_src_manager_init(&mgr_var, (ctx_var)->engine);                       \
  srn_src_buffer_t *buf_var = srn_src_open_repl(&mgr_var, READER_TEST_NS); \
  TEST_ASSERT(buf_var != nullptr);                                         \
  TEST_ASSERT(srn_src_append(buf_var, (src_str), strlen(src_str)) ==       \
              SRN_SRC_OK)

#define SHUTDOWN_READER(mgr_var) srn_src_manager_shutdown(&mgr_var)

static srn_syntax_t *read_one(srn_context_t *ctx, srn_src_buffer_t *buf) {
  chaos_read_result_t r = chaos_read(ctx, buf);
  TEST_ASSERT(r.status == CHAOS_READ_OK);
  TEST_ASSERT(r.node != nullptr);
  return r.node;
}

static srn_syntax_t *seq_at(srn_context_t *ctx, const seq_t *s, size_t n) {
  seq_lookup_result_t r = seq_get(ctx, s, n);
  TEST_ASSERT(r.maybe_error == nullptr);
  return (srn_syntax_t *)r.data;
}

// ---------------------------------------------------------------------------
// Atoms
// ---------------------------------------------------------------------------

static void test_reader_nil_true_false() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "nil true false");

  TEST_CHECK(read_one(ctx, buf)->type == SNil);
  TEST_CHECK(read_one(ctx, buf)->type == STrue);
  TEST_CHECK(read_one(ctx, buf)->type == SFalse);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_integers() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "0 42 -7 +13 9223372036854775807");

  srn_syntax_t *s;
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "0") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "42") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "-7") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "+13") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber &&
             strcmp(s->as.number, "9223372036854775807") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_doubles() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "1.5 -0.25 1e3 2.5e-2");

  srn_syntax_t *s;
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "1.5") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "-0.25") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "1e3") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "2.5e-2") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_strings() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "\"hello\" \"\"");

  srn_syntax_t *s1 = read_one(ctx, buf);
  TEST_CHECK(s1->type == SString);
  TEST_CHECK(strcmp(s1->as.string, "hello") == 0);

  srn_syntax_t *s2 = read_one(ctx, buf);
  TEST_CHECK(s2->type == SString);
  TEST_CHECK(strcmp(s2->as.string, "") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_string_escapes() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "\"a\\nb\\tc\\\"d\\\\e\"");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SString);
  TEST_CHECK(strcmp(s->as.string, "a\nb\tc\"d\\e") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_symbols() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "foo bar foo/bar");

  srn_syntax_t *s;
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SSymbol && strcmp(s->as.symbol, "foo") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SSymbol && strcmp(s->as.symbol, "bar") == 0);
  // Slashes are part of the name. The reader does not split them.
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SSymbol && strcmp(s->as.symbol, "foo/bar") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_keywords() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, ":foo :foo/bar");

  srn_syntax_t *s;
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SKeyword && strcmp(s->as.keyword, "foo") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SKeyword && strcmp(s->as.keyword, "foo/bar") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Lists / vectors / maps
// ---------------------------------------------------------------------------

static void test_reader_list_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "()");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SList);
  TEST_CHECK(s->as.list->len == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_list_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "(1 2 3)");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SList);
  TEST_CHECK(s->as.list->len == 3);

  srn_syntax_t *e0 = seq_at(ctx, s->as.list, 0);
  srn_syntax_t *e1 = seq_at(ctx, s->as.list, 1);
  srn_syntax_t *e2 = seq_at(ctx, s->as.list, 2);
  TEST_CHECK(e0->type == SNumber && strcmp(e0->as.number, "1") == 0);
  TEST_CHECK(e1->type == SNumber && strcmp(e1->as.number, "2") == 0);
  TEST_CHECK(e2->type == SNumber && strcmp(e2->as.number, "3") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_list_nested() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "(a (b c) d)");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SList);
  TEST_CHECK(s->as.list->len == 3);

  srn_syntax_t *first  = seq_at(ctx, s->as.list, 0);
  srn_syntax_t *middle = seq_at(ctx, s->as.list, 1);
  srn_syntax_t *third  = seq_at(ctx, s->as.list, 2);

  TEST_CHECK(first->type == SSymbol && strcmp(first->as.symbol, "a") == 0);
  TEST_CHECK(third->type == SSymbol && strcmp(third->as.symbol, "d") == 0);

  TEST_CHECK(middle->type == SList);
  TEST_CHECK(middle->as.list->len == 2);
  srn_syntax_t *m0 = seq_at(ctx, middle->as.list, 0);
  TEST_CHECK(m0->type == SSymbol && strcmp(m0->as.symbol, "b") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_vector_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "[]");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SSeq);
  TEST_CHECK(s->as.seq->len == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_vector_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "[10 20 30]");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SSeq);
  TEST_CHECK(s->as.seq->len == 3);
  srn_syntax_t *e0 = seq_at(ctx, s->as.seq, 0);
  TEST_CHECK(e0->type == SNumber && strcmp(e0->as.number, "10") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_map_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "{}");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SMap);
  TEST_CHECK(s->as.map->len == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_map_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "{:a 1 :b 2}");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SMap);
  // Stored as a flat seq of alternating key value entries.
  TEST_CHECK(s->as.map->len == 4);

  srn_syntax_t *k0 = seq_at(ctx, s->as.map, 0);
  srn_syntax_t *v0 = seq_at(ctx, s->as.map, 1);
  TEST_CHECK(k0->type == SKeyword && strcmp(k0->as.keyword, "a") == 0);
  TEST_CHECK(v0->type == SNumber && strcmp(v0->as.number, "1") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Quote
// ---------------------------------------------------------------------------

static void test_reader_quote_atom() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "'foo");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SQuote);
  TEST_CHECK(s->as.quote->type == SSymbol);
  TEST_CHECK(strcmp(s->as.quote->as.symbol, "foo") == 0);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_quote_list() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "'(1 2)");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SQuote);
  TEST_CHECK(s->as.quote->type == SList);
  TEST_CHECK(s->as.quote->as.list->len == 2);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Whitespace / comments
// ---------------------------------------------------------------------------

static void test_reader_comments_skipped() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf,
              "; first comment\n"
              "42 ; trailing comment\n"
              "; another\n"
              "true");

  srn_syntax_t *s;
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "42") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == STrue);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_commas_are_ws() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "(1, 2, 3)");

  srn_syntax_t *s = read_one(ctx, buf);
  TEST_CHECK(s->type == SList);
  TEST_CHECK(s->as.list->len == 3);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Sequencing / errors / incremental
// ---------------------------------------------------------------------------

static void test_reader_eof() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "   ; only a comment\n   ");

  chaos_read_result_t r = chaos_read(ctx, buf);
  TEST_CHECK(r.node == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_EOF);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_multi_form() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "1 :two \"three\"");

  srn_syntax_t *s;
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SNumber && strcmp(s->as.number, "1") == 0);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SKeyword);
  s = read_one(ctx, buf);
  TEST_CHECK(s->type == SString);

  chaos_read_result_t r = chaos_read(ctx, buf);
  TEST_CHECK(r.node == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_EOF);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// Append simulates REPL accumulation. The first read sees a half typed
// list and returns INCOMPLETE with the cursor rewound. After more bytes
// arrive, a retry parses the full form.
static void test_reader_incomplete_list_then_complete() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "(1 2");

  chaos_read_result_t r1 = chaos_read(ctx, buf);
  TEST_CHECK(r1.node == nullptr);
  TEST_CHECK(r1.status == CHAOS_READ_INCOMPLETE);
  TEST_CHECK(buf->cursor == 0);

  TEST_ASSERT(srn_src_append(buf, " 3)", 3) == SRN_SRC_OK);

  chaos_read_result_t r2 = chaos_read(ctx, buf);
  TEST_CHECK(r2.status == CHAOS_READ_OK);
  TEST_ASSERT(r2.node != nullptr);
  TEST_CHECK(r2.node->type == SList);
  TEST_CHECK(r2.node->as.list->len == 3);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_unterminated_string() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "\"oops");

  chaos_read_result_t r = chaos_read(ctx, buf);
  TEST_CHECK(r.node == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_INCOMPLETE);
  TEST_CHECK(r.error_msg != nullptr);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_unterminated_list() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "(1 2 3");

  chaos_read_result_t r = chaos_read(ctx, buf);
  TEST_CHECK(r.node == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_INCOMPLETE);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_map_odd_count() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, "{:a 1 :b}");

  chaos_read_result_t r = chaos_read(ctx, buf);
  TEST_CHECK(r.node == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_ERROR);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_unexpected_close() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_READER(ctx, mgr, buf, ")");

  chaos_read_result_t r = chaos_read(ctx, buf);
  TEST_CHECK(r.node == nullptr);
  TEST_CHECK(r.status == CHAOS_READ_ERROR);

  SHUTDOWN_READER(mgr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}
