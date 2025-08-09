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

// Serene Objects refer to arbitary values or data in memory. They
// have NOTHING TO DO WITH OOP AT ALL.

#ifndef SRN_COMPILER_OBJECTS_H
#define SRN_COMPILER_OBJECTS_H

#include "compiler/core.h"
#include <stdbool.h>
#include <stddef.h> // offsetof

// Put this at the top of every object-like struct
#define SRN_OBJECT_HEADER srn_object_t object

typedef struct srn_location {
  const unsigned int line;
  const unsigned int column;
  const char *source;
} srn_location_t;

// This does not directly maps to Serene's expression types.
// It's just a tage for book keeping of objects.
typedef enum {
  SRN_Uninitialized = 0,
  SRN_Error,
} srn_object_tag_t;

// Every entity in Serene should carry these information.
// So, basically when defining a top level data structure,
// make sure to have `srn_object_t` as the very first field.
typedef struct srn_object {
  srn_object_tag_t obj_tag;
  srn_id_t id;
  srn_location_t *location;
} srn_object_t;

static inline bool is_a(const void *p, srn_object_tag_t want);

srn_object_t *srn_make_object(compiler_t *c, const srn_object_tag_t tag, const srn_location_t *loc);

#endif
