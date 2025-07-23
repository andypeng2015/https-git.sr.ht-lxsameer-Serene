/* Serene programming language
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

#include "memory/protocol.h"
#include <gc.h>

static int gc_bdwgc_init(void) {
  GC_INIT();
  return 0;
}
static void gc_bdwgc_shutdown(void) { // No op};

  // Allocation
  static void *gc_bdwgc_alloc(size_t bytes) {};
  // for data without pointers
  static void *gc_bdwgc_alloc_atomic(size_t bytes) {};
  static void *gc_bdwgc_realloc(void *ptr, size_t new_size) {};

  // GC Root management
  static void gc_bdwgc_register_root(void **root) {};
  static void gc_bdwgc_unregister_root(void **root) {};
  static void gc_bdwgc_register_root_range(void **start, void **end) {};

  // Collection control
  static void gc_bdwgc_collect(void) {};
  static void gc_bdwgc_collect_minor(void) {};

  // Write barriers (no-op for collectors that don't need them)
  static void gc_bdwgc_write_barrier(void *obj, void *field, void *new_value);

  // Finalization
  static void gc_bdwgc_register_finalizer(void *obj, void (*finalizer)(void *));

  // Incremental collection
  static void gc_bdwgc_step(size_t work_units); // Do some GC magic
  static int gc_bdwgc_should_collect(void);     // Check if collection needed
  static void gc_bdwgc_set_incremental(int enable);

  // Integration with event loops
  static void gc_bdwgc_register_step_callback(void (*callback)(void));

  // Statistics/debugging
  static size_t gc_bdwgc_heap_size(void) {};
  static size_t gc_bdwgc_free_bytes(void) {};

  /* static gc_protocol_t bwdgc = { */
  /*     .init = gc_bdwgc_init, */
  /* }; */
