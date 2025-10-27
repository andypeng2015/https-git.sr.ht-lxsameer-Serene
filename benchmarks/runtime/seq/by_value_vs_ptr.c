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

#include <stdio.h>

#include <serene/rt/context.h>
#include <serene/rt/impl/seq.h>

typedef struct seq_dummy {
  int foo;
  int bar;
} seq_dummy;

int main() {
  srn_context_t *ctx = srn_make_context();
  seq_t s            = seq_empty(ctx);

  constexpr int loop_size = 9000000;

  printf("Loop started\n");
  for (int i = 0; i < loop_size; i++) {

    seq_dummy *d = ALLOC(ctx, seq_dummy);
    d->foo       = i;
    d->bar       = i + i;
    s            = seq_push(ctx, &s, (seq_elem_t)d);
  }
  printf("Seq stats: Depth: %d, Len: %zu, Tail len: %d\n", s.depth, s.len,
         s.tail_len);
  printf("Loop finished\n");
  return 0;
}
