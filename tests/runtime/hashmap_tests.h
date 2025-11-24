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
#include <serene/rt/impl/hashmap.h>

#include "base.h"

#define HMAP_TESTS(X)                      \
  X("hashmap::empty", test_hashmap_empty), \
      X("hashmap::insert_new_kv", test_hashmap_insert_kv)

#define HMAP_TEST_LOG(...) DBG("HMAP_TEST", __VA_ARGS__)

typedef struct hashmap_dummy {
  int foo;
  int bar;
} hashmap_dummy;

static void test_hashmap_empty() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);

  auto s = hmap_empty(ctx);

  TEST_CHECK(s.len == 0);
  TEST_CHECK(s.root == nullptr);
  TEST_CHECK(s.maybe_error == nullptr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

void test_hashmap_insert_kv() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);

  hashmap_dummy d = {.foo = 10, .bar = 20}; // NOLINT
  hmap_t h        = hmap_empty(ctx);

  int key = 1236;

  struct hmap_key_t k = {.data = &key, .len = sizeof(key)};
  hmap_t h1           = hmap_insert(ctx, &h, &k, &d);
  (void)h1;

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}
