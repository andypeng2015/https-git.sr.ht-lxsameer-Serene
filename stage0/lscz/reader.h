/*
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
#include "arena.h"
#include "common.h"
#include "sym.h"
#include "value.h"

typedef struct Reader {
  FILE *f;
  int ch;
  Arena *arena; // we use PERM for AST nodes
  SymTbl *syms;
} Reader;

static inline void rd_init(Reader *R, FILE *f, Arena *A, SymTbl *T) {
  R->f = f;
  R->arena = A;
  R->syms = T;
  R->ch = fgetc(f);
}
static inline void rd_next(Reader *R) { R->ch = fgetc(R->f); }
static inline void rd_skip_ws(Reader *R) {
  while (R->ch != EOF) {
    if (isspace(R->ch)) {
      rd_next(R);
      continue;
    }
    if (R->ch == ';') {
      while (R->ch != EOF && R->ch != '\n')
        rd_next(R);
      continue;
    }
    break;
  }
}

Val *read_expr(Reader *R);
