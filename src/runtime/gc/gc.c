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

#include "serene/gc/gc.h"

#include <gc.h>

#include "gc/gc.h"

static int srn_gc_init() {
  GC_INIT();
  return 0;
}

static void *srn_allocate(size_t size) { return GC_MALLOC(size); }
static void *srn_atomic_allocate(size_t size) { return GC_MALLOC_ATOMIC(size); }
static void *srn_relloc(void *ptr, size_t size) {
  return GC_REALLOC(ptr, size);
}

static int srn_gc_shutdown() {
  // Nothing to do for Boehmgc
  return 0;
}
static const srn_gc_t bwdgc = {
    .init         = &srn_gc_init,
    .alloc        = &srn_allocate,
    .atomic_alloc = &srn_atomic_allocate,
    .relloc       = &srn_relloc,
    .shutdown     = &srn_gc_shutdown,
};

const srn_gc_t *srn_make_gc(void) { return &bwdgc; }
