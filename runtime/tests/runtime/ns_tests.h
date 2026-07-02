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

#define NS_TESTS(X) X("namespace::make", test_ns_make)

static void test_ns_make() {
  MAKE_ENGINE(mm, engine);
  MAKE_CONTEXT(engine, ctx);

  srn_value_t *name = srn_string_make(ctx, &absurd_metadata, "serene.tests");
  srn_value_t *ns   = srn_namespace_make(ctx, &absurd_metadata, AS_STRING(name));

  TEST_CHECK(IS_A(ns, VNamespace));
  // ns should has it's own context
  TEST_CHECK(AS_NS(ns)->root_context != ctx);
  TEST_CHECK(AS_NS(ns)->sym_table.len == 0);

  TEST_CHECK(srn_string_eq(AS_NS(ns)->name, AS_STRING(name)));

  RELEASE_CONTEXT(ctx);
  SHUTDOWN_ENGINE(mm, engine);
}
