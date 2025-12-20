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

#include "base.h"
#include "serene/rt/core.h"
#include "serene/rt/namespaces.h"
#include "serene/rt/strings.h"

#define CTX_TESTS(X)                     \
  X("context::make", test_context_make), \
      X("context::ns_registeration", test_namespace_registeration)

static void test_context_make() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);
  ASSERT_NOT_NULL(ctx);
  ASSERT_NOT_NULL(ctx->engine);
  TEST_CHECK(ctx->parent == nullptr);
  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_namespace_registeration() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);

  srn_value_ref name = srn_string_make(ctx, &absurd_metadata, "serene.tests");
  srn_value_ref ns = srn_namespace_make(ctx, &absurd_metadata, name->as.string);

  TEST_CHECK(VALUE_TYPE(ns) == VNamespace);
  srn_error_t *err = srn_context_register_namespace(ctx, ns->as.ns);

  TEST_CHECK(err == nullptr);

  TEST_CHECK(ctx->engine->namespaces != nullptr);
  TEST_CHECK(ctx->engine->namespaces->len == 1);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}
