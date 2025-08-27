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
 *   * No tokenizer: we parse directly from the input in one pass.
 *   * Grammar (minimal):
 *       form       := atom | number | string | list | seq | quote | quasiquote
 *       atom       := <non-empty run of non-delim, non-space bytes>
 *       number     := per C strtod() if token parses fully (not just "+"/"-")
 *       string     := '"' { byte | escapes } '"' (escapes: \n \r \t \" \\)
 *       list       := '(' { form } ')'
 *       seq        := '[' { form } ']'
 *       quote      := '\'' form          -> (SQuote)
 *       quasiquote := '`'  form          -> (SQuasiQuote)
 *     Semicolons ';' start line comments until newline.
 *   * Top-level result is an SList containing all top-level forms in order.
 *
 *   This is intentionally small and pragmatic for a Lisp bootstrap reader.
 */

#include "syntax/core.h"
#include "utils/utf8.h"

#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

/* TODO:
 * - Make sure that calling the recursive calls to parse different parser functions,
 *   do not blow up the stack for large codes
 */
typedef struct Arena Arena;
typedef struct Compiler Compiler;

typedef struct ParseResult {
  // SSeq of top-level forms (or NULL on error)
  Syntax *root;
  const char *error;
  size_t err_line;
  size_t err_col;
  size_t err_offset;
} ParseResult;

// Parse entire input into a single SSeq node of top-level forms.
// On error, .root = NULL and error fields are set.
// ParseResult reader_read(Compiler *c, const char *input);
