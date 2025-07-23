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
/**
   The `gc_protocol_t` type, is an interface for different GC implementations.
   The plan is to use boehmGC and later on move to MPS.

   We can create new GC backend by instantiating this type.
*/
#include <stddef.h>

typedef struct gc_protocol {
  // Lifecycle
  int (*init)(void);
  void (*shutdown)(void);

  // Allocation
  void *(*alloc)(size_t bytes);
  // for data without pointers
  void *(*alloc_atomic)(size_t bytes);
  void *(*realloc)(void *ptr, size_t new_size);

  // GC Root management
  void (*register_root)(void **root);
  void (*unregister_root)(void **root);
  void (*register_root_range)(void **start, void **end);

  // Collection control
  void (*collect)(void);
  void (*collect_minor)(void); // no-op for non-generational

  // Write barriers (no-op for collectors that don't need them)
  void (*write_barrier)(void *obj, void *field, void *new_value);

  // Finalization
  void (*register_finalizer)(void *obj, void (*finalizer)(void *));

  // Incremental collection
  void (*step)(size_t work_units); // Do some GC magic
  int (*should_collect)(void);     // Check if collection needed
  void (*set_incremental)(int enable);

  // Integration with event loops
  void (*register_step_callback)(void (*callback)(void));

  // Statistics/debugging
  size_t (*heap_size)(void);
  size_t (*free_bytes)(void);

} gc_protocol_t;

// extern gc_protocol_t *current_gc;
