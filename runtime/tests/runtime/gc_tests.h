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

#include <serene/gc/gc.h>
#include <serene/rt/context.h>

#include "base.h"

#define GC_TESTS(X) X("gc::allocation", test_gc_allocation)

typedef struct gc_dummy {
  char *foo;
  int bar;
} gc_dummy;

static void test_gc_allocation() {
  MAKE_CONTEXT(ctx);

  gc_dummy *d = (gc_dummy *)ctx->gc->alloc(sizeof(gc_dummy));
  TEST_CHECK(d != nullptr);
  srn_shutdown_context(ctx);
}
