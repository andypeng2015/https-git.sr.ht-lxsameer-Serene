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

#include <serene/rt/context.h>

#include "base.h"

#include <inttypes.h>

#define CTX_TESTS(X) \
  X("context::make", test_context_make), X("context::srn_hash", test_srn_hash)

static void test_context_make() {
  srn_context_t *ctx = srn_make_context();
  ASSERT_NOT_NULL(ctx);
  ASSERT_NOT_NULL(ctx->engine);
  ASSERT_NOT_NULL(ctx->gc);
  // We use a fix seed for tests, checkout the base.h
  DBG("ContextTests", "Seed: 0x%08" PRIx32 "\n", ctx->seed);
  TEST_CHECK(ctx->seed != 0);
  TEST_CHECK(srn_shutdown_context(ctx) == 0);
}

// Supert dumb tests to check whether xxhash and our seed
// work as expected or not. Soooo dump.
static void test_srn_hash() {
  MAKE_CONTEXT(ctx);

  ctx->seed = 0xA5F17C3DU;

  const char *data = "serene";
  srn_hash_t h     = srn_hash(ctx, (void *)data, strlen(data));
  TEST_CHECK(h == 0x76ea5383);

  typedef struct d {
    int foo;
    int bar;
  } d;

  const d test1 = {.foo = 10, .bar = 22};
  const d test2 = {.foo = 10, .bar = 12};

  srn_hash_t h1 = srn_hash(ctx, (void *)&test1, sizeof(test1));
  srn_hash_t h2 = srn_hash(ctx, (void *)&test2, sizeof(test2));
  TEST_CHECK(h1 == 0xf240658b);
  TEST_CHECK(h2 == 0x177e0a92);
}
