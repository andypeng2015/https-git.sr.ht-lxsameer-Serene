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

/* NOTES
 *   - No tokenizer: we parse directly from the input in one pass.
 *   - Grammar (minimal):
 *       form       := atom | number | string | list | seq | quote | quasiquote
 *       atom       := <non-empty run of non-delim, non-space bytes>
 *       number     := per C strtod() if token parses fully (not just "+"/"-")
 *       string     := '"' { byte | escapes } '"' (escapes: \n \r \t \" \\)
 *       list       := '(' { form } ')'
 *       seq        := '[' { form } ']'
 *       quote      := '\'' form          -> (SQuote)
 *       quasiquote := '`'  form          -> (SQuasiQuote)
 *     Semicolons ';' start line comments until newline.
 *   - Top-level result is an SList containing all top-level forms in order.
 *
 *   This is intentionally small and pragmatic for a Lisp bootstrap reader.
 */

#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

#include "utils/utf8.h"

typedef struct Location {
  size_t line;        // 1-based
  size_t column;      // 1-based (codepoint-based column)
  const char *offset; // Offset in the source buffer
} Location;

typedef struct Snippet {
  Location start, end;
} Snippet;

typedef enum {
  SAtom,
  SNumber,
  SString,
  SList,
  SSeq, // list delimited by [ ]
  SQuote,
  SQuasiQuote,
} SyntaxTypeTag;

typedef struct Syntax Syntax;

typedef struct Atom {
  char *name;
} Atom;

typedef struct Number {
  double value;
  char *lexeme; // original text
} Number;

typedef struct String {
  // plain string if parts==NULL; otherwise interpolated
  char *str;
  size_t len;
  Syntax **parts;
  size_t part_count;
} String;

typedef struct Sequence {
  Syntax **items;
  size_t count;
} Sequence;

struct Syntax {
  SyntaxTypeTag tag;
  Snippet at; // The location of the syntax in the source code
  union {
    Atom atom;

    Number number;

    String string;

    // for SList and SSeq
    Sequence seq;

    struct {
      Syntax *expr;
    } quote;
  } as;
};
