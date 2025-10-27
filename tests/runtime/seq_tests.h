/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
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
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#pragma once

#include <stdio.h>

#include <serene/rt/context.h>
#include <serene/rt/impl/seq.h>

#include "base.h"

#define SEQ_TESTS(X)                                           \
  X("seq::empty", test_seq_empty),                             \
      X("seq::push_less_than_32", test_seq_push_less_than_32), \
      X("seq::push_more_than_32", test_seq_push_more_than_32)

#define SEQ_TEST_LOG(...) DBG("SEQ_TEST", __VA_ARGS__)

typedef struct seq_dummy {
  int foo;
  int bar;
} seq_dummy;

static void test_seq_empty() {
  MAKE_CONTEXT(ctx);
  auto s = seq_empty(ctx);

  TEST_CHECK(s.len == 0);
  TEST_CHECK(s.tail_len == 0);
  TEST_CHECK(s.root == nullptr);
  TEST_CHECK(s.maybe_error == nullptr);
  srn_shutdown_context(ctx);
}

void test_seq_push_less_than_32() {
  MAKE_CONTEXT(ctx);

  seq_dummy d = {.foo = 10, .bar = 20}; // NOLINT
  auto s      = seq_empty(ctx);
  auto s1     = seq_push(ctx, &s, (seq_elem_t)&d);
  TEST_CHECK(s.len == 0);
  TEST_CHECK(s.tail_len == 0);
  TEST_CHECK(s.root == nullptr);
  TEST_CHECK(s.maybe_error == nullptr);

  TEST_CHECK(s1.len == 1);
  TEST_CHECK(s1.tail_len == 1);
  TEST_CHECK(s1.root == nullptr);
  TEST_CHECK(s1.maybe_error == nullptr);
  seq_dummy *d1 = (seq_dummy *)s1.tail[0];
  TEST_CHECK(d1->foo == 10);
  TEST_CHECK(d1->bar == 20);

  srn_shutdown_context(ctx);
}

void test_seq_push_more_than_32() {
  MAKE_CONTEXT(ctx);

  seq_t s = seq_empty(ctx);

  for (int i = 0; i < 2000; i++) {

    seq_dummy *d = ALLOC(ctx, seq_dummy);
    d->foo       = i;
    d->bar       = 3000 - i;
    s            = seq_push(ctx, &s, (seq_elem_t)d);
  }

  TEST_CHECK(s.len == 2000);
  TEST_CHECK(s.tail_len == 16);
  TEST_CHECK(s.root != nullptr);
  TEST_CHECK(s.maybe_error == nullptr);

  seq_dummy *d1 = (seq_dummy *)s.tail[0];

  ASSERT_NOT_NULL(d1);
  TEST_CHECK(d1->foo == 1984);
  TEST_CHECK(d1->bar == 3000 - d1->foo);

  seq_dummy *d2 = (seq_dummy *)s.tail[s.tail_len - 1];
  ASSERT_NOT_NULL(d2);
  TEST_CHECK(d2->foo == 1999);
  TEST_CHECK(d2->bar == 3000 - d2->foo);

  for (int i = 0; i < 2000; i++) {
    seq_lookup_result_t res = seq_get(ctx, &s, (size_t)i);
    TEST_CHECK(res.maybe_error == nullptr);
    ASSERT_NOT_NULL(res.data);
    seq_dummy *d = (seq_dummy *)res.data;

    SEQ_TEST_LOG("%d %d %d", i, d->foo, d->bar);
    TEST_CHECK(d->foo == i);
    TEST_CHECK(d->bar == 3000 - i);
  };
  srn_shutdown_context(ctx);
}

/* Test(seq, get_nth) { */
/*   srn_context_t *ctx = srn_make_context(); */
/*   TEST_CHECK(ctx != nullptr); */

/*   dummy d = {.foo = 10}; // NOLINT */
/*   auto s  = seq_empty(ctx); */
/*   auto s1 = seq_push(ctx, &s, (seq_elem_t)&d); */
/*   TEST_CHECK(s.len == 0); */
/*   TEST_CHECK(s.tail_len == 0); */
/*   TEST_CHECK(s.root == nullptr); */
/*   TEST_CHECK(s.maybe_error == nullptr); */

/*   TEST_CHECK(s1.len == 1); */
/*   TEST_CHECK(s1.tail_len == 1); */
/*   TEST_CHECK(s1.root == nullptr); */
/*   TEST_CHECK(s1.maybe_error == nullptr); */
/*   dummy *d1 = (dummy *)s1.tail[0]; */
/*   TEST_CHECK(d1->foo == 10); */

/*   srn_shutdown_context(ctx); */
/* } */
