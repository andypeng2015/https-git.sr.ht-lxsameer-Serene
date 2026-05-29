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
#include <serene/rt/errors.h>
#include <serene/rt/impl/seq.h>
#include <serene/rt/namespaces.h>
#include <serene/rt/strings.h>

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
      X("reader::quote_atom", test_reader_quote_atom),                       \
      X("reader::quote_list", test_reader_quote_list),                       \
      X("reader::comments_skipped", test_reader_comments_skipped),           \
      X("reader::commas_are_ws", test_reader_commas_are_ws),                 \
      X("reader::empty_input", test_reader_empty_input),                     \
      X("reader::multi_form", test_reader_multi_form),                       \
      X("reader::string_accumulates", test_reader_string_accumulates),       \
      X("reader::err_unknown_ns", test_reader_err_unknown_ns),               \
      X("reader::err_unterminated_string",                                   \
        test_reader_err_unterminated_string),                                \
      X("reader::err_unterminated_list", test_reader_err_unterminated_list), \
      X("reader::err_map_odd_count", test_reader_err_map_odd_count),         \
      X("reader::err_unexpected_close", test_reader_err_unexpected_close)

#define READER_TEST_NS "reader.test"

// Register a namespace named READER_TEST_NS in the engine so
// chaos_read_string can find it. Idempotent if invoked twice.
#define MAKE_TEST_NS(ctx_var)                                                  \
  do {                                                                         \
    srn_value_t *_nv = srn_string_make((ctx_var), nullptr, READER_TEST_NS);    \
    srn_value_t *_ns = srn_namespace_make((ctx_var), nullptr, _nv->as.string); \
    (void)srn_context_register_namespace((ctx_var), _ns->as.ns);               \
  } while (0)

static srn_syntax_t *seq_at(srn_context_t *ctx, const seq_t *s, size_t n) {
  seq_lookup_result_t r = seq_get(ctx, s, n);
  TEST_ASSERT(r.maybe_error == nullptr);
  return (srn_syntax_t *)r.data;
}

// Convenience: drive chaos_read_string and assert a clean OK result.
static chaos_read_result_t *read_ok(srn_context_t *ctx, const char *src) {
  chaos_read_result_t *r = chaos_read_string(ctx, READER_TEST_NS, src);
  TEST_ASSERT(r != nullptr);
  TEST_ASSERT(r->status == CHAOS_READ_OK);
  return r;
}

// ---------------------------------------------------------------------------
// Atoms
// ---------------------------------------------------------------------------

static void test_reader_nil_true_false() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "nil true false");
  TEST_CHECK(r->count == 3);
  TEST_CHECK(r->nodes[0]->type == SNil);
  TEST_CHECK(r->nodes[1]->type == STrue);
  TEST_CHECK(r->nodes[2]->type == SFalse);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_integers() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "0 42 -7 +13 9223372036854775807");
  TEST_CHECK(r->count == 5);
  TEST_CHECK(strcmp(r->nodes[0]->as.number, "0") == 0);
  TEST_CHECK(strcmp(r->nodes[1]->as.number, "42") == 0);
  TEST_CHECK(strcmp(r->nodes[2]->as.number, "-7") == 0);
  TEST_CHECK(strcmp(r->nodes[3]->as.number, "+13") == 0);
  TEST_CHECK(strcmp(r->nodes[4]->as.number, "9223372036854775807") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_doubles() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "1.5 -0.25 1e3 2.5e-2");
  TEST_CHECK(r->count == 4);
  TEST_CHECK(strcmp(r->nodes[0]->as.number, "1.5") == 0);
  TEST_CHECK(strcmp(r->nodes[1]->as.number, "-0.25") == 0);
  TEST_CHECK(strcmp(r->nodes[2]->as.number, "1e3") == 0);
  TEST_CHECK(strcmp(r->nodes[3]->as.number, "2.5e-2") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_strings() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "\"hello\" \"\"");
  TEST_CHECK(r->count == 2);
  TEST_CHECK(r->nodes[0]->type == SString);
  TEST_CHECK(strcmp(r->nodes[0]->as.string, "hello") == 0);
  TEST_CHECK(r->nodes[1]->type == SString);
  TEST_CHECK(strcmp(r->nodes[1]->as.string, "") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_string_escapes() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "\"a\\nb\\tc\\\"d\\\\e\"");
  TEST_CHECK(r->count == 1);
  TEST_CHECK(r->nodes[0]->type == SString);
  TEST_CHECK(strcmp(r->nodes[0]->as.string, "a\nb\tc\"d\\e") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_symbols() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "foo bar foo/bar");
  TEST_CHECK(r->count == 3);
  TEST_CHECK(strcmp(r->nodes[0]->as.symbol, "foo") == 0);
  TEST_CHECK(strcmp(r->nodes[1]->as.symbol, "bar") == 0);
  // Slashes are part of the name. The reader does not split them.
  TEST_CHECK(strcmp(r->nodes[2]->as.symbol, "foo/bar") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_keywords() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, ":foo :foo/bar");
  TEST_CHECK(r->count == 2);
  TEST_CHECK(strcmp(r->nodes[0]->as.keyword, "foo") == 0);
  TEST_CHECK(strcmp(r->nodes[1]->as.keyword, "foo/bar") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Lists / vectors / maps
// ---------------------------------------------------------------------------

static void test_reader_list_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "()");
  TEST_CHECK(r->count == 1);
  TEST_CHECK(r->nodes[0]->type == SList);
  TEST_CHECK(r->nodes[0]->as.list->len == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_list_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "(1 2 3)");
  TEST_CHECK(r->count == 1);
  srn_syntax_t *lst = r->nodes[0];
  TEST_CHECK(lst->type == SList);
  TEST_CHECK(lst->as.list->len == 3);
  TEST_CHECK(strcmp(seq_at(ctx, lst->as.list, 0)->as.number, "1") == 0);
  TEST_CHECK(strcmp(seq_at(ctx, lst->as.list, 1)->as.number, "2") == 0);
  TEST_CHECK(strcmp(seq_at(ctx, lst->as.list, 2)->as.number, "3") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_list_nested() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "(a (b c) d)");
  TEST_CHECK(r->count == 1);
  srn_syntax_t *lst = r->nodes[0];
  TEST_CHECK(lst->type == SList);
  TEST_CHECK(lst->as.list->len == 3);

  srn_syntax_t *middle = seq_at(ctx, lst->as.list, 1);
  TEST_CHECK(middle->type == SList);
  TEST_CHECK(middle->as.list->len == 2);
  TEST_CHECK(strcmp(seq_at(ctx, middle->as.list, 0)->as.symbol, "b") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_vector_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "[]");
  TEST_CHECK(r->count == 1);
  TEST_CHECK(r->nodes[0]->type == SSeq);
  TEST_CHECK(r->nodes[0]->as.seq->len == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_vector_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "[10 20 30]");
  TEST_CHECK(r->count == 1);
  srn_syntax_t *v = r->nodes[0];
  TEST_CHECK(v->type == SSeq);
  TEST_CHECK(v->as.seq->len == 3);
  TEST_CHECK(strcmp(seq_at(ctx, v->as.seq, 0)->as.number, "10") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_map_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "{}");
  TEST_CHECK(r->count == 1);
  TEST_CHECK(r->nodes[0]->type == SMap);
  TEST_CHECK(r->nodes[0]->as.map->len == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_map_items() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "{:a 1 :b 2}");
  TEST_CHECK(r->count == 1);
  srn_syntax_t *m = r->nodes[0];
  TEST_CHECK(m->type == SMap);
  // Stored as a flat seq of alternating key value entries.
  TEST_CHECK(m->as.map->len == 4);
  TEST_CHECK(strcmp(seq_at(ctx, m->as.map, 0)->as.keyword, "a") == 0);
  TEST_CHECK(strcmp(seq_at(ctx, m->as.map, 1)->as.number, "1") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Quote
// ---------------------------------------------------------------------------

static void test_reader_quote_atom() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "'foo");
  TEST_CHECK(r->count == 1);
  TEST_CHECK(r->nodes[0]->type == SQuote);
  TEST_CHECK(r->nodes[0]->as.quote->type == SSymbol);
  TEST_CHECK(strcmp(r->nodes[0]->as.quote->as.symbol, "foo") == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_quote_list() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "'(1 2)");
  TEST_CHECK(r->count == 1);
  TEST_CHECK(r->nodes[0]->type == SQuote);
  TEST_CHECK(r->nodes[0]->as.quote->type == SList);
  TEST_CHECK(r->nodes[0]->as.quote->as.list->len == 2);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Whitespace / comments
// ---------------------------------------------------------------------------

static void test_reader_comments_skipped() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "; first comment\n"
                                        "42 ; trailing comment\n"
                                        "; another\n"
                                        "true");
  TEST_CHECK(r->count == 2);
  TEST_CHECK(strcmp(r->nodes[0]->as.number, "42") == 0);
  TEST_CHECK(r->nodes[1]->type == STrue);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_commas_are_ws() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "(1, 2, 3)");
  TEST_CHECK(r->count == 1);
  TEST_CHECK(r->nodes[0]->type == SList);
  TEST_CHECK(r->nodes[0]->as.list->len == 3);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Sequencing
// ---------------------------------------------------------------------------

static void test_reader_empty_input() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = chaos_read_string(ctx, READER_TEST_NS, "");
  TEST_CHECK(r->status == CHAOS_READ_OK);
  TEST_CHECK(r->count == 0);

  chaos_read_result_t *r2 =
      chaos_read_string(ctx, READER_TEST_NS, "   ; only a comment\n   ");
  TEST_CHECK(r2->status == CHAOS_READ_OK);
  TEST_CHECK(r2->count == 0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_multi_form() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = read_ok(ctx, "1 :two \"three\"");
  TEST_CHECK(r->count == 3);
  TEST_CHECK(r->nodes[0]->type == SNumber);
  TEST_CHECK(r->nodes[1]->type == SKeyword);
  TEST_CHECK(r->nodes[2]->type == SString);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// Successive chaos_read_string calls only parse what's freshly appended;
// earlier forms are kept in the buffer but not reparsed.
static void test_reader_string_accumulates() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r1 = read_ok(ctx, "(+ 1 2)");
  TEST_CHECK(r1->count == 1);
  TEST_CHECK(r1->nodes[0]->type == SList);

  chaos_read_result_t *r2 = read_ok(ctx, " (- 3 4)");
  TEST_CHECK(r2->count == 1);
  TEST_CHECK(r2->nodes[0]->type == SList);
  TEST_CHECK(strcmp(seq_at(ctx, r2->nodes[0]->as.list, 0)->as.symbol, "-") ==
             0);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

// ---------------------------------------------------------------------------
// Errors
// ---------------------------------------------------------------------------

static void test_reader_err_unknown_ns() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);

  chaos_read_result_t *r = chaos_read_string(ctx, "no.such.namespace", "nil");
  TEST_CHECK(r->status == CHAOS_READ_ERROR);
  TEST_CHECK(r->count == 0);
  TEST_CHECK(r->error_msg != nullptr);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_unterminated_string() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = chaos_read_string(ctx, READER_TEST_NS, "\"oops");
  TEST_CHECK(r->status == CHAOS_READ_INCOMPLETE);
  TEST_CHECK(r->error_msg != nullptr);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_unterminated_list() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = chaos_read_string(ctx, READER_TEST_NS, "(1 2 3");
  TEST_CHECK(r->status == CHAOS_READ_INCOMPLETE);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_map_odd_count() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = chaos_read_string(ctx, READER_TEST_NS, "{:a 1 :b}");
  TEST_CHECK(r->status == CHAOS_READ_ERROR);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_reader_err_unexpected_close() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  MAKE_TEST_NS(ctx);

  chaos_read_result_t *r = chaos_read_string(ctx, READER_TEST_NS, ")");
  TEST_CHECK(r->status == CHAOS_READ_ERROR);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}
