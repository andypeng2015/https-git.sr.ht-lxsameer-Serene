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
#include "serene/rt/protocols.h"
#include "serene/rt/strings.h"
#include "serene/rt/symbols.h"

#define NS_TESTS(X)                   \
  X("namespace::make", test_ns_make), \
      X("namespace::intern_symbol", test_symbol_intern)

static void test_ns_make() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);

  srn_value_ref name = srn_string_make(ctx, &absurd_metadata, "serene.tests");
  srn_value_ref ns =
      srn_namespace_make(ctx, &absurd_metadata, VALUE_AS_STRING(name));

  TEST_CHECK(VALUE_IS_A(ns, VNamespace));
  // ns should has it's own context
  TEST_CHECK(VALUE_AS_NS(ns)->root_context != ctx);
  TEST_CHECK(VALUE_AS_NS(ns)->sym_table.len == 0);

  TEST_CHECK(srn_string_eq(VALUE_AS_NS(ns)->name, VALUE_AS_STRING(name)));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_symbol_intern() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);

  srn_value_ref name = srn_string_make(ctx, &absurd_metadata, "serene.tests");
  srn_value_ref symname = srn_string_make(ctx, &absurd_metadata, "foo");

  srn_value_ref ns = srn_namespace_make(ctx, &absurd_metadata, name->as.string);
  TEST_CHECK(ns->type == VNamespace);

  srn_value_ref symbol = srn_namespace_intern(
      ctx, &absurd_metadata, VALUE_AS_NS(ns), symname->as.string);

  TEST_CHECK(ns->as.ns->sym_table.len == 1);
  TEST_CHECK(VALUE_IS_A(symbol, VSymbol));
  TEST_CHECK(srn_string_eq(VALUE_AS_SYMBOL(symbol)->name, symname->as.string));

  srn_value_ref symbol1 = srn_namespace_intern(ctx, &absurd_metadata, ns->as.ns,
                                               VALUE_AS_STRING(symname));
  TEST_CHECK(VALUE_AS_NS(ns)->sym_table.len == 1);
  TEST_CHECK(VALUE_IS_A(symbol1, VSymbol));
  TEST_CHECK(srn_string_eq(VALUE_AS_SYMBOL(symbol1)->name, symname->as.string));
  srn_value_ref check = srn_value_eq(ctx, symbol, symbol1);
  TEST_CHECK(VALUE_IS_TRUE(check));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}
