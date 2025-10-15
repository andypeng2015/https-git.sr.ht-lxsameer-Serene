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

#include "serene/rt/context.h"

#include "serene/gc/gc.h"
#include "serene/jit/jit.h"

srn_context_t *srn_make_context() {
  // const srn_gc_t *memory_manager =

  srn_context_t *ctx = (srn_context_t *)malloc(sizeof(srn_context_t));
  if (ctx == nullptr) {
    return nullptr;
  }

  /* memcpy((void *)ctx, (void *)memory_manager, sizeof(uintptr_t)); */

  ctx->gc     = srn_make_gc();
  ctx->engine = srn_make_engine(ctx);
  return ctx;
}

int srn_shutdown_context(srn_context_t *ctx) {
  ctx->engine->shutdown(ctx->engine);
  // GC should be the last thing to shutdown
  ctx->gc->shutdown();
  free(ctx);
  return 0;
}

void *srn_allocate(const srn_context_t *ctx, size_t size) {
  return ctx->gc->alloc(size);
}

void *srn_atomic_alloc(const srn_context_t *ctx, size_t size) {
  return ctx->gc->atomic_alloc(size);
}
void *srn_relloc(const srn_context_t *ctx, void *ptr, size_t size) {
  return ctx->gc->relloc(ptr, size);
}
void srn_release(const srn_context_t *ctx, void *ptr) { ctx->gc->release(ptr); }
