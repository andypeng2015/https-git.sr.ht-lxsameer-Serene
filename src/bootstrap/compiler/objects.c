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

#include "compiler/objects.h"

#include <gc/gc.h>

#include <string.h> // memcpy

#include "compiler/core.h"
#include "utils.h"

static inline bool is_a(const void *p, srn_object_tag_t want) {
  if (!p) {
    return false;
  }

  // Peek just the tag; memcpy avoids aliasing/alignment issues.
  srn_object_tag_t have = {0};
  memcpy(&have, p, sizeof have);

  return have == want;
}

srn_object_t *srn_make_object(compiler_t *c, const srn_object_tag_t tag,
                              const srn_location_t *loc) {
  srn_object_t *obj = (srn_object_t *)GC_MALLOC(sizeof(srn_object_t));
  CHECK_PTR(obj);

  obj->obj_tag = tag;
  memcpy(obj->location, loc, sizeof(srn_location_t));
  obj->id = compiler_get_fresh_id(c);
  return obj;
}
