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

#include <criterion/criterion.h>
#include <serene/gc/gc.h>
#include <serene/rt/context.h>

typedef struct dummy {
  char *foo;
  int bar;
} dummy;

Test(gc, allocation) {
  srn_context_t *ctx = srn_make_context();
  cr_assert(ctx != nullptr);

  dummy *d = (dummy *)ctx->gc->alloc(sizeof(dummy));
  cr_assert(d != nullptr, "Allocation failed");
  srn_shutdown_context(ctx);
}
