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

#include <assert.h>

#include "serene/rt/abi.h"
#include "serene/rt/value.h"
#include "utf8.h"

// -----------------------------------------------------------------------------
// Closure
// -----------------------------------------------------------------------------
typedef struct srn_closure_t {
  srn_header_t h;         // type tag = OBJ_CLOSURE
  srn_function_t codeptr; // pointer to compiled machine code (fastcc)
  uint32_t nfree;         // number of captured variables
  srn_value_t freevars[]; // array of captured Values
} srn_closure_t;

int srn_is_closure(srn_value_t v);
srn_closure_t *srn_value_to_closure(srn_value_t v);

// -----------------------------------------------------------------------------
// Atoms
// -----------------------------------------------------------------------------
typedef struct srn_atom_t {
  srn_header_t header;
  srn_identifier_t name;
} srn_atom_t;
