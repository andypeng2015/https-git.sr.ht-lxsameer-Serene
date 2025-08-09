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

#ifndef SRN_UTILS_RESULT_H
#define SRN_UTILS_RESULT_H

#include "compiler/logger.h"

#define RESULT_INFO(c, ...) LOG_INFO(c, "RESULT TYPE: %s", __VA_ARGS__);

/**
 * @brief Main AST node representing any Serene expression
 *
 * This is the core data structure. Every parsed Serene expression
 * becomes a tree of these nodes. The 'type' field determines
 * which member of the 'data' union is valid.
 */
struct syntax {
  bool type; ///< Determines which union member is valid

  union {
    double number;
    char *string;
    char *symbol;
    ilist_t *list;
    syntax_t *quoted;
  } data;
};

#endif
