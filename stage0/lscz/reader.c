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

#include "reader.h"

#include "common.h"
#include "memory/arena.h"

#include <string.h>

typedef struct {
  Syntax **data;
  size_t len;
  size_t cap;
} SynVec;

typedef struct {
  const char *src;
  size_t len;
  size_t i; // current byte offset
  size_t line;
  // current column in codepoints (1-based)
  size_t col;

  // arena for all AST and transient allocations
  Arena *reader_arena;

  const char *err;
  size_t err_line, err_col, err_off;
} Parser;

/* static bool synvec_push(Parser *p, SynVec *v, Syntax *x) { */
/*   if (v->len == v->cap) { */
/*     size_t ncap = v->cap ? (v->cap * 2) : 8; */
/*     Syntax **nd = */
/*         (Syntax **)allocate(p ? p->reader_arena : nullptr, ncap *
 * sizeof(*nd)); */

/*     if (!nd) { */
/*       return false; */
/*     } */

/*     if (v->data && v->len) { */
/*       memcpy((void *)nd, (const void *)v->data, v->len * sizeof(*nd)); */
/*     } */
/*     v->data = nd; */
/*     v->cap  = ncap; */
/*   } */
/*   v->data[v->len++] = x; */
/*   return true; */
/* } */

/* static inline bool parser_eof(const Parser *p) { */
/*   return p->i >= p->len || p->src[p->i] == '\0'; */
/* } */

/* static inline const utf8_int8_t *U(const char *s) { */
/*   return (const utf8_int8_t *)s; */
/* } */

/* static utf8_int32_t peek_cp(Parser *p) { */
/*   if (parser_eof(p)) { */
/*     return -1; */
/*   } */
/*   utf8_int32_t cp = 0; */
/*   utf8codepoint(U(p->src + p->i), &cp); // does not advance p->i */
/*   return cp; */
/* } */

/* static utf8_int32_t next_cp(Parser *p) { */
/*   if (parser_eof(p)) { */
/*     return -1; */
/*   } */
/*   utf8_int32_t cp         = 0; */
/*   const utf8_int8_t *next = utf8codepoint(U(p->src + p->i), &cp); */
/*   size_t advanced         = (size_t)((const char *)next - (p->src + p->i));
 */
/*   p->i += advanced; */
/*   if (cp == '\n') { */
/*     p->line += 1; */
/*     p->col = 1; */
/*   } else { */
/*     p->col += 1; */
/*   } */
/*   return cp; */
/* } */

/* static bool is_space_cp(utf8_int32_t cp) { */
/*   // Keep it simple and predictable: ASCII spaces only for separation. */
/*   return cp == ' ' || cp == '\t' || cp == '\n' || cp == '\r' || cp == '\f' ||
 */
/*          cp == '\v'; */
/* } */

/* static bool is_delim_cp(utf8_int32_t cp) { */
/*   // Characters that terminate a bare token (atoms/numbers) */
/*   return cp < 0 || is_space_cp(cp) || cp == '(' || cp == ')' || cp == '[' ||
 */
/*          cp == ']' || cp == '"' || cp == ';' || cp == '\'' || cp == '`'; */
/* } */

/* // Extra-delimiter-aware check (used for string interpolation to stop at '}')
 */
/* static bool is_delim_cp_extra(utf8_int32_t cp, utf8_int32_t extra) { */
/*   return is_delim_cp(cp) || (extra != 0 && cp == extra); */
/* } */

/* static void skip_ws_and_comments(Parser *p) { */
/*   for (;;) { */
/*     // Skip spaces */
/*     while (!parser_eof(p)) { */
/*       utf8_int32_t cp = peek_cp(p); */
/*       if (!is_space_cp(cp)) { */
/*         break; */
/*       } */
/*       next_cp(p); */
/*     } */
/*     // Line comment starting with ';' */
/*     if (!parser_eof(p) && p->src[p->i] == ';') { */
/*       while (!parser_eof(p)) { */
/*         if (next_cp(p) == '\n') { */
/*           break; */
/*         } */
/*       } */
/*       continue; // then loop to eat new whitespace */
/*     } */
/*     break; */
/*   } */
/* } */

/* static Syntax *make_node(Parser *p, SyntaxTypeTag tag, size_t line, */
/*                          size_t col) { */
/*   CHECK_PTR(p); */
/*   Syntax *n = (Syntax *)allocate(p->reader_arena, sizeof(Syntax)); */
/*   if (!n) { */
/*     return nullptr; */
/*   } */

/*   memset(n, 0, sizeof(Syntax)); */
/*   n->tag    = tag; */
/*   n->line   = line; */
/*   n->column = col; */
/*   return n; */
/* } */
