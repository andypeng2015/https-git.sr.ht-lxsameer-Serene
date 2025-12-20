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

  srn_value_t name = srn_string_make(ctx, &absurd_metadata, "serene.tests");
  srn_value_t ns   = srn_namespace_make(ctx, &absurd_metadata, name.as.string);

  TEST_CHECK(ns.type == VNamespace);
  // ns should has it's own context
  TEST_CHECK(ns.as.ns->root_context != ctx);
  TEST_CHECK(ns.as.ns->sym_table.len == 0);

  TEST_CHECK(srn_string_eq(ns.as.ns->name, name.as.string));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}

static void test_symbol_intern() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);

  srn_value_t name    = srn_string_make(ctx, &absurd_metadata, "serene.tests");
  srn_value_t symname = srn_string_make(ctx, &absurd_metadata, "foo");

  srn_value_t ns = srn_namespace_make(ctx, &absurd_metadata, name.as.string);
  TEST_CHECK(ns.type == VNamespace);

  srn_value_t symbol =
      srn_namespace_intern(ctx, &absurd_metadata, ns.as.ns, symname.as.string);

  TEST_CHECK(ns.as.ns->sym_table.len == 1);
  TEST_CHECK(symbol.type == VSymbol);
  TEST_CHECK(srn_string_eq(symbol.as.symbol->name, symname.as.string));

  srn_value_t symbol1 =
      srn_namespace_intern(ctx, &absurd_metadata, ns.as.ns, symname.as.string);
  TEST_CHECK(ns.as.ns->sym_table.len == 1);
  TEST_CHECK(symbol1.type == VSymbol);
  TEST_CHECK(srn_string_eq(symbol.as.symbol->name, symname.as.string));
  srn_value_t check = srn_value_eq(ctx, &symbol, &symbol1);
  TEST_CHECK(check.type == VTrue);

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}
