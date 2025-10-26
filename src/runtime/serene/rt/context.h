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

typedef struct srn_jit_t srn_jit_t;
typedef struct srn_gc_t srn_gc_t;

typedef struct srn_context_t {
  const srn_gc_t *gc;
  srn_jit_t *engine;
} srn_context_t;

srn_context_t *srn_make_context(void);
int srn_shutdown_context(srn_context_t *ctx);

void *srn_allocate(const srn_context_t *ctx, size_t size);
void *srn_atomic_alloc(const srn_context_t *ctx, size_t size);
void *srn_relloc(const srn_context_t *ctx, void *ptr, size_t size);
void srn_release(const srn_context_t *ctx, void *ptr);

#define ALLOC(ctx, T)     (T *)srn_allocate(ctx, sizeof(T))
#define ALLOCN(ctx, T, N) (T *)srn_allocate(ctx, sizeof(T) * N)
