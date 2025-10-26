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

#define CTX_TESTS(X) X("context::make", test_context_make)

static void test_context_make() {
  srn_context_t *ctx = srn_make_context();
  ASSERT_NOT_NULL(ctx);
  ASSERT_NOT_NULL(ctx->engine);
  ASSERT_NOT_NULL(ctx->gc);
  TEST_CHECK(srn_shutdown_context(ctx) == 0);
}
