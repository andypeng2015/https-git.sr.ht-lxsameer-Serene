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

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// Finalizer signature
typedef void (*srn_finalizer_fn)(void *obj, void *userdata);
typedef struct srn_context_t srn_context_t;

// Main GC interface
typedef struct srn_gc_api_t {

  bool (*init)(srn_context_t *ctx, size_t initial_heap_bytes);
  void (*shutdown)(srn_context_t *ctx);

  /* ---- Allocation ----
     - atomic=true means "contains no pointers" (skip scanning).
     - align must be power-of-two; 0 means default (e.g., alignof(max_align_t)).
     - kind is an optional type tag/class for the GC (0 if unused). */
  void *(*alloc)(srn_context_t *ctx, size_t size, size_t align, bool atomic,
                 uint32_t kind);

  /* Optional: explicit free (many moving/precise GCs don’t support this) */
  void (*free)(void *state, void *ptr);

  /* ---- Collection & control ---- */
  void (*collect)(void *state);         /* force a GC */
  void (*enable)(void *state, bool on); /* stop-the-world disable/enable */
  void (*set_threshold)(void *state, size_t bytes); /* e.g., next GC target */

  /* ---- Root management ----
     Register/unregister an address that holds a GC-managed pointer.
     Typically used for global roots or stack pinning outside safe points. */
  void (*add_root_slot)(void *state, void **slot_addr);
  void (*remove_root_slot)(void *state, void **slot_addr);

  /* ---- Write barriers ----
     Call when storing a GC pointer `value` into object `obj` at `slot_addr`. */
  void (*write_barrier)(void *state, void *obj, void **slot_addr, void *value);

  /* ---- Finalizers ---- */
  void (*set_finalizer)(void *state, void *obj, srn_finalizer_fn fn,
                        void *userdata);

  /* ---- Weak references ----
     `make_weak` returns an implementation-defined weak handle for `obj`.
     `get_weak` resolves it (NULL if collected). */
  void *(*make_weak)(void *state, void *obj);
  void *(*get_weak)(void *state, void *weak_handle);

  /* ---- Introspection ---- */
  bool (*get_stats)(void *state, srn_gc_stats_t *out_stats);

  /* ---- (Optional) Thread support ---- */
  bool (*register_thread)(void *state);
  void (*unregister_thread)(void *state);
} srn_gc_api_t;
