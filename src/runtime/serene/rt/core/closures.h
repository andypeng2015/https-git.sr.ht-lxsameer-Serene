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

#include "serene/rt/core/values.h"
#include "serene/utils.h"

// -----------------------------------------------------------------------------
// Closure
// -----------------------------------------------------------------------------
typedef struct srn_closure_t {
  srn_header_t *header;
  // Entry point on the closure, duh!
  srn_fnptr_t fn;
  // The context in which this closure is defined. Context contains the
  // environment for fn's free bindings too.
  srn_context_t *ctx;
  // How many args are needed for full application. ((uint32_t) -1) means
  // variadic
  uint32_t arity;
  // TODO(lxsameer): Can we use closures to model namespaces or packages? or
  // other constructs? For example a namespace can be represented as a closure
  // with the dependencies added to the environmet. A type of dependency
  // injection. But this time we can hash the closure and handle dependencies
  // based on the hash. Like how Unison does it on syntax level.
  // uint32_t flags;
} srn_closure_t;

static inline bool srn_is_closure(srn_value_t v) {
  return ((v & TAG_PRIM_MASK) == TAG_CLOSURE);
}

static inline srn_closure_t *srn_value_to_closure(srn_value_t v) {
  if (srn_is_closure(v)) {
    srn_closure_t *c = srn_value_remove_tag(v);
    PANIC_IF_NULL(c);
    return c;
  }
  return nullptr;
}
