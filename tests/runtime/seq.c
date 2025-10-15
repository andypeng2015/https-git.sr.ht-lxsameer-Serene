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
#include <serene/rt/context.h>
#include <serene/rt/seq.h>

typedef struct dummy {
  int foo;
} dummy;

Test(seq, empty) {
  srn_context_t *ctx = srn_make_context();
  cr_assert(ctx != nullptr);

  auto s = seq_empty(ctx);

  cr_assert(s.len == 0);
  cr_assert(s.tail_len == 0);
  cr_assert(s.root == nullptr);
  cr_assert(s.maybe_error == nullptr);
  srn_shutdown_context(ctx);
}

Test(seq, pushe_less_than_32) {
  srn_context_t *ctx = srn_make_context();
  cr_assert(ctx != nullptr);

  dummy d = {.foo = 10}; // NOLINT
  auto s  = seq_empty(ctx);
  auto s1 = seq_push(ctx, &s, (seq_elem_t)&d);
  cr_assert(s.len == 0);
  cr_assert(s.tail_len == 0);
  cr_assert(s.root == nullptr);
  cr_assert(s.maybe_error == nullptr);

  cr_assert(s1.len == 1);
  cr_assert(s1.tail_len == 1);
  cr_assert(s1.root == nullptr);
  cr_assert(s1.maybe_error == nullptr);
  dummy *d1 = (dummy *)s1.tail[0];
  cr_assert(d1->foo == 10);

  srn_shutdown_context(ctx);
}
